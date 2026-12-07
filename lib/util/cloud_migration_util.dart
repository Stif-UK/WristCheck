import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive.dart';
import 'package:uuid/uuid.dart';
import 'package:wristcheck/boxes.dart';
import 'package:wristcheck/model/watch_methods.dart';
import 'package:wristcheck/model/watches.dart';
import 'package:wristcheck/sync/sync_service.dart';

class UuidRegenerationResult {
  final int watchesUpdated;
  final int measurementsUpdated;
  final int orphanedMeasurementsUpdated;

  const UuidRegenerationResult({
    required this.watchesUpdated,
    required this.measurementsUpdated,
    required this.orphanedMeasurementsUpdated,
  });
}

class CloudMigrationUtil {

  static void migrateExistingWatches({bool forceDirty = false}) {
    final box = Boxes.getWatches();
    bool anyModified = false;

    for (var watch in box.values) {
      bool watchModified = false;

      // 1. Assign UUID if missing or empty
      if (watch.id == null || watch.id!.isEmpty) {
        watch.id = const Uuid().v4();
        watch.isDirty = true;
        watchModified = true;
      }

      // 2. Assign updatedAt timestamp if missing or out of valid sync range
      if (watch.updatedAt == null || !Watches.isValidSyncDate(watch.updatedAt!)) {
        watch.updatedAt = DateTime.now().toUtc();
        watch.isDirty = true;
        watchModified = true;
      }

      // 3. Sanitize any corrupted/out-of-range dates so Postgres sync cannot fail
      bool dateCorrupted = false;
      if (watch.purchaseDate != null && !Watches.isValidSyncDate(watch.purchaseDate!)) {
        watch.purchaseDate = null;
        dateCorrupted = true;
      }
      if (watch.lastServicedDate != null && !Watches.isValidSyncDate(watch.lastServicedDate!)) {
        watch.lastServicedDate = null;
        dateCorrupted = true;
      }
      if (watch.nextServiceDue != null && !Watches.isValidSyncDate(watch.nextServiceDue!)) {
        watch.nextServiceDue = WatchMethods.calculateNextService(
          watch.purchaseDate,
          watch.lastServicedDate,
          watch.serviceInterval,
        );
        dateCorrupted = true;
      }
      if (watch.soldDate != null && !Watches.isValidSyncDate(watch.soldDate!)) {
        watch.soldDate = null;
        dateCorrupted = true;
      }
      if (watch.deliveryDate != null && !Watches.isValidSyncDate(watch.deliveryDate!)) {
        watch.deliveryDate = null;
        dateCorrupted = true;
      }
      if (watch.warrantyEndDate != null && !Watches.isValidSyncDate(watch.warrantyEndDate!)) {
        watch.warrantyEndDate = null;
        dateCorrupted = true;
      }
      if (watch.wearList.any((d) => !Watches.isValidSyncDate(d))) {
        watch.wearList = watch.wearList.where(Watches.isValidSyncDate).toList();
        dateCorrupted = true;
      }
      if (dateCorrupted) {
        watch.updatedAt = DateTime.now().toUtc();
        watch.isDirty = true;
        watchModified = true;
      }

      // 4. Ensure sync flags are initialized without forcing already-synced watches dirty on every launch
      if (watch.isDeleted == null) {
        watch.isDeleted = false;
        watchModified = true;
      }
      if (watch.isDirty == null) {
        watch.isDirty = true;
        watchModified = true;
      }
      if (watch.frontImageSynced == null) {
        watch.frontImageSynced = (watch.frontImagePath == null || watch.frontImagePath!.trim().isEmpty);
        watchModified = true;
      }
      if (watch.backImageSynced == null) {
        watch.backImageSynced = (watch.backImagePath == null || watch.backImagePath!.trim().isEmpty);
        watchModified = true;
      }
      if (watch.lumeImageSynced == null) {
        watch.lumeImageSynced = (watch.lumeImagePath == null || watch.lumeImagePath!.trim().isEmpty);
        watchModified = true;
      }

      if (forceDirty) {
        watch.isDirty = true;
        watch.frontImageSynced = (watch.frontImagePath == null || watch.frontImagePath!.trim().isEmpty);
        watch.backImageSynced = (watch.backImagePath == null || watch.backImagePath!.trim().isEmpty);
        watch.lumeImageSynced = (watch.lumeImagePath == null || watch.lumeImagePath!.trim().isEmpty);
        watchModified = true;
      }

      if (watchModified) {
        watch.save(); // Persist changes back to Hive
        anyModified = true;
      }
    }

    if (anyModified) {
      debugPrint('Successfully migrated local watches for cloud sync.');
    }
  }

  /// Developer-only helper: mints fresh UUIDs for all local watches and measurements
  /// while preserving parent-child watchId links, marks everything dirty for full upload,
  /// and resets incremental sync cursors. Useful when cloning a backup into a separate
  /// cloud account to avoid primary-key / RLS collisions.
  static Future<UuidRegenerationResult> regenerateAllCloudUuids({
    bool triggerSync = true,
  }) async {
    const uuid = Uuid();
    final watchBox = Boxes.getWatches();
    final Map<String, String> oldToNewWatchUuid = {};
    final Map<dynamic, String> watchKeyToNewUuid = {};
    int watchesUpdated = 0;

    for (final watch in watchBox.values) {
      final oldId = watch.id;
      final newId = uuid.v4();

      if (watch.isDeleted != true) {
        if (oldId != null && oldId.trim().isNotEmpty) {
          oldToNewWatchUuid[oldId] = newId;
        }
        if (watch.key != null) {
          watchKeyToNewUuid[watch.key] = newId;
        }
        watchesUpdated++;
      }

      watch.id = newId;
      watch.updatedAt = DateTime.now().toUtc();
      watch.isDeleted ??= false;
      watch.isDirty = true;
      watch.frontImageSynced =
          watch.frontImagePath == null || watch.frontImagePath!.trim().isEmpty;
      watch.backImageSynced =
          watch.backImagePath == null || watch.backImagePath!.trim().isEmpty;
      watch.lumeImageSynced =
          watch.lumeImagePath == null || watch.lumeImagePath!.trim().isEmpty;

      if (watch.isInBox) {
        await watch.save();
      }
    }

    int measurementsUpdated = 0;
    int orphanedMeasurementsUpdated = 0;
    if (Hive.isBoxOpen('AccuracyBox')) {
      final measurementBox = Boxes.getMeasurements();
      for (final measurement in measurementBox.values) {
        final String? newWatchId =
            (measurement.watchId != null ? oldToNewWatchUuid[measurement.watchId] : null) ??
                watchKeyToNewUuid[measurement.watchKey];

        measurement.id = uuid.v4();
        if (newWatchId != null) {
          measurement.watchId = newWatchId;
          if (measurement.isDeleted != true) {
            measurementsUpdated++;
          }
        } else if (measurement.isDeleted != true) {
          orphanedMeasurementsUpdated++;
        }

        measurement.updatedAt = DateTime.now().toUtc();
        measurement.isDeleted ??= false;
        measurement.isDirty = true;

        if (measurement.isInBox) {
          await measurement.save();
        }
      }
    }

    SyncService.clearIncrementalSyncCursors();

    if (watchesUpdated > 0 && triggerSync) {
      unawaited(SyncService.syncData(manualSync: true));
    }

    return UuidRegenerationResult(
      watchesUpdated: watchesUpdated,
      measurementsUpdated: measurementsUpdated,
      orphanedMeasurementsUpdated: orphanedMeasurementsUpdated,
    );
  }

}
