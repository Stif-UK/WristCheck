import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:wristcheck/auth/auth_service.dart';
import 'package:wristcheck/boxes.dart';
import 'package:wristcheck/controllers/sync_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/measurement.dart';
import 'package:wristcheck/model/watches.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';
import 'package:wristcheck/ui/user/conflict_resolution_dialog.dart';
import 'package:wristcheck/util/images_util.dart';

enum SlotPushAction { noop, upload, removeRemote }

class _ImageDownloadRetryState {
  int consecutive404s = 0;
  DateTime? lastAttempt;
  DateTime? lastWatchUpdatedAt;
}

class SyncService {
  static SupabaseClient get _supabase => Supabase.instance.client;
  static SupabaseClient? get _supabaseOrNull {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }
  static const String _watchesTable = 'watches';
  static const String _measurementsTable = 'measurements';
  static const String _storageBucket = 'watch_images';
  static bool _isSyncing = false;
  static bool _syncRequestedAgain = false;
  static bool _manualSyncRequested = false;
  static DateTime? lastLocalWriteTime;
  static DateTime? lastWatchSyncTime;
  static DateTime? lastMeasurementSyncTime;

  static final Map<String, _ImageDownloadRetryState> _downloadRetryStates = {};
  static final Map<String, String> _supersededPathsToCleanup = {};
  static const int _maxAutomatic404Retries = 3;
  static const Duration _missingImageRetryCooldown = Duration(minutes: 15);

  @visibleForTesting
  static Map<String, String> get supersededPathsForTest => _supersededPathsToCleanup;

  static String _normalizeRelativePath(String path) {
    final trimmed = path.trim();
    return trimmed.startsWith('/') ? trimmed : '/$trimmed';
  }

  @visibleForTesting
  static SlotPushAction classifySlotPushAction(
    String? relativePath,
    bool? alreadySynced,
  ) {
    if (relativePath == null || relativePath.trim().isEmpty) {
      return alreadySynced == false ? SlotPushAction.removeRemote : SlotPushAction.noop;
    }
    return alreadySynced == true ? SlotPushAction.noop : SlotPushAction.upload;
  }

  static bool _hasPendingImageSync(Watches watch) {
    if (watch.isDeleted == true) return false;
    return classifySlotPushAction(watch.frontImagePath, watch.frontImageSynced) !=
            SlotPushAction.noop ||
        classifySlotPushAction(watch.backImagePath, watch.backImageSynced) !=
            SlotPushAction.noop ||
        classifySlotPushAction(watch.lumeImagePath, watch.lumeImageSynced) !=
            SlotPushAction.noop;
  }

  static bool _isNotFoundStorageError(Object error) {
    if (error is StorageException) {
      final code = error.statusCode?.trim();
      final err = error.error?.toLowerCase() ?? '';
      final msg = error.message.toLowerCase();
      return code == '404' ||
          err.contains('not found') ||
          msg.contains('not found') ||
          msg.contains('object not found');
    }
    return false;
  }

  static void _safeSetStatus(SyncStatusState state, {String? error}) {
    if (Get.isRegistered<SyncController>()) {
      SyncController.to.setStatus(state, error: error);
    }
  }

  /// Clears incremental pull cursors and retry state without altering UI status.
  static void clearIncrementalSyncCursors() {
    lastLocalWriteTime = null;
    lastWatchSyncTime = null;
    lastMeasurementSyncTime = null;
    _downloadRetryStates.clear();
    _supersededPathsToCleanup.clear();
  }

  /// Resets per-session sync state when signing out or switching accounts.
  static void resetSessionState() {
    clearIncrementalSyncCursors();
    _syncRequestedAgain = false;
    _manualSyncRequested = false;
    if (Get.isRegistered<SyncController>()) {
      SyncController.to.resetForSignOut();
    }
  }

  /// Marks local non-deleted watches (and their measurements) dirty so they are pushed
  /// when syncing against a remote account that does not yet contain them (e.g. an empty
  /// cloud account or after switching accounts).
  @visibleForTesting
  static Future<int> markLocalCollectionDirtyForUpload({
    Set<String>? excludeWatchIds,
  }) async {
    final watchBox = Boxes.getWatches();
    int updatedWatches = 0;
    final Set<String> targetWatchIds = {};
    final Set<dynamic> targetWatchKeys = {};

    for (final watch in watchBox.values) {
      if (watch.isDeleted == true) continue;
      if (excludeWatchIds != null &&
          watch.id != null &&
          excludeWatchIds.contains(watch.id)) {
        continue;
      }

      bool changed = false;
      if (watch.id == null || watch.id!.trim().isEmpty) {
        watch.id = const Uuid().v4();
        changed = true;
      }
      if (watch.updatedAt == null || !Watches.isValidSyncDate(watch.updatedAt!)) {
        watch.updatedAt = DateTime.now().toUtc();
        changed = true;
      }
      if (watch.isDeleted == null) {
        watch.isDeleted = false;
        changed = true;
      }
      if (watch.isDirty != true) {
        watch.isDirty = true;
        changed = true;
      }

      final bool desiredFrontSynced =
          watch.frontImagePath == null || watch.frontImagePath!.trim().isEmpty;
      final bool desiredBackSynced =
          watch.backImagePath == null || watch.backImagePath!.trim().isEmpty;
      final bool desiredLumeSynced =
          watch.lumeImagePath == null || watch.lumeImagePath!.trim().isEmpty;

      if (watch.frontImageSynced != desiredFrontSynced) {
        watch.frontImageSynced = desiredFrontSynced;
        changed = true;
      }
      if (watch.backImageSynced != desiredBackSynced) {
        watch.backImageSynced = desiredBackSynced;
        changed = true;
      }
      if (watch.lumeImageSynced != desiredLumeSynced) {
        watch.lumeImageSynced = desiredLumeSynced;
        changed = true;
      }

      targetWatchIds.add(watch.id!);
      if (watch.key != null) {
        targetWatchKeys.add(watch.key);
      }

      if (changed) {
        if (watch.isInBox) {
          await watch.save();
        }
        updatedWatches++;
      }
    }

    if (Hive.isBoxOpen('AccuracyBox')) {
      final measurementBox = Boxes.getMeasurements();
      final Map<dynamic, String> watchIdByKey = {
        for (final w in watchBox.values)
          if (w.key != null && w.id != null) w.key: w.id!,
      };

      for (final measurement in measurementBox.values) {
        if (measurement.isDeleted == true) continue;

        final String? resolvedWatchId =
            (measurement.watchId != null && measurement.watchId!.trim().isNotEmpty)
                ? measurement.watchId
                : watchIdByKey[measurement.watchKey];

        final bool belongsToTargetWatch =
            (resolvedWatchId != null && targetWatchIds.contains(resolvedWatchId)) ||
                targetWatchKeys.contains(measurement.watchKey);
        if (!belongsToTargetWatch) continue;

        bool changed = false;
        if (measurement.id == null || measurement.id!.trim().isEmpty) {
          measurement.id = const Uuid().v4();
          changed = true;
        }
        if (resolvedWatchId != null && measurement.watchId != resolvedWatchId) {
          measurement.watchId = resolvedWatchId;
          changed = true;
        }
        if (measurement.updatedAt == null) {
          measurement.updatedAt = DateTime.now().toUtc();
          changed = true;
        }
        if (measurement.isDeleted == null) {
          measurement.isDeleted = false;
          changed = true;
        }
        if (measurement.isDirty != true) {
          measurement.isDirty = true;
          changed = true;
        }

        if (changed && measurement.isInBox) {
          await measurement.save();
        }
      }
    }

    return updatedWatches;
  }

  /// Entry point for syncing that first warns if cloud data exists, giving option to prioritize cloud or merge
  static Future<void> checkForConflictsAndSync({
    bool manualSync = false,
    bool isFreshSignIn = false,
  }) async {
    final user = _supabaseOrNull?.auth.currentUser;
    if (user == null || user.isAnonymous) {
      _safeSetStatus(SyncStatusState.waitingForConnection);
      debugPrint('SyncService: No full authenticated user. Skipping sync.');
      return;
    }

    final box = Boxes.getWatches();
    final bool isFirstSync = !WristCheckPreferences.hasCompletedFirstSync(user.id);

    void maybeTriggerFirstSyncAlert(FirstSyncDirection direction) {
      if (isFirstSync &&
          !WristCheckPreferences.hasShownFirstSyncNotice(user.id) &&
          Get.isRegistered<SyncController>()) {
        SyncController.to.triggerFirstSyncAlert(direction);
      }
    }

    try {
      final response = await _supabase
          .from(_watchesTable)
          .select()
          .eq('user_id', user.id);

      final List<dynamic> remoteData = response as List<dynamic>;
      if (box.isEmpty) {
        if (remoteData.isNotEmpty) {
          maybeTriggerFirstSyncAlert(FirstSyncDirection.download);
        }
        await syncData(
          preFetchedWatches: remoteData,
          manualSync: manualSync,
          isFirstSync: isFirstSync,
          direction: FirstSyncDirection.download,
        );
        return;
      }

      if (remoteData.isEmpty) {
        await markLocalCollectionDirtyForUpload();
        maybeTriggerFirstSyncAlert(FirstSyncDirection.upload);
        await syncData(
          preFetchedWatches: [],
          manualSync: manualSync,
          isFirstSync: isFirstSync,
          direction: FirstSyncDirection.upload,
        );
        return;
      }

      final remoteIds = remoteData.map((e) => e['id'] as String?).toSet();
      bool hasUnsyncedLocal = box.values.any((w) => w.id == null || !remoteIds.contains(w.id));

      if (!hasUnsyncedLocal) {
        maybeTriggerFirstSyncAlert(FirstSyncDirection.download);
        await syncData(
          preFetchedWatches: remoteData,
          manualSync: manualSync,
          isFirstSync: isFirstSync,
          direction: FirstSyncDirection.download,
        );
        return;
      }

      // 1. Show high-level warning dialog first
      final l = AppLocalizations.of(Get.context!)!;
      await FirebaseAnalytics.instance.logEvent(name: "existing_cloud_data_dialog_shown");
      await Get.defaultDialog(
        title: l.existingCloudDataTitle,
        middleText: l.existingCloudDataMessage,
        barrierDismissible: false,
        textConfirm: l.prioritizeCloudOption,
        confirmTextColor: Colors.white,
        buttonColor: Colors.redAccent,
        onConfirm: () async {
          await FirebaseAnalytics.instance.logEvent(name: "existing_cloud_data_action", parameters: {"action": "prioritize_cloud"});
          Get.back();
          // Clean up local images to free up device space
          await ImagesUtil.deleteAllImages();
          // Clear local boxes and pull cloud data fresh
          await box.clear();
          await Boxes.getMeasurements().clear();
          lastWatchSyncTime = null;
          lastMeasurementSyncTime = null;
          _downloadRetryStates.clear();
          _supersededPathsToCleanup.clear();
          maybeTriggerFirstSyncAlert(FirstSyncDirection.download);
          await syncData(
            manualSync: true,
            isFirstSync: isFirstSync,
            direction: FirstSyncDirection.download,
          );
        },
        textCancel: l.mergeCollectionsOption,
        cancelTextColor: Colors.black,
        onCancel: () async {
          await FirebaseAnalytics.instance.logEvent(name: "existing_cloud_data_action", parameters: {"action": "merge"});
          Get.back();
          await Future.delayed(const Duration(milliseconds: 100));
          // User chose to merge -> Proceed to detect individual duplicate conflicts
          await _detectAndResolveDuplicates(
            box,
            remoteData,
            isFirstSync: isFirstSync,
            shouldTriggerFirstSyncAlert:
                isFirstSync && !WristCheckPreferences.hasShownFirstSyncNotice(user.id),
          );
        },
      );
    } catch (e) {
      debugPrint('SyncService: Error checking conflicts: $e');
      await syncData(
        manualSync: manualSync,
        isFirstSync: isFirstSync,
      );
    }
  }

  static Future<void> _detectAndResolveDuplicates(
    Box<Watches> box,
    List<dynamic> remoteData, {
    bool isFirstSync = false,
    bool shouldTriggerFirstSyncAlert = false,
  }) async {
    final remoteIds = remoteData.map((e) => e['id'] as String?).toSet();
    List<ConflictItem> conflicts = [];

    for (var localWatch in box.values) {
      if (localWatch.id != null && remoteIds.contains(localWatch.id)) continue;

      for (var remoteItem in remoteData) {
        final remoteWatch = Watches.fromJson(remoteItem as Map<String, dynamic>);
        if (localWatch.manufacturer.toLowerCase().trim() == remoteWatch.manufacturer.toLowerCase().trim() &&
            localWatch.model.toLowerCase().trim() == remoteWatch.model.toLowerCase().trim()) {
          conflicts.add(ConflictItem(localWatch: localWatch, remoteWatch: remoteWatch));
          break;
        }
      }
    }

    if (conflicts.isNotEmpty) {
      await Get.dialog(
        ConflictResolutionDialog(
          conflicts: conflicts,
          resolvedCallback: () async {
            for (var item in conflicts) {
              if (item.choice == ConflictChoice.prioritizeCloud) {
                await item.localWatch.delete();
              } else if (item.choice == ConflictChoice.prioritizeLocal) {
                item.localWatch.id = item.remoteWatch.id;
                item.localWatch.isDirty = true;
                await item.localWatch.save();
              } else if (item.choice == ConflictChoice.keepBoth) {
                item.localWatch.id = const Uuid().v4();
                item.localWatch.isDirty = true;
                await item.localWatch.save();
              }
            }
            await markLocalCollectionDirtyForUpload(
              excludeWatchIds: remoteIds.whereType<String>().toSet(),
            );
            if (shouldTriggerFirstSyncAlert && Get.isRegistered<SyncController>()) {
              SyncController.to.triggerFirstSyncAlert(FirstSyncDirection.bidirectional);
            }
            await syncData(
              isFirstSync: isFirstSync,
              direction: FirstSyncDirection.bidirectional,
            );
          },
        ),
        barrierDismissible: false,
      );
    } else {
      await markLocalCollectionDirtyForUpload(
        excludeWatchIds: remoteIds.whereType<String>().toSet(),
      );
      if (shouldTriggerFirstSyncAlert && Get.isRegistered<SyncController>()) {
        SyncController.to.triggerFirstSyncAlert(FirstSyncDirection.bidirectional);
      }
      await syncData(
        preFetchedWatches: remoteData,
        isFirstSync: isFirstSync,
        direction: FirstSyncDirection.bidirectional,
      );
    }
  }

  /// Performs a full bidirectional sync with automatic re-sync queuing if triggered during an active sync
  static Future<void> syncData({
    List<dynamic>? preFetchedWatches,
    bool manualSync = false,
    bool? isFirstSync,
    FirstSyncDirection direction = FirstSyncDirection.unknown,
  }) async {
    if (_isSyncing) {
      debugPrint('SyncService: Sync already in progress. Queuing re-sync request.');
      if (manualSync) {
        _manualSyncRequested = true;
      }
      _syncRequestedAgain = true;
      return;
    }

    final user = _supabaseOrNull?.auth.currentUser;
    if (user == null || user.isAnonymous) {
      _safeSetStatus(SyncStatusState.waitingForConnection);
      debugPrint('SyncService: No full authenticated user. Skipping sync.');
      return;
    }

    _isSyncing = true;
    final bool effectiveFirstSync =
        isFirstSync ?? !WristCheckPreferences.hasCompletedFirstSync(user.id);
    final Stopwatch? firstSyncSw = effectiveFirstSync ? (Stopwatch()..start()) : null;

    if (Get.isRegistered<SyncController>()) {
      SyncController.to.beginSyncSession(
        isFirstSync: effectiveFirstSync,
        isManualSync: manualSync,
        direction: direction,
      );
    } else {
      _safeSetStatus(SyncStatusState.inProgress);
    }

    try {
      do {
        final bool isManualRun = manualSync || _manualSyncRequested;
        manualSync = false;
        _manualSyncRequested = false;
        _syncRequestedAgain = false;

        try {
          debugPrint('SyncService: Starting synchronization for user ${user.id}...');

          // Stage A: Watches (Sequential: Pull then Push)
          if (Get.isRegistered<SyncController>()) {
            SyncController.to.currentPhase.value = 'watches';
          }
          await _pullRemoteChanges(user.id, preFetchedWatches: preFetchedWatches);
          preFetchedWatches = null; // Clear pre-fetched payload after initial consumption
          final bool pushComplete = await _pushLocalChanges(user.id);

          // Stage B: Sub-Entities & Media (Parallelized Branch Execution)
          if (Get.isRegistered<SyncController>()) {
            SyncController.to.currentPhase.value = 'accuracy_and_media';
            SyncController.to.recalculateEta(force: true);
          }

          bool downloadComplete = true;
          await Future.wait([
            // Branch B1: Accuracy / Measurements
            () async {
              await _pullRemoteMeasurements(user.id);
              await _pushLocalMeasurements(user.id);
            }(),
            // Branch B2: Images and User Avatar
            () async {
              downloadComplete = await _syncImages(user.id, bypassRetryCooldown: isManualRun);
              await _syncAvatar(user.id);
            }(),
          ]);

          if (Get.isRegistered<SyncController>()) {
            SyncController.to.currentPhase.value = 'done';
          }

          lastLocalWriteTime = DateTime.now();
          if (!pushComplete || !downloadComplete) {
            _safeSetStatus(
              SyncStatusState.syncFailure,
              error: 'Some watch images could not be synced. Please try again.',
            );
            debugPrint('SyncService: Synchronization finished with image sync errors.');
          } else {
            await WristCheckPreferences.markFirstSyncCompleted(user.id);
            if (effectiveFirstSync && firstSyncSw != null) {
              firstSyncSw.stop();
              try {
                unawaited(FirebaseAnalytics.instance.logEvent(
                  name: 'first_sync_completed',
                  parameters: {
                    'duration_seconds': firstSyncSw.elapsed.inSeconds,
                    'watch_count': Boxes.getWatches().length,
                    'image_count': Get.isRegistered<SyncController>()
                        ? SyncController.to.imageTotal.value
                        : 0,
                    'direction': direction.name,
                  },
                ));
              } catch (_) {}
            }
            _safeSetStatus(SyncStatusState.upToDate);
            debugPrint('SyncService: Synchronization completed successfully at $lastLocalWriteTime.');
          }
        } catch (e, stackTrace) {
          _safeSetStatus(SyncStatusState.syncFailure, error: e.toString());
          if (effectiveFirstSync) {
            try {
              unawaited(FirebaseAnalytics.instance.logEvent(
                name: 'first_sync_failed',
                parameters: {'error': e.toString().substring(0, min(100, e.toString().length))},
              ));
            } catch (_) {}
          }
          debugPrint('SyncService: Error during synchronization: $e');
          debugPrint(stackTrace.toString());
        }
      } while (_syncRequestedAgain);
    } finally {
      _isSyncing = false;
    }
  }

  static Future<void> syncCurrentUserAvatar() async {
    final user = _supabase.auth.currentUser;
    if (user == null || user.isAnonymous) return;
    await _syncAvatar(user.id);
  }

  static Future<void> _syncAvatar(String userId) async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null || user.isAnonymous) return;

      // Flush any locally saved avatar that previously failed to upload while offline.
      if (WristCheckPreferences.isPendingAvatarUpload()) {
        final localFile = await ImagesUtil.getLocalAvatar();
        if (localFile != null) {
          final uploaded = await AuthService().uploadAndPersistAvatar(localFile);
          if (!uploaded) {
            return;
          }
          return;
        } else {
          await WristCheckPreferences.setPendingAvatarUpload(false);
        }
      }

      String? avatarUrl = user.userMetadata?['avatar_url']?.toString();

      // Fallback: Check identities array for OAuth providers like Google.
      if ((avatarUrl == null || avatarUrl.trim().isEmpty) &&
          user.identities != null) {
        for (final identity in user.identities!) {
          final identityData = identity.identityData;
          if (identityData != null) {
            final candidate =
                identityData['avatar_url'] ?? identityData['picture'];
            if (candidate != null && candidate.toString().trim().isNotEmpty) {
              avatarUrl = candidate.toString();
              break;
            }
          }
        }
      }

      if (avatarUrl == null || avatarUrl.trim().isEmpty) {
        // User has no avatar set, skip signing request to avoid 404 in Supabase Storage logs
        return;
      }

      final avatarUrlString = avatarUrl.trim();
      final cacheKey = ImagesUtil.buildAvatarCacheKey(
        userId: userId,
        avatarUrl: avatarUrlString,
        avatarUpdatedAt: user.userMetadata?['avatar_updated_at'],
      );

      // If it's an external URL (e.g. Google OAuth photo), sync directly from that URL
      if (avatarUrlString.startsWith('http') &&
          !avatarUrlString.contains('/avatars/')) {
        await ImagesUtil.syncAvatar(avatarUrlString, cacheKey: cacheKey);
        return;
      }

      final lastUrl = WristCheckPreferences.getLastAvatarUrl();
      final existingFile = await ImagesUtil.getLocalAvatar();
      if (cacheKey != null && lastUrl == cacheKey && existingFile != null) {
        // Local avatar already matches remote version; avoid unnecessary signed URL request.
        return;
      }

      final freshSignedUrl = await _supabase.storage
          .from('avatars')
          .createSignedUrl('$userId/avatar.jpg', 60);
      if (freshSignedUrl.isNotEmpty) {
        await ImagesUtil.syncAvatar(freshSignedUrl, cacheKey: cacheKey);
      }
    } catch (_) {}
  }

  static Future<bool> _uploadWatchImage({
    required String userId,
    required String watchId,
    required String storageFileName,
    required File localFile,
  }) async {
    await ImagesUtil.ensureImageWithinSizeLimit(localFile);
    final storagePath = '$userId/$watchId/$storageFileName';
    const int maxAttempts = 2;
    for (int attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        await _supabase.storage.from(_storageBucket).upload(
              storagePath,
              localFile,
              fileOptions: const FileOptions(upsert: true),
            );
        return true;
      } catch (e) {
        debugPrint(
          'SyncService: Failed to upload $storagePath (attempt $attempt/$maxAttempts): $e',
        );
        if (attempt < maxAttempts) {
          await Future.delayed(const Duration(milliseconds: 500));
        }
      }
    }
    return false;
  }

  static Future<bool> _removeWatchImage({
    required String userId,
    required String watchId,
    required String storageFileName,
  }) async {
    final storagePath = '$userId/$watchId/$storageFileName';
    try {
      await _supabase.storage.from(_storageBucket).remove([storagePath]);
      return true;
    } catch (e) {
      debugPrint('SyncService: Failed to remove deleted slot $storagePath: $e');
      return false;
    }
  }

  /// 1. Push local dirty changes and unsynced images to Supabase
  static Future<bool> _pushLocalChanges(String userId) async {
    final box = Boxes.getWatches();
    final dirtyWatches = box.values
        .where((w) => w.isDirty == true || w.isDeleted == true || _hasPendingImageSync(w))
        .toList();

    debugPrint('SyncService: Found ${dirtyWatches.length} dirty/deleted/unsynced-image local watches to push.');

    final int priorWatchSynced =
        Get.isRegistered<SyncController>() ? SyncController.to.watchSynced.value : 0;

    if (dirtyWatches.isEmpty) {
      if (Get.isRegistered<SyncController>() && SyncController.to.watchTotal.value == 0) {
        SyncController.to.watchTotal.value = 1;
        SyncController.to.watchSynced.value = 1;
      }
      return true;
    }

    int pendingUploadImageCount = 0;
    for (var watch in dirtyWatches) {
      if (watch.id == null || watch.isDeleted == true) continue;
      if (classifySlotPushAction(watch.frontImagePath, watch.frontImageSynced) ==
          SlotPushAction.upload) {
        pendingUploadImageCount++;
      }
      if (classifySlotPushAction(watch.backImagePath, watch.backImageSynced) ==
          SlotPushAction.upload) {
        pendingUploadImageCount++;
      }
      if (classifySlotPushAction(watch.lumeImagePath, watch.lumeImageSynced) ==
          SlotPushAction.upload) {
        pendingUploadImageCount++;
      }
    }

    final int baseImagesSynced =
        Get.isRegistered<SyncController>() ? SyncController.to.imageSynced.value : 0;

    if (Get.isRegistered<SyncController>()) {
      SyncController.to.watchTotal.value = priorWatchSynced + dirtyWatches.length;
      if (pendingUploadImageCount > 0) {
        SyncController.to.imageTotal.value = baseImagesSynced + pendingUploadImageCount;
      }
      SyncController.to.recalculateEta(force: true);
    }

    final List<Map<String, dynamic>> batchPayload = [];

    for (var watch in dirtyWatches) {
      watch.ensureInitialized();
      if (watch.isDirty == true || watch.isDeleted == true) {
        final data = watch.toJson();
        data['user_id'] = userId;
        batchPayload.add(data);
      }
    }

    // Perform batch upsert requests to Supabase (updating lastLocalWriteTime first to suppress Realtime echoes)
    if (batchPayload.isNotEmpty) {
      const int chunkSize = 100;
      for (int i = 0; i < batchPayload.length; i += chunkSize) {
        final chunk = batchPayload.sublist(i, min(i + chunkSize, batchPayload.length));
        lastLocalWriteTime = DateTime.now();
        await _supabase.from(_watchesTable).upsert(chunk);
      }
    }

    // Upload local images for watches that still have unsynced images, checkpointing per watch
    final directory = await getApplicationDocumentsDirectory();
    final List<Map<String, dynamic>> syncedFlagUpdates = [];
    bool allSucceeded = true;
    int done = 0;
    int uploadedImages = 0;

    for (var watch in dirtyWatches) {
      if (watch.id != null) {
        if (watch.isDeleted == true) {
          try {
            await _supabase.storage.from(_storageBucket).remove([
              '$userId/${watch.id}/front.jpg',
              '$userId/${watch.id}/back.jpg',
              '$userId/${watch.id}/lume.jpg',
            ]);
          } catch (e) {
            debugPrint('SyncService: Error removing deleted watch images for ${watch.id}: $e');
          }
          await watch.delete();
        } else {
          Future<bool> syncImageSlot({
            required String? relativePath,
            required bool? alreadySynced,
            required String storageFileName,
          }) async {
            final action = classifySlotPushAction(relativePath, alreadySynced);
            switch (action) {
              case SlotPushAction.noop:
                return true;
              case SlotPushAction.removeRemote:
                return _removeWatchImage(
                  userId: userId,
                  watchId: watch.id!,
                  storageFileName: storageFileName,
                );
              case SlotPushAction.upload:
                final f = File("${directory.path}${_normalizeRelativePath(relativePath!)}");
                bool ok = false;
                if (!f.existsSync()) {
                  debugPrint(
                    'SyncService: Local file missing for watch ${watch.id} ($storageFileName at ${f.path}); skipping upload.',
                  );
                } else {
                  ok = await _uploadWatchImage(
                    userId: userId,
                    watchId: watch.id!,
                    storageFileName: storageFileName,
                    localFile: f,
                  );
                }
                uploadedImages++;
                if (Get.isRegistered<SyncController>()) {
                  SyncController.to.imageSynced.value = baseImagesSynced + uploadedImages;
                  SyncController.to.recalculateEta();
                }
                return ok;
            }
          }

          final int uploadBatchCount = [
            classifySlotPushAction(watch.frontImagePath, watch.frontImageSynced) ==
                SlotPushAction.upload,
            classifySlotPushAction(watch.backImagePath, watch.backImageSynced) ==
                SlotPushAction.upload,
            classifySlotPushAction(watch.lumeImagePath, watch.lumeImageSynced) ==
                SlotPushAction.upload,
          ].where((isUpload) => isUpload).length;

          final Stopwatch uploadBatchSw = Stopwatch()..start();

          final results = await Future.wait([
            syncImageSlot(
              relativePath: watch.frontImagePath,
              alreadySynced: watch.frontImageSynced,
              storageFileName: 'front.jpg',
            ),
            syncImageSlot(
              relativePath: watch.backImagePath,
              alreadySynced: watch.backImageSynced,
              storageFileName: 'back.jpg',
            ),
            syncImageSlot(
              relativePath: watch.lumeImagePath,
              alreadySynced: watch.lumeImageSynced,
              storageFileName: 'lume.jpg',
            ),
          ]);

          uploadBatchSw.stop();
          if (uploadBatchCount > 0 && Get.isRegistered<SyncController>()) {
            SyncController.to.recordImageBatch(
              count: uploadBatchCount,
              elapsed: uploadBatchSw.elapsed,
            );
          }

          final bool frontOk = results[0];
          final bool backOk = results[1];
          final bool lumeOk = results[2];
          bool flagsChanged = false;

          final bool desiredFrontSynced = frontOk;
          final bool desiredBackSynced = backOk;
          final bool desiredLumeSynced = lumeOk;

          if (watch.frontImageSynced != desiredFrontSynced) {
            watch.frontImageSynced = desiredFrontSynced;
            flagsChanged = true;
          }
          if (watch.backImageSynced != desiredBackSynced) {
            watch.backImageSynced = desiredBackSynced;
            flagsChanged = true;
          }
          if (watch.lumeImageSynced != desiredLumeSynced) {
            watch.lumeImageSynced = desiredLumeSynced;
            flagsChanged = true;
          }

          if (frontOk && backOk && lumeOk) {
            watch.isDirty = false;
          } else {
            watch.isDirty = true;
            allSucceeded = false;
          }

          if (flagsChanged) {
            watch.updatedAt = DateTime.now().toUtc();
            final updatedData = watch.toJson();
            updatedData['user_id'] = userId;
            syncedFlagUpdates.add(updatedData);
          }

          await watch.save();

          if (syncedFlagUpdates.length >= 10) {
            lastLocalWriteTime = DateTime.now();
            await _supabase.from(_watchesTable).upsert(syncedFlagUpdates);
            syncedFlagUpdates.clear();
          }
        }
      }

      done++;
      if (Get.isRegistered<SyncController>()) {
        SyncController.to.watchSynced.value = priorWatchSynced + done;
      }
    }

    if (syncedFlagUpdates.isNotEmpty) {
      lastLocalWriteTime = DateTime.now();
      await _supabase.from(_watchesTable).upsert(syncedFlagUpdates);
    }

    if (Get.isRegistered<SyncController>()) {
      SyncController.to.watchSynced.value = SyncController.to.watchTotal.value;
    }

    debugPrint('SyncService: Completed push for ${dirtyWatches.length} watches (allSucceeded: $allSucceeded).');
    return allSucceeded;
  }

  /// 2. Pull remote changes from Supabase and apply Last-Write-Wins conflict resolution
  static Future<void> _pullRemoteChanges(String userId, {List<dynamic>? preFetchedWatches}) async {
    debugPrint('SyncService: Pulling remote changes from Supabase for user $userId...');
    List<dynamic> remoteData;

    if (preFetchedWatches != null) {
      remoteData = preFetchedWatches;
      debugPrint('SyncService: Using ${remoteData.length} pre-fetched remote watches from conflict check.');
    } else {
      var query = _supabase.from(_watchesTable).select().eq('user_id', userId);
      if (lastWatchSyncTime != null) {
        query = query.gt('updated_at', lastWatchSyncTime!.toIso8601String());
        debugPrint('SyncService: Fetching remote watches updated after $lastWatchSyncTime...');
      }
      final response = await query;
      remoteData = response as List<dynamic>;
      debugPrint('SyncService: Fetched ${remoteData.length} updated remote watches from Supabase.');
    }

    final box = Boxes.getWatches();
    
    if (Get.isRegistered<SyncController>()) {
      SyncController.to.watchTotal.value = max(1, max(box.values.length, remoteData.length));
      SyncController.to.watchSynced.value = 0;
    }

    final Map<String, Watches> localMap = {
      for (var w in box.values)
        if (w.id != null) w.id!: w
    };

    int done = 0;

    for (var item in remoteData) {
      final remoteMap = item as Map<String, dynamic>;
      final remoteWatch = Watches.fromJson(remoteMap);
      final remoteId = remoteWatch.id;

      if (remoteId != null) {
        final localWatch = localMap[remoteId];

        if (localWatch == null) {
          // If remote watch is not deleted and doesn't exist locally, insert it
          if (remoteWatch.isDeleted != true) {
            await box.add(remoteWatch);
            debugPrint('SyncService: Added new remote watch locally: ${remoteWatch.manufacturer} ${remoteWatch.model}');
          }
        } else {
          // Conflict Resolution: Last-Write-Wins based on updatedAt
          final localTime = (localWatch.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0)).toUtc();
          final remoteTime = (remoteWatch.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0)).toUtc();

          if (remoteWatch.isDeleted == true) {
            // If remote is marked deleted, delete locally
            await localWatch.delete();
            debugPrint('SyncService: Deleted local watch due to remote soft-delete: ${localWatch.manufacturer} ${localWatch.model}');
          } else if (remoteTime.isAfter(localTime)) {
            final directory = await getApplicationDocumentsDirectory();
            await applyRemoteWatchUpdate(
              localWatch,
              remoteWatch,
              appDocsDirOverride: directory,
            );
            if (localWatch.isInBox) {
              await localWatch.save();
            }
            debugPrint('SyncService: Updated local watch from newer remote version: ${localWatch.manufacturer} ${localWatch.model}');
          }
        }
      }
      done++;
      if (Get.isRegistered<SyncController>()) {
        SyncController.to.watchSynced.value = done;
      }
    }
    if (Get.isRegistered<SyncController>()) {
      SyncController.to.watchSynced.value = SyncController.to.watchTotal.value;
    }
    lastWatchSyncTime = DateTime.now().toUtc();
    debugPrint('SyncService: Pulled and synced remote changes from Supabase.');
  }

  /// Applies a newer [remoteWatch] onto [localWatch] while protecting unsynced local images
  /// and deferring old-file cleanup until replacement downloads succeed.
  @visibleForTesting
  static Future<void> applyRemoteWatchUpdate(
    Watches localWatch,
    Watches remoteWatch, {
    Directory? appDocsDirOverride,
  }) async {
    final Directory directory =
        appDocsDirOverride ?? await getApplicationDocumentsDirectory();

    bool hasUnsyncedLocalImage(String? path, bool? synced) {
      if (path == null || path.trim().isEmpty) return false;
      if (synced == true) return false;
      final file = File('${directory.path}${_normalizeRelativePath(path)}');
      return file.existsSync();
    }

    Future<({String? path, bool? synced, bool preservedLocal})> resolveSlot({
      required String slotName,
      required String? localPath,
      required bool? localSynced,
      required String? remotePath,
      required bool? remoteSynced,
    }) async {
      final String? trimmedLocal =
          localPath != null && localPath.trim().isNotEmpty ? localPath.trim() : null;
      final String? trimmedRemote =
          remotePath != null && remotePath.trim().isNotEmpty ? remotePath.trim() : null;

      if (hasUnsyncedLocalImage(trimmedLocal, localSynced)) {
        final bool differsFromRemote = trimmedRemote == null ||
            _normalizeRelativePath(trimmedLocal!) != _normalizeRelativePath(trimmedRemote) ||
            remoteSynced != true;
        if (differsFromRemote) {
          return (path: trimmedLocal, synced: false, preservedLocal: true);
        }
      }

      if (trimmedLocal != null) {
        if (trimmedRemote == null) {
          // Remote explicitly cleared this image slot -> remove only this slot's local file
          await ImagesUtil.deleteLocalImageFile(directory, trimmedLocal);
          if (localWatch.id != null) {
            _supersededPathsToCleanup.remove('${localWatch.id}/$slotName');
          }
        } else if (_normalizeRelativePath(trimmedLocal) !=
            _normalizeRelativePath(trimmedRemote)) {
          // Remote replaced this slot -> defer deleting the old local file until the new one downloads
          if (localWatch.id != null) {
            _supersededPathsToCleanup['${localWatch.id}/$slotName'] = trimmedLocal;
          }
        }
      }

      return (path: remotePath, synced: remoteSynced, preservedLocal: false);
    }

    final frontResolution = await resolveSlot(
      slotName: 'front.jpg',
      localPath: localWatch.frontImagePath,
      localSynced: localWatch.frontImageSynced,
      remotePath: remoteWatch.frontImagePath,
      remoteSynced: remoteWatch.frontImageSynced,
    );
    final backResolution = await resolveSlot(
      slotName: 'back.jpg',
      localPath: localWatch.backImagePath,
      localSynced: localWatch.backImageSynced,
      remotePath: remoteWatch.backImagePath,
      remoteSynced: remoteWatch.backImageSynced,
    );
    final lumeResolution = await resolveSlot(
      slotName: 'lume.jpg',
      localPath: localWatch.lumeImagePath,
      localSynced: localWatch.lumeImageSynced,
      remotePath: remoteWatch.lumeImagePath,
      remoteSynced: remoteWatch.lumeImageSynced,
    );

    final bool anyLocalImagePreserved = frontResolution.preservedLocal ||
        backResolution.preservedLocal ||
        lumeResolution.preservedLocal;

    localWatch.manufacturer = remoteWatch.manufacturer;
    localWatch.model = remoteWatch.model;
    localWatch.serialNumber = remoteWatch.serialNumber;
    localWatch.favourite = remoteWatch.favourite;
    localWatch.status = remoteWatch.status;
    localWatch.purchaseDate = remoteWatch.purchaseDate;
    localWatch.lastServicedDate = remoteWatch.lastServicedDate;
    localWatch.serviceInterval = remoteWatch.serviceInterval;
    localWatch.nextServiceDue = remoteWatch.nextServiceDue;
    localWatch.notes = remoteWatch.notes;
    localWatch.wearList = remoteWatch.wearList;
    localWatch.frontImagePath = frontResolution.path;
    localWatch.referenceNumber = remoteWatch.referenceNumber;
    localWatch.backImagePath = backResolution.path;
    localWatch.movement = remoteWatch.movement;
    localWatch.category = remoteWatch.category;
    localWatch.purchasedFrom = remoteWatch.purchasedFrom;
    localWatch.soldTo = remoteWatch.soldTo;
    localWatch.purchasePrice = remoteWatch.purchasePrice;
    localWatch.soldPrice = remoteWatch.soldPrice;
    localWatch.soldDate = remoteWatch.soldDate;
    localWatch.deliveryDate = remoteWatch.deliveryDate;
    localWatch.warrantyEndDate = remoteWatch.warrantyEndDate;
    localWatch.caseDiameter = remoteWatch.caseDiameter;
    localWatch.lugWidth = remoteWatch.lugWidth;
    localWatch.lug2lug = remoteWatch.lug2lug;
    localWatch.caseThickness = remoteWatch.caseThickness;
    localWatch.waterResistance = remoteWatch.waterResistance;
    localWatch.caseMaterial = remoteWatch.caseMaterial;
    localWatch.winderTPD = remoteWatch.winderTPD;
    localWatch.winderDirection = remoteWatch.winderDirection;
    localWatch.dateComplication = remoteWatch.dateComplication;
    localWatch.lumeImagePath = lumeResolution.path;
    localWatch.year = remoteWatch.year;
    localWatch.weight = remoteWatch.weight;
    localWatch.winderTPDmax = remoteWatch.winderTPDmax;
    localWatch.value = remoteWatch.value;
    localWatch.primaryColour = remoteWatch.primaryColour;
    localWatch.secondaryColour = remoteWatch.secondaryColour;
    localWatch.powerReserve = remoteWatch.powerReserve;
    localWatch.crystal = remoteWatch.crystal;
    localWatch.crown = remoteWatch.crown;
    localWatch.primaryImageIndex = remoteWatch.primaryImageIndex;
    localWatch.frontImageSynced = frontResolution.synced;
    localWatch.backImageSynced = backResolution.synced;
    localWatch.lumeImageSynced = lumeResolution.synced;
    localWatch.isDeleted = remoteWatch.isDeleted;

    if (anyLocalImagePreserved) {
      localWatch.isDirty = true;
      localWatch.updatedAt = DateTime.now().toUtc();
    } else {
      localWatch.updatedAt = remoteWatch.updatedAt;
      localWatch.isDirty = false; // Clean after pulling remote winner
    }
  }

  @visibleForTesting
  static Future<void> finalizeSupersededSlotCleanup(
    Directory appDocsDir,
    String slotKey, {
    required String activeRelativePath,
  }) async {
    final superseded = _supersededPathsToCleanup.remove(slotKey);
    if (superseded == null || superseded.trim().isEmpty) return;
    if (_normalizeRelativePath(superseded) ==
        _normalizeRelativePath(activeRelativePath)) {
      return;
    }
    await ImagesUtil.deleteLocalImageFile(appDocsDir, superseded);
  }

  /// Push local measurements
  static Future<void> _pushLocalMeasurements(String userId) async {
    final box = Boxes.getMeasurements();
    final watchBox = Boxes.getWatches();
    final dirtyMeasurements = box.values
        .where((m) => (m.isDirty == true || m.isDeleted == true))
        .toList();

    final int priorAccuracySynced =
        Get.isRegistered<SyncController>() ? SyncController.to.accuracySynced.value : 0;

    if (dirtyMeasurements.isEmpty) {
      if (Get.isRegistered<SyncController>() && SyncController.to.accuracyTotal.value == 0) {
        SyncController.to.accuracyTotal.value = 1;
        SyncController.to.accuracySynced.value = 1;
      }
      return;
    }

    if (Get.isRegistered<SyncController>()) {
      SyncController.to.accuracyTotal.value =
          priorAccuracySynced + dirtyMeasurements.length;
    }

    final List<Measurement> validMeasurements = [];
    final List<Map<String, dynamic>> batchPayload = [];

    for (var m in dirtyMeasurements) {
      Watches? parentWatch;
      for (var w in watchBox.values) {
        if (w.key == m.watchKey || (w.id != null && w.id == m.watchId)) {
          parentWatch = w;
          break;
        }
      }

      if (parentWatch != null && parentWatch.id != null) {
        m.ensureInitialized(parentWatch.id!);
      } else {
        m.ensureInitialized(m.watchId ?? '');
      }

      // Check if this measurement is orphaned or missing a valid watchId
      if (m.watchId == null || m.watchId!.trim().isEmpty || parentWatch == null || parentWatch.isDeleted == true) {
        debugPrint('SyncService: Cleaning orphaned measurement ${m.id} (watchId: ${m.watchId}) as parent watch does not exist.');
        await m.delete();
        continue;
      }

      validMeasurements.add(m);
      batchPayload.add(m.toJson(userId));
    }

    if (batchPayload.isNotEmpty) {
      try {
        await _supabase.from(_measurementsTable).upsert(batchPayload);
        for (var m in validMeasurements) {
          if (m.isDeleted == true) {
            await m.delete();
          } else {
            m.isDirty = false;
            await m.save();
          }
        }
      } catch (e) {
        debugPrint('SyncService: Batch upsert measurements failed: $e. Retrying individually to catch constraint issues safely.');
        for (var m in validMeasurements) {
          try {
            final payload = m.toJson(userId);
            await _supabase.from(_measurementsTable).upsert([payload]);
            if (m.isDeleted == true) {
              await m.delete();
            } else {
              m.isDirty = false;
              await m.save();
            }
          } on PostgrestException catch (pe) {
            debugPrint('SyncService: Skipping measurement ${m.id} due to Postgrest constraint error: ${pe.message}');
            if (pe.code == '23503' || pe.message.contains('foreign key constraint') || pe.message.contains('measurements_watch_id_fkey')) {
              await m.delete();
            } else {
              rethrow;
            }
          }
        }
      }
    }

    if (Get.isRegistered<SyncController>()) {
      SyncController.to.accuracySynced.value = SyncController.to.accuracyTotal.value;
    }
  }

  /// Pull remote measurements
  static Future<void> _pullRemoteMeasurements(String userId) async {
    List<dynamic> remoteData;
    var query = _supabase.from(_measurementsTable).select().eq('user_id', userId);
    if (lastMeasurementSyncTime != null) {
      query = query.gt('updated_at', lastMeasurementSyncTime!.toIso8601String());
      debugPrint('SyncService: Fetching remote measurements updated after $lastMeasurementSyncTime...');
    }
    final response = await query;
    remoteData = response as List<dynamic>;

    final box = Boxes.getMeasurements();
    final watchBox = Boxes.getWatches();

    if (Get.isRegistered<SyncController>()) {
      SyncController.to.accuracyTotal.value = max(1, max(box.values.length, remoteData.length));
      SyncController.to.accuracySynced.value = 0;
    }

    final Map<String, Measurement> localMeasurementMap = {
      for (var m in box.values)
        if (m.id != null) m.id!: m
    };
    final Map<String, Watches> watchUuidMap = {
      for (var w in watchBox.values)
        if (w.id != null) w.id!: w
    };

    int done = 0;
    for (var item in remoteData) {
      final remoteMap = item as Map<String, dynamic>;
      final remoteMeasurement = Measurement.fromJson(remoteMap);
      final remoteId = remoteMeasurement.id;

      if (remoteId != null) {
        final localMeasurement = localMeasurementMap[remoteId];

        if (localMeasurement == null) {
          if (remoteMeasurement.isDeleted != true) {
            final parentWatch = watchUuidMap[remoteMeasurement.watchId];
            if (parentWatch != null) {
              remoteMeasurement.watchKey = parentWatch.key as int;
              await box.add(remoteMeasurement);
            }
          }
        } else {
          final localTime = (localMeasurement.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0)).toUtc();
          final remoteTime = (remoteMeasurement.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0)).toUtc();

          if (remoteMeasurement.isDeleted == true) {
            await localMeasurement.delete();
          } else if (remoteTime.isAfter(localTime)) {
            final parentWatch = watchUuidMap[remoteMeasurement.watchId];
            if (parentWatch != null) {
              localMeasurement.watchKey = parentWatch.key as int;
            }
            localMeasurement.watchId = remoteMeasurement.watchId;
            localMeasurement.baseLine = remoteMeasurement.baseLine;
            localMeasurement.atomicTime = remoteMeasurement.atomicTime;
            localMeasurement.watchTime = remoteMeasurement.watchTime;
            localMeasurement.rawAccuracy = remoteMeasurement.rawAccuracy;
            localMeasurement.updatedAt = remoteMeasurement.updatedAt;
            localMeasurement.isDeleted = remoteMeasurement.isDeleted;
            localMeasurement.isDirty = false;
            await localMeasurement.save();
          }
        }
      }
      done++;
      if (Get.isRegistered<SyncController>()) {
        SyncController.to.accuracySynced.value = done;
      }
    }
    if (Get.isRegistered<SyncController>()) {
      SyncController.to.accuracySynced.value = SyncController.to.accuracyTotal.value;
    }
    lastMeasurementSyncTime = DateTime.now().toUtc();
  }

  static bool _shouldAttemptDownload(
    Watches watch,
    String slotName,
    bool bypassRetryCooldown,
  ) {
    final key = '${watch.id}/$slotName';
    final state = _downloadRetryStates[key];
    if (state == null) return true;

    if (state.lastWatchUpdatedAt != watch.updatedAt) {
      state.consecutive404s = 0;
      state.lastAttempt = null;
      state.lastWatchUpdatedAt = watch.updatedAt;
      return true;
    }

    if (bypassRetryCooldown) {
      return true;
    }

    if (state.consecutive404s >= _maxAutomatic404Retries && state.lastAttempt != null) {
      final elapsed = DateTime.now().toUtc().difference(state.lastAttempt!);
      if (elapsed < _missingImageRetryCooldown) {
        return false;
      }
    }
    return true;
  }

  /// 3. Download missing remote images via Supabase Storage and evict from ImageCache.
  /// Downloads up to 3 image slots per watch in parallel, never erases image paths on
  /// download failure, uses bounded retries for 404s, and surfaces transient errors.
  static Future<bool> _syncImages(String userId, {bool bypassRetryCooldown = false}) async {
    if (bypassRetryCooldown) {
      _downloadRetryStates.clear();
    }

    final box = Boxes.getWatches();
    final directory = await getApplicationDocumentsDirectory();

    final List<({Watches watch, List<({String relativePath, String slotName, int slotIndex})> slots})>
        pendingWatchDownloads = [];
    int pendingDownloadCount = 0;

    Future<void> checkSlot({
      required Watches watch,
      required String? rawPath,
      required String slotName,
      required int slotIndex,
      required List<({String relativePath, String slotName, int slotIndex})> watchSlots,
    }) async {
      if (rawPath == null || rawPath.trim().isEmpty) return;
      final normalizedPath = _normalizeRelativePath(rawPath);
      final f = File("${directory.path}$normalizedPath");
      if (f.existsSync()) {
        await finalizeSupersededSlotCleanup(
          directory,
          '${watch.id}/$slotName',
          activeRelativePath: normalizedPath,
        );
      } else if (_shouldAttemptDownload(watch, slotName, bypassRetryCooldown)) {
        watchSlots.add((relativePath: rawPath, slotName: slotName, slotIndex: slotIndex));
      }
    }

    for (var watch in box.values) {
      if (watch.id == null || watch.isDeleted == true) continue;

      final List<({String relativePath, String slotName, int slotIndex})> watchSlots = [];
      await checkSlot(
        watch: watch,
        rawPath: watch.frontImagePath,
        slotName: 'front.jpg',
        slotIndex: 0,
        watchSlots: watchSlots,
      );
      await checkSlot(
        watch: watch,
        rawPath: watch.backImagePath,
        slotName: 'back.jpg',
        slotIndex: 1,
        watchSlots: watchSlots,
      );
      await checkSlot(
        watch: watch,
        rawPath: watch.lumeImagePath,
        slotName: 'lume.jpg',
        slotIndex: 2,
        watchSlots: watchSlots,
      );

      if (watchSlots.isNotEmpty) {
        pendingWatchDownloads.add((watch: watch, slots: watchSlots));
        pendingDownloadCount += watchSlots.length;
      }
    }

    final int baseImagesSynced =
        Get.isRegistered<SyncController>() ? SyncController.to.imageSynced.value : 0;

    if (pendingDownloadCount == 0) {
      if (Get.isRegistered<SyncController>()) {
        if (SyncController.to.imageTotal.value == 0) {
          SyncController.to.imageTotal.value = 1;
          SyncController.to.imageSynced.value = 1;
        } else {
          SyncController.to.imageTotal.value =
              max(SyncController.to.imageTotal.value, baseImagesSynced);
        }
        SyncController.to.recalculateEta(force: true);
      }
      return true;
    }

    if (Get.isRegistered<SyncController>()) {
      SyncController.to.imageTotal.value = baseImagesSynced + pendingDownloadCount;
      SyncController.to.recalculateEta(force: true);
    }

    int downloaded = 0;
    bool hasTransientError = false;

    Future<bool> downloadSlot({
      required Watches watch,
      required String relativePath,
      required String slotName,
    }) async {
      final normalizedPath = _normalizeRelativePath(relativePath);
      final retryKey = '${watch.id}/$slotName';
      final localFile = File("${directory.path}$normalizedPath");
      if (localFile.existsSync()) {
        await finalizeSupersededSlotCleanup(
          directory,
          retryKey,
          activeRelativePath: normalizedPath,
        );
        return false;
      }
      if (!_shouldAttemptDownload(watch, slotName, bypassRetryCooldown)) {
        return false;
      }

      final remoteStoragePath = '$userId/${watch.id}/$slotName';
      const int maxTransientAttempts = 2;

      for (int attempt = 1; attempt <= maxTransientAttempts; attempt++) {
        try {
          final Uint8List bytes =
              await _supabase.storage.from(_storageBucket).download(remoteStoragePath);
          await localFile.parent.create(recursive: true);
          await localFile.writeAsBytes(bytes);
          final String thumbPath =
              localFile.path.replaceAll(RegExp(r'\.(jpg|png|jpeg)$', caseSensitive: false), '_thumb.png');
          unawaited(ImagesUtil.generateThumbnailAsync(localFile, thumbPath));
          final cacheKey = ImagesUtil.getFullPath(normalizedPath);
          if (cacheKey.isNotEmpty) {
            ImagesUtil.updateImageCache(cacheKey, localFile);
          } else {
            ImagesUtil.updateImageCache(localFile.path, localFile);
          }
          PaintingBinding.instance.imageCache.evict(FileImage(localFile));
          _downloadRetryStates.remove(retryKey);
          await finalizeSupersededSlotCleanup(
            directory,
            retryKey,
            activeRelativePath: normalizedPath,
          );
          downloaded++;
          if (Get.isRegistered<SyncController>()) {
            SyncController.to.imageSynced.value = baseImagesSynced + downloaded;
            SyncController.to.recalculateEta();
          }
          return true;
        } catch (e) {
          if (_isNotFoundStorageError(e)) {
            final state = _downloadRetryStates.putIfAbsent(
              retryKey,
              () => _ImageDownloadRetryState(),
            );
            state.consecutive404s++;
            state.lastAttempt = DateTime.now().toUtc();
            state.lastWatchUpdatedAt = watch.updatedAt;
            debugPrint(
              'SyncService: Remote image not found (404) for $remoteStoragePath '
              '(attempt ${state.consecutive404s}/$_maxAutomatic404Retries). Keeping local path intact.',
            );
            downloaded++;
            if (Get.isRegistered<SyncController>()) {
              SyncController.to.imageSynced.value = baseImagesSynced + downloaded;
              SyncController.to.recalculateEta();
            }
            return false;
          }

          debugPrint(
            'SyncService: Transient download error for $remoteStoragePath '
            '(attempt $attempt/$maxTransientAttempts): $e',
          );
          if (attempt < maxTransientAttempts) {
            await Future.delayed(const Duration(milliseconds: 500));
          } else {
            hasTransientError = true;
            downloaded++;
            if (Get.isRegistered<SyncController>()) {
              SyncController.to.imageSynced.value = baseImagesSynced + downloaded;
              SyncController.to.recalculateEta();
            }
            return false;
          }
        }
      }
      return false;
    }

    for (final entry in pendingWatchDownloads) {
      final watch = entry.watch;
      final slots = entry.slots;
      final Stopwatch batchSw = Stopwatch()..start();

      final results = await Future.wait(
        slots.map((slot) async {
          final ok = await downloadSlot(
            watch: watch,
            relativePath: slot.relativePath,
            slotName: slot.slotName,
          );
          return (slotIndex: slot.slotIndex, success: ok);
        }),
      );

      batchSw.stop();
      if (Get.isRegistered<SyncController>()) {
        SyncController.to.recordImageBatch(
          count: slots.length,
          elapsed: batchSw.elapsed,
        );
      }

      bool watchModified = false;
      for (final res in results) {
        if (!res.success) continue;
        switch (res.slotIndex) {
          case 0:
            if (watch.frontImageSynced != true) {
              watch.frontImageSynced = true;
              watchModified = true;
            }
            break;
          case 1:
            if (watch.backImageSynced != true) {
              watch.backImageSynced = true;
              watchModified = true;
            }
            break;
          case 2:
            if (watch.lumeImageSynced != true) {
              watch.lumeImageSynced = true;
              watchModified = true;
            }
            break;
        }
      }

      if (watchModified) {
        await watch.save();
      }
    }

    if (Get.isRegistered<SyncController>()) {
      SyncController.to.imageSynced.value = SyncController.to.imageTotal.value;
    }
    return !hasTransientError;
  }
}
