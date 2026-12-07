import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_ce/hive.dart';
import 'package:wristcheck/boxes.dart';
import 'package:wristcheck/copy/dialogs.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';
import 'package:wristcheck/model/watches.dart';
import 'package:path_provider/path_provider.dart';
import 'package:wristcheck/privacy/biometric_lock_wrapper.dart';
import 'package:wristcheck/sync/sync_service.dart';
import 'package:wristcheck/util/accuracy_migration_util.dart';
import 'package:wristcheck/util/cloud_migration_util.dart';
import 'package:wristcheck/util/images_util.dart';

class RejectedImageRestoreItem {
  final String fileName;
  final String reason;

  const RejectedImageRestoreItem({
    required this.fileName,
    required this.reason,
  });
}

class ImageRestoreResult {
  final String sourceDirectoryPath;
  final int totalFilesScanned;
  final int matchedByPathCount;
  final int matchedByFilenameCount;
  final int watchesUpdatedCount;
  final List<RejectedImageRestoreItem> rejectedFiles;
  final bool databaseWasEmpty;

  const ImageRestoreResult({
    required this.sourceDirectoryPath,
    required this.totalFilesScanned,
    required this.matchedByPathCount,
    required this.matchedByFilenameCount,
    required this.watchesUpdatedCount,
    required this.rejectedFiles,
    required this.databaseWasEmpty,
  });

  int get restoredCount => matchedByPathCount + matchedByFilenameCount;
  int get rejectedCount => rejectedFiles.length;
}

class BackupRestoreMethods {
  static bool isPickingFile = false;
  static const MethodChannel _safChannel =
      MethodChannel('com.stifdev.wristcheck/saf');

  static Future<String?> pickBackupLocation() async {
    String? selectedDirectory = await FilePicker.getDirectoryPath();
    if (selectedDirectory == null) {
      return null;
    } else {
      return selectedDirectory;
    }
  }

  static Future<ShareResult> shareBackup() async {
    final box = Boxes.getWatches();
    final boxPath = box.path;
    var result = await Share.shareXFiles([XFile(boxPath!)]);

    if (result.status == ShareResultStatus.success) {
      WristCheckDialogs.getWatchboxBackupSuccessDialog();
    }

    return result;
  }

  static Future<void> backupWatchBox<Watches>(String backupPath) async {

    final box = Boxes.getWatches();
    final boxPath = box.path;

    try {
      bool _errored = false;
      backupPath = backupPath+"/watchbox.hive";
      await File(boxPath!).copy(backupPath).onError((error, stackTrace) {
        _errored = true;
        WristCheckDialogs.getBackupFailedDialog(error.toString());
        throw Exception();
      }
      ).whenComplete(() => _errored? print("errored"):File(backupPath).exists().then((_) => WristCheckDialogs.getBackupSuccessDialog()));

    } catch(e) {
      print("Caught exception: $e");
    } 

  }

  static restoreWatchBox(File watchbox) async {
    bool _errored = false;
    try {
      final box = Boxes.getWatches();
      final boxPath = box.path;
      debugPrint('Restore: Target boxPath = $boxPath, source watchbox path = ${watchbox.path}');

      // 1. Close the open box before replacing the file
      if (box.isOpen) {
        await box.close();
      }

      // 2. Read bytes from picked backup file and write directly to active box path
      if (boxPath != null) {
        final activeFile = File(boxPath);
        if (await activeFile.exists()) {
          await activeFile.delete();
        }
        
        final bytes = await watchbox.readAsBytes();
        await activeFile.writeAsBytes(bytes);
        debugPrint('Restore: Successfully wrote ${bytes.length} bytes from backup file to $boxPath');
      }
    } catch(e, stackTrace) {
      _errored = true;
      debugPrint('Restore error: $e');
      debugPrint(stackTrace.toString());
      WristCheckDialogs.getRestoreFailedDialog(e.toString());
    } finally {
      if (_errored) {
        debugPrint("Restore finally called with error");
        if (!Hive.isBoxOpen("WatchBox")) {
          await Hive.openBox<Watches>("WatchBox");
        }
      } else {
        debugPrint("Restore successful, re-opening box and running migration...");
        // 3. Re-open the box
        await Hive.openBox<Watches>("WatchBox");

        // 4. Run migration to assign UUIDs and mark all restored watches and measurements as dirty
        CloudMigrationUtil.migrateExistingWatches(forceDirty: true);
        AccuracyMigrationUtil.migrateExistingMeasurements();
        await Boxes.getWatches().flush();
        if (Hive.isBoxOpen("AccuracyBox")) {
          await Boxes.getMeasurements().flush();
        }

        // 5. Trigger database sync to push restored collection to Supabase
        unawaited(SyncService.syncData(manualSync: true));

        WristCheckDialogs.getRestoreSuccessDialog();
      }
    }
  }


  /*
  This method is called during the RESTORE process to select the backup file to restore from.
  Updated to clear any file cache before selecting the file to ensure an old version of the watchbox
  isn't utilised for the restore.
   */
  static Future<File?> pickBackupFile() async {
    isPickingFile = true;
    FilePicker.clearTemporaryFiles();
    FilePickerResult? result;
    try {
      result = await FilePicker.pickFiles();
    } finally {
      isPickingFile = false;
    }
    File? file;

    if (result != null) {
      String fileName = p.basename(result.files.single.path!);
      fileName == "watchbox.hive"? file = File(result.files.single.path!): WristCheckDialogs.getIncorrectFilenameDialog(fileName);
    }
    return file;
  }

  static Future<String?> pickImageRestoreDirectory() async {
    isPickingFile = true;
    try {
      return await BiometricLockWrapper.suppressLockDuring(() async {
        if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
          return await _safChannel.invokeMethod<String>('pickDirectoryUri');
        }
        return await FilePicker.getDirectoryPath();
      });
    } finally {
      isPickingFile = false;
    }
  }

  static Future<({String stagingDirPath, List<RejectedImageRestoreItem> downloadErrors})>
      _stageSafDirectory(String treeUri) async {
    try {
      final Map<dynamic, dynamic>? response =
          await _safChannel.invokeMapMethod<dynamic, dynamic>(
        'stageSafDirectory',
        {'uri': treeUri},
      );
      final String? stagingDirPath = response?['stagingDir'] as String?;
      if (stagingDirPath == null || stagingDirPath.trim().isEmpty) {
        throw FileSystemException(
          'Selected directory could not be read',
          treeUri,
        );
      }

      final List<RejectedImageRestoreItem> errors = [];
      final rawErrors = response?['downloadErrors'];
      if (rawErrors is List) {
        for (final item in rawErrors) {
          if (item is Map) {
            final fileName = item['fileName']?.toString() ?? 'Unknown file';
            final reason =
                item['reason']?.toString() ?? 'Failed to read file';
            errors.add(
              RejectedImageRestoreItem(fileName: fileName, reason: reason),
            );
          }
        }
      }

      return (stagingDirPath: stagingDirPath, downloadErrors: errors);
    } on PlatformException catch (e) {
      throw FileSystemException(
        e.message ?? 'Failed to read selected directory',
        treeUri,
      );
    }
  }

  static Future<ImageRestoreResult> restoreWatchImagesFromDirectory(
    String sourceDirectoryPath, {
    Directory? appDocsDirOverride,
    bool triggerSync = true,
  }) async {
    String effectiveDirectoryPath = sourceDirectoryPath;
    Directory? stagingDirectory;
    final List<RejectedImageRestoreItem> preStagingRejectedFiles = [];

    if (sourceDirectoryPath.startsWith('content://') ||
        sourceDirectoryPath.startsWith('file://')) {
      final staged = await _stageSafDirectory(sourceDirectoryPath);
      effectiveDirectoryPath = staged.stagingDirPath;
      stagingDirectory = Directory(staged.stagingDirPath);
      preStagingRejectedFiles.addAll(staged.downloadErrors);
    }

    try {
      final Directory sourceDir = Directory(effectiveDirectoryPath);
      if (!await sourceDir.exists()) {
        throw FileSystemException(
          'Selected directory does not exist',
          sourceDirectoryPath,
        );
      }

      final Directory appDocsDir =
          appDocsDirOverride ?? await getApplicationDocumentsDirectory();

      final List<File> allFiles = (await sourceDir.list().toList())
          .whereType<File>()
          .where((f) => !p.basename(f.path).startsWith('.'))
          .toList()
        ..sort((a, b) => p.basename(a.path).compareTo(p.basename(b.path)));

      final RegExp thumbSuffix = RegExp(r'_thumb\.png$', caseSensitive: false);
      final RegExp imageExt =
          RegExp(r'\.(jpg|jpeg|png)$', caseSensitive: false);
      final RegExp slotSuffix =
          RegExp(r'^(.*)_(front|back|lume)$', caseSensitive: false);

      final List<File> candidateImages = [];
      final List<RejectedImageRestoreItem> rejectedFiles = [
        ...preStagingRejectedFiles,
      ];

    for (final file in allFiles) {
      final fileName = p.basename(file.path);
      if (thumbSuffix.hasMatch(fileName)) {
        rejectedFiles.add(
          RejectedImageRestoreItem(
            fileName: fileName,
            reason: 'Thumbnail file skipped',
          ),
        );
      } else if (imageExt.hasMatch(fileName)) {
        candidateImages.add(file);
      } else {
        rejectedFiles.add(
          RejectedImageRestoreItem(
            fileName: fileName,
            reason: 'Unsupported file type',
          ),
        );
      }
    }

    final List<Watches> watches = Boxes.getAllWatches();
    final Set<Watches> modifiedWatches = {};
    final Set<String> restoredSlotKeys = {};

    String watchSlotKey(Watches watch, int slot) =>
        '${watch.key ?? watch.id ?? identityHashCode(watch)}_$slot';

    String? getSlotPath(Watches watch, int slot) {
      switch (slot) {
        case 0:
          return watch.frontImagePath;
        case 1:
          return watch.backImagePath;
        case 2:
          return watch.lumeImagePath;
        default:
          return null;
      }
    }

    void setSlotPathAndDirty(Watches watch, int slot, String relativePath) {
      switch (slot) {
        case 0:
          watch.frontImagePath = relativePath;
          watch.frontImageSynced = false;
          break;
        case 1:
          watch.backImagePath = relativePath;
          watch.backImageSynced = false;
          break;
        case 2:
          watch.lumeImagePath = relativePath;
          watch.lumeImageSynced = false;
          break;
      }
      watch.ensureInitialized();
      watch.isDirty = true;
      watch.updatedAt = DateTime.now().toUtc();
    }

    String normalizeRelativePath(String rel) {
      final trimmed = rel.trim();
      return trimmed.startsWith('/') ? trimmed : '/$trimmed';
    }

    Future<void> installImageFile(File sourceFile, String relativePath) async {
      final normalizedRel = normalizeRelativePath(relativePath);
      final destFile = File('${appDocsDir.path}$normalizedRel');
      await destFile.parent.create(recursive: true);

      if (p.canonicalize(sourceFile.path) != p.canonicalize(destFile.path)) {
        await sourceFile.copy(destFile.path);
      }

      ImagesUtil.updateImageCache(destFile.path, destFile);
      try {
        PaintingBinding.instance.imageCache.evict(FileImage(destFile));
      } catch (_) {}

      final thumbPath = destFile.path.replaceAll(
        RegExp(r'\.(jpg|png|jpeg)$', caseSensitive: false),
        '_thumb.png',
      );
      unawaited(ImagesUtil.generateThumbnailAsync(destFile, thumbPath));
    }

    // Build Pass 1 lookup from existing image paths stored in Watch records
    final Map<String, List<({Watches watch, int slot})>> pathBasenameLookup = {};
    final Set<String> claimedRelativePathsLower = {};

    for (final watch in watches) {
      for (int slot = 0; slot < 3; slot++) {
        final slotPath = getSlotPath(watch, slot);
        if (slotPath != null && slotPath.trim().isNotEmpty) {
          final normalized = normalizeRelativePath(slotPath);
          claimedRelativePathsLower.add(normalized.toLowerCase());
          final base = p.basename(normalized).toLowerCase();
          if (base.isNotEmpty) {
            pathBasenameLookup
                .putIfAbsent(base, () => [])
                .add((watch: watch, slot: slot));
          }
        }
      }
    }

    int matchedByPathCount = 0;
    int matchedByFilenameCount = 0;
    final List<File> unmatchedImages = [];

    // Pass 1: Use paths already stored in watch records first
    for (final file in candidateImages) {
      final fileName = p.basename(file.path);
      final candidates = pathBasenameLookup[fileName.toLowerCase()];

      ({Watches watch, int slot})? target;
      if (candidates != null) {
        for (final candidate in candidates) {
          if (!restoredSlotKeys
              .contains(watchSlotKey(candidate.watch, candidate.slot))) {
            target = candidate;
            break;
          }
        }
      }

      if (target == null) {
        unmatchedImages.add(file);
        continue;
      }

      final existingRelPath = getSlotPath(target.watch, target.slot)!;
      try {
        await installImageFile(file, existingRelPath);
        setSlotPathAndDirty(target.watch, target.slot, normalizeRelativePath(existingRelPath));
        restoredSlotKeys.add(watchSlotKey(target.watch, target.slot));
        modifiedWatches.add(target.watch);
        matchedByPathCount++;
      } catch (e) {
        rejectedFiles.add(
          RejectedImageRestoreItem(
            fileName: fileName,
            reason: 'Failed to copy file: $e',
          ),
        );
      }
    }

    bool slotHasExistingFileOnDisk(Watches watch, int slot) {
      if (restoredSlotKeys.contains(watchSlotKey(watch, slot))) {
        return true;
      }
      final existingPath = getSlotPath(watch, slot);
      if (existingPath == null || existingPath.trim().isEmpty) {
        return false;
      }
      final normalized = normalizeRelativePath(existingPath);
      return File('${appDocsDir.path}$normalized').existsSync();
    }

    String buildUniqueDestRelativePath(String fileName) {
      final candidate = '/img/$fileName';
      final candidateFile = File('${appDocsDir.path}$candidate');
      if (!claimedRelativePathsLower.contains(candidate.toLowerCase()) &&
          !candidateFile.existsSync()) {
        claimedRelativePathsLower.add(candidate.toLowerCase());
        return candidate;
      }

      final base = p.basenameWithoutExtension(fileName);
      final ext = p.extension(fileName);
      int suffix = 1;
      while (true) {
        final next = '/img/${base}_$suffix$ext';
        final nextFile = File('${appDocsDir.path}$next');
        if (!claimedRelativePathsLower.contains(next.toLowerCase()) &&
            !nextFile.existsSync()) {
          claimedRelativePathsLower.add(next.toLowerCase());
          return next;
        }
        suffix++;
      }
    }

    // Pass 2: Best-effort filename matching for images with no associated watch path
    for (final file in unmatchedImages) {
      final fileName = p.basename(file.path);
      if (watches.isEmpty) {
        rejectedFiles.add(
          RejectedImageRestoreItem(
            fileName: fileName,
            reason: 'No watches found in database',
          ),
        );
        continue;
      }

      final baseNoExt = p.basenameWithoutExtension(fileName);
      final slotMatch = slotSuffix.firstMatch(baseNoExt);
      if (slotMatch == null) {
        rejectedFiles.add(
          RejectedImageRestoreItem(
            fileName: fileName,
            reason: 'Filename does not specify slot (_front, _back, or _lume)',
          ),
        );
        continue;
      }

      final String stem = slotMatch.group(1)!;
      final String slotLabel = slotMatch.group(2)!.toLowerCase();
      final int slot = slotLabel == 'front' ? 0 : (slotLabel == 'back' ? 1 : 2);
      final String stemAlpha =
          stem.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toLowerCase();

      Watches? matchedWatch;
      Watches? alreadyOccupiedWatch;

      // Check tiers:
      // 0: <6-digit-ts><key><manufacturer+model>
      // 1: <6-digit-ts><digits><manufacturer+model> (shifted Hive keys)
      // 2: <manufacturer+model> (stripped timestamp/key)
      for (int tier = 0; tier < 3 && matchedWatch == null; tier++) {
        for (final watch in watches) {
          final safeBrandModel = '${watch.manufacturer}${watch.model}'
              .replaceAll(RegExp(r'[^A-Za-z0-9]'), '')
              .toLowerCase();
          if (safeBrandModel.isEmpty) continue;

          bool isMatch = false;
          if (tier == 0) {
            if (watch.key != null) {
              final pattern = RegExp(
                '^\\d{6}${RegExp.escape(watch.key.toString())}${RegExp.escape(safeBrandModel)}\$',
                caseSensitive: false,
              );
              isMatch = pattern.hasMatch(stemAlpha);
            }
          } else if (tier == 1) {
            final pattern = RegExp(
              '^\\d{6}\\d*${RegExp.escape(safeBrandModel)}\$',
              caseSensitive: false,
            );
            isMatch = pattern.hasMatch(stemAlpha);
          } else {
            isMatch = stemAlpha == safeBrandModel;
          }

          if (!isMatch) continue;

          if (!slotHasExistingFileOnDisk(watch, slot)) {
            matchedWatch = watch;
            break;
          } else {
            alreadyOccupiedWatch ??= watch;
          }
        }
      }

      if (matchedWatch == null) {
        rejectedFiles.add(
          RejectedImageRestoreItem(
            fileName: fileName,
            reason: alreadyOccupiedWatch != null
                ? "Watch '${alreadyOccupiedWatch.toString()}' already has a $slotLabel image"
                : 'No matching watch found in database',
          ),
        );
        continue;
      }

      final destRelPath = buildUniqueDestRelativePath(fileName);
      try {
        await installImageFile(file, destRelPath);
        setSlotPathAndDirty(matchedWatch, slot, destRelPath);
        restoredSlotKeys.add(watchSlotKey(matchedWatch, slot));
        modifiedWatches.add(matchedWatch);
        matchedByFilenameCount++;
      } catch (e) {
        rejectedFiles.add(
          RejectedImageRestoreItem(
            fileName: fileName,
            reason: 'Failed to copy file: $e',
          ),
        );
      }
    }

    for (final watch in modifiedWatches) {
      if (watch.isInBox) {
        await watch.save();
      }
    }

    final int totalRestored = matchedByPathCount + matchedByFilenameCount;
    if (totalRestored > 0 && triggerSync) {
      unawaited(SyncService.syncData(manualSync: true));
    }

      return ImageRestoreResult(
        sourceDirectoryPath: sourceDirectoryPath,
        totalFilesScanned: allFiles.length + preStagingRejectedFiles.length,
        matchedByPathCount: matchedByPathCount,
        matchedByFilenameCount: matchedByFilenameCount,
        watchesUpdatedCount: modifiedWatches.length,
        rejectedFiles: rejectedFiles,
        databaseWasEmpty: watches.isEmpty,
      );
    } finally {
      if (stagingDirectory != null) {
        try {
          if (await stagingDirectory.exists()) {
            await stagingDirectory.delete(recursive: true);
          }
        } catch (_) {}
      }
    }
  }

  static Future<ShareResult?> imageBackup() async {
    final box = Boxes.getAllWatches();
    final directory = await getApplicationDocumentsDirectory();
    // final boxPath = box.path;
    // var result = await Share.shareXFiles([XFile(boxPath!)]);
    List<XFile> shareList = [];
    for(Watches watch in box){
      var frontImage = "${directory.path}${watch.frontImagePath}";
      var backImage = "${directory.path}${watch.backImagePath}";
      var lumeImage = "${directory.path}${watch.lumeImagePath}";
      final frontExists = watch.frontImagePath != null && watch.frontImagePath!.isNotEmpty && await File(frontImage).exists();
      final backExists = watch.backImagePath != null && watch.backImagePath!.isNotEmpty && await File(backImage).exists();
      final lumeExists = watch.lumeImagePath != null && watch.lumeImagePath!.isNotEmpty && await File(lumeImage).exists();

      if(frontExists){ shareList.add(XFile(frontImage));}
      if(backExists){ shareList.add(XFile(backImage));}
      if(lumeExists){ shareList.add(XFile(lumeImage));}
    }


    var result;
    if (shareList.isNotEmpty) {
      try {
        result = await Share.shareXFiles(shareList);
        int imgCount = shareList.length;

        if (result.status == ShareResultStatus.success) {
          WristCheckDialogs.getImageBackupSuccessDialog(imgCount);
        }
      } on Exception catch (e) {
        WristCheckDialogs.getFailedToBackupImages(e);
      }
    } else {
      WristCheckDialogs.getNoImagesFoundDialog();
      result = null;
    }

    return result;
  }

}
