import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/sync/sync_eta_estimator.dart';
import 'package:wristcheck/util/images_util.dart';

enum SyncStatusState {
  upToDate,
  inProgress,
  waitingForConnection,
  syncFailure,
}

enum FirstSyncDirection {
  unknown,
  download,
  upload,
  bidirectional,
}

class SyncController extends GetxController {
  static SyncController get to => Get.find();

  final Rx<SyncStatusState> status = SyncStatusState.upToDate.obs;
  final Rx<DateTime?> lastSyncTime = Rx<DateTime?>(null);
  final RxString errorMessage = ''.obs;
  final Rx<File?> userAvatarFile = Rx<File?>(null);
  final RxInt avatarRevision = 0.obs;

  // First sync & banner state
  final RxBool isFirstSync = false.obs;
  final RxBool isManualSync = false.obs;
  final RxBool shouldShowFirstSyncAlert = false.obs;
  final RxBool isHomeBannerDismissed = false.obs;
  final Rx<FirstSyncDirection> firstSyncDirection = FirstSyncDirection.unknown.obs;

  // ETA estimation
  final SyncEtaEstimator _etaEstimator = SyncEtaEstimator();
  final RxInt estimatedSecondsRemaining = (-1).obs;
  DateTime? _lastEtaUiUpdate;

  @override
  void onInit() {
    super.onInit();
    loadUserAvatar();
  }

  void _evictFileImage(File? file) {
    if (file == null) return;
    try {
      PaintingBinding.instance.imageCache.evict(FileImage(file));
    } catch (_) {
      // Ignore in pure unit tests where Flutter's PaintingBinding is not initialized.
    }
  }

  void setUserAvatar(File? file) {
    final oldFile = userAvatarFile.value;
    _evictFileImage(oldFile);
    if (file != null && file.existsSync()) {
      _evictFileImage(file);
      userAvatarFile.value = file;
    } else {
      userAvatarFile.value = null;
    }
    avatarRevision.value++;
    userAvatarFile.refresh();
  }

  void clearUserAvatar() {
    setUserAvatar(null);
  }

  Future<void> loadUserAvatar() async {
    final file = await ImagesUtil.getLocalAvatar();
    setUserAvatar(file);
  }

  // Phase tracking
  final RxString currentPhase = 'none'.obs; // 'watches', 'accuracy_and_media', 'done'

  final RxInt watchTotal = 0.obs;
  final RxInt watchSynced = 0.obs;

  final RxInt accuracyTotal = 0.obs;
  final RxInt accuracySynced = 0.obs;

  final RxInt imageTotal = 0.obs;
  final RxInt imageSynced = 0.obs;

  void beginSyncSession({
    required bool isFirstSync,
    required bool isManualSync,
    FirstSyncDirection direction = FirstSyncDirection.unknown,
  }) {
    this.isFirstSync.value = isFirstSync;
    this.isManualSync.value = isManualSync;
    firstSyncDirection.value = direction;
    isHomeBannerDismissed.value = false;
    _etaEstimator.reset();
    _lastEtaUiUpdate = null;
    estimatedSecondsRemaining.value = -1;
    watchTotal.value = 0;
    watchSynced.value = 0;
    accuracyTotal.value = 0;
    accuracySynced.value = 0;
    imageTotal.value = 0;
    imageSynced.value = 0;
    errorMessage.value = '';
    currentPhase.value = 'watches';
    status.value = SyncStatusState.inProgress;
  }

  void triggerFirstSyncAlert(FirstSyncDirection direction) {
    firstSyncDirection.value = direction;
    shouldShowFirstSyncAlert.value = true;
  }

  void acknowledgeFirstSyncAlert() {
    shouldShowFirstSyncAlert.value = false;
  }

  void dismissHomeBanner() {
    isHomeBannerDismissed.value = true;
  }

  void recordImageBatch({
    required int count,
    required Duration elapsed,
  }) {
    _etaEstimator.recordBatch(itemCount: count, elapsed: elapsed);
    recalculateEta(force: true);
  }

  void recalculateEta({bool force = false}) {
    final now = DateTime.now();
    if (!force &&
        _lastEtaUiUpdate != null &&
        now.difference(_lastEtaUiUpdate!) < const Duration(milliseconds: 900)) {
      return;
    }

    final int remainingImages =
        (imageTotal.value - imageSynced.value).clamp(0, imageTotal.value);
    final int remainingRecords =
        (watchTotal.value - watchSynced.value).clamp(0, watchTotal.value) +
            (accuracyTotal.value - accuracySynced.value).clamp(0, accuracyTotal.value);

    final Duration? est = _etaEstimator.estimateRemaining(
      remainingImages: remainingImages,
      remainingRecords: remainingRecords,
    );
    estimatedSecondsRemaining.value = est?.inSeconds ?? -1;
    _lastEtaUiUpdate = now;
  }

  void setStatus(SyncStatusState newStatus, {String? error}) {
    status.value = newStatus;
    if (newStatus == SyncStatusState.upToDate || newStatus == SyncStatusState.syncFailure) {
      lastSyncTime.value = DateTime.now();
      currentPhase.value = 'done';
    }
    if (newStatus == SyncStatusState.upToDate) {
      watchSynced.value = watchTotal.value;
      accuracySynced.value = accuracyTotal.value;
      imageSynced.value = imageTotal.value;
      isFirstSync.value = false;
      isManualSync.value = false;
      estimatedSecondsRemaining.value = 0;
    } else if (newStatus == SyncStatusState.syncFailure ||
        newStatus == SyncStatusState.waitingForConnection) {
      estimatedSecondsRemaining.value = -1;
    }
    if (error != null) {
      errorMessage.value = error;
    }
  }

  void resetForSignOut() {
    status.value = SyncStatusState.waitingForConnection;
    lastSyncTime.value = null;
    errorMessage.value = '';
    isFirstSync.value = false;
    isManualSync.value = false;
    shouldShowFirstSyncAlert.value = false;
    isHomeBannerDismissed.value = false;
    firstSyncDirection.value = FirstSyncDirection.unknown;
    _etaEstimator.reset();
    _lastEtaUiUpdate = null;
    estimatedSecondsRemaining.value = -1;
    currentPhase.value = 'none';
    watchTotal.value = 0;
    watchSynced.value = 0;
    accuracyTotal.value = 0;
    accuracySynced.value = 0;
    imageTotal.value = 0;
    imageSynced.value = 0;
    clearUserAvatar();
  }

  double get watchProgress {
    if (watchTotal.value == 0) {
      return status.value == SyncStatusState.inProgress ? 0.0 : 1.0;
    }
    return (watchSynced.value / watchTotal.value).clamp(0.0, 1.0);
  }

  double get accuracyProgress {
    if (accuracyTotal.value == 0) {
      return status.value == SyncStatusState.inProgress ? 0.0 : 1.0;
    }
    return (accuracySynced.value / accuracyTotal.value).clamp(0.0, 1.0);
  }

  double get imageProgress {
    if (imageTotal.value == 0) {
      return status.value == SyncStatusState.inProgress ? 0.0 : 1.0;
    }
    return (imageSynced.value / imageTotal.value).clamp(0.0, 1.0);
  }

  double get overallProgress {
    if (status.value == SyncStatusState.upToDate) return 1.0;
    final double w = watchTotal.value == 0 ? 0.0 : watchProgress;
    final double a = accuracyTotal.value == 0 ? 0.0 : accuracyProgress;
    final double i = imageTotal.value == 0 ? 0.0 : imageProgress;

    if (imageTotal.value > 0) {
      return (0.15 * w + 0.15 * a + 0.70 * i).clamp(0.0, 1.0);
    }
    if (watchTotal.value == 0 && accuracyTotal.value == 0) {
      return 0.0;
    }
    return (0.5 * w + 0.5 * a).clamp(0.0, 1.0);
  }

  bool get showHomeSyncBanner {
    if (status.value != SyncStatusState.inProgress) return false;
    if (isHomeBannerDismissed.value) return false;
    return isFirstSync.value || isManualSync.value || imageTotal.value > 1;
  }

  bool get isWatchComplete => watchTotal.value > 0 && watchSynced.value >= watchTotal.value;
  bool get isAccuracyComplete => accuracyTotal.value > 0 && accuracySynced.value >= accuracyTotal.value;
  bool get isImageComplete => imageTotal.value > 0 && imageSynced.value >= imageTotal.value;

  String formatEtaText(AppLocalizations? l) {
    final int seconds = estimatedSecondsRemaining.value;
    if (seconds < 0) {
      if (currentPhase.value == 'accuracy_and_media' && imageTotal.value == 0) {
        return l?.syncEtaAlmostDone ?? "Almost done...";
      }
      return l?.syncEtaEstimating ?? "Estimating time remaining...";
    }

    final quantized = SyncEtaEstimator.quantizeRemaining(Duration(seconds: seconds));
    if (quantized == null) {
      return l?.syncEtaEstimating ?? "Estimating time remaining...";
    }

    switch (quantized.unit) {
      case 'almost_done':
        return l?.syncEtaAlmostDone ?? "Almost done...";
      case 'less_than_15s':
        return l?.syncEtaLessThan15s ?? "Less than 15 seconds remaining";
      case 'seconds':
        return l?.syncEtaSeconds(quantized.value) ?? "~${quantized.value} sec remaining";
      case 'minutes':
        return l?.syncEtaMinutes(quantized.value) ?? "~${quantized.value} min remaining";
      case 'hours_minutes':
        final int hours = quantized.value ~/ 60;
        final int mins = quantized.value % 60;
        return l?.syncEtaHoursMinutes(hours, mins) ?? "~${hours}h ${mins}m remaining";
      default:
        return l?.syncEtaEstimating ?? "Estimating time remaining...";
    }
  }

  String get etaText {
    final l = Get.context != null ? AppLocalizations.of(Get.context!) : null;
    return formatEtaText(l);
  }

  String get statusText {
    final l = Get.context != null ? AppLocalizations.of(Get.context!) : null;
    switch (status.value) {
      case SyncStatusState.upToDate:
        return l?.syncStatusUpToDate ?? "Up to date";
      case SyncStatusState.inProgress:
        return l?.syncStatusInProgress ?? "In Progress";
      case SyncStatusState.waitingForConnection:
        return l?.syncStatusWaitingForConnection ?? "Waiting for connection";
      case SyncStatusState.syncFailure:
        return l?.syncStatusFailure ?? "Sync Failure";
    }
  }

  Widget get trailingIcon {
    switch (status.value) {
      case SyncStatusState.upToDate:
        return const FaIcon(FontAwesomeIcons.check, color: Colors.green);
      case SyncStatusState.inProgress:
        return const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        );
      case SyncStatusState.waitingForConnection:
        return const FaIcon(FontAwesomeIcons.triangleExclamation, color: Colors.orange);
      case SyncStatusState.syncFailure:
        return const FaIcon(FontAwesomeIcons.xmark, color: Colors.red);
    }
  }

  String get subtitleText {
    final l = Get.context != null ? AppLocalizations.of(Get.context!) : null;
    if (lastSyncTime.value == null) {
      return l?.syncLastSyncNever ?? "Last Sync: Never";
    }
    final formattedTime = DateFormat('yyyy-MM-dd HH:mm:ss').format(lastSyncTime.value!);
    return l != null ? l.syncLastSyncTime(formattedTime) : "Last Sync: $formattedTime";
  }
}
