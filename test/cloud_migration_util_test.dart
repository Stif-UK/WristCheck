import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:wristcheck/model/measurement.dart';
import 'package:wristcheck/model/watches.dart';
import 'package:wristcheck/sync/sync_service.dart';
import 'package:wristcheck/util/cloud_migration_util.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('wristcheck_migration_test_');
    Hive.init(tempDir.path);
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(WatchesAdapter());
    }
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(MeasurementAdapter());
    }
  });

  setUp(() async {
    SyncService.clearIncrementalSyncCursors();
    if (Hive.isBoxOpen('WatchBox')) {
      await Hive.box<Watches>('WatchBox').clear();
    } else {
      await Hive.openBox<Watches>('WatchBox');
    }
    if (Hive.isBoxOpen('AccuracyBox')) {
      await Hive.box<Measurement>('AccuracyBox').clear();
    } else {
      await Hive.openBox<Measurement>('AccuracyBox');
    }
  });

  tearDownAll(() async {
    if (Hive.isBoxOpen('AccuracyBox')) {
      await Hive.box<Measurement>('AccuracyBox').close();
    }
    if (Hive.isBoxOpen('WatchBox')) {
      await Hive.box<Watches>('WatchBox').close();
    }
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Watches buildBaseWatch({
    String? id,
    DateTime? updatedAt,
    bool? isDirty,
    bool? isDeleted,
    String? frontImagePath,
    String? backImagePath,
    String? lumeImagePath,
    bool? frontImageSynced,
    bool? backImageSynced,
    bool? lumeImageSynced,
  }) {
    return Watches.fromJson({
      'id': id,
      'manufacturer': 'Omega',
      'model': 'Speedmaster',
      'favourite': false,
      'service_interval': 5,
      'wear_list': <String>[],
      'front_image_path': frontImagePath,
      'back_image_path': backImagePath,
      'lume_image_path': lumeImagePath,
      'updated_at': updatedAt?.toIso8601String(),
      'is_deleted': isDeleted ?? false,
      'front_image_synced': frontImageSynced ?? false,
      'back_image_synced': backImageSynced ?? false,
      'lume_image_synced': lumeImageSynced ?? false,
    })
      ..id = id
      ..updatedAt = updatedAt
      ..isDirty = isDirty
      ..isDeleted = isDeleted
      ..frontImageSynced = frontImageSynced
      ..backImageSynced = backImageSynced
      ..lumeImageSynced = lumeImageSynced;
  }

  test('migrateExistingWatches does not re-dirty already-synced watches', () async {
    final box = Hive.box<Watches>('WatchBox');
    final syncedTime = DateTime.utc(2026, 1, 1);
    final watch = buildBaseWatch(
      id: 'watch-1',
      updatedAt: syncedTime,
      isDirty: false,
      isDeleted: false,
      frontImagePath: '/img/f.jpg',
      backImagePath: '/img/b.jpg',
      lumeImagePath: '/img/l.jpg',
      frontImageSynced: true,
      backImageSynced: true,
      lumeImageSynced: true,
    );
    await box.add(watch);

    CloudMigrationUtil.migrateExistingWatches();

    final saved = box.values.first;
    expect(saved.isDirty, isFalse);
    expect(saved.frontImageSynced, isTrue);
    expect(saved.backImageSynced, isTrue);
    expect(saved.lumeImageSynced, isTrue);
    expect(saved.updatedAt, syncedTime);
  });

  test('migrateExistingWatches initializes missing sync metadata and marks dirty', () async {
    final box = Hive.box<Watches>('WatchBox');
    final watch = buildBaseWatch(
      frontImagePath: '/img/f.jpg',
      backImagePath: '',
      lumeImagePath: '/img/l.jpg',
    );
    await box.add(watch);

    CloudMigrationUtil.migrateExistingWatches();

    final saved = box.values.first;
    expect(saved.id, isNotNull);
    expect(saved.id, isNotEmpty);
    expect(saved.updatedAt, isNotNull);
    expect(saved.isDeleted, isFalse);
    expect(saved.isDirty, isTrue);
    expect(saved.frontImageSynced, isFalse);
    expect(saved.backImageSynced, isTrue);
    expect(saved.lumeImageSynced, isFalse);
  });

  test('migrateExistingWatches with forceDirty resets non-empty image sync flags', () async {
    final box = Hive.box<Watches>('WatchBox');
    final watch = buildBaseWatch(
      id: 'watch-2',
      updatedAt: DateTime.utc(2026, 1, 1),
      isDirty: false,
      isDeleted: false,
      frontImagePath: '/img/f.jpg',
      backImagePath: '',
      lumeImagePath: '/img/l.jpg',
      frontImageSynced: true,
      backImageSynced: true,
      lumeImageSynced: true,
    );
    await box.add(watch);

    CloudMigrationUtil.migrateExistingWatches(forceDirty: true);

    final saved = box.values.first;
    expect(saved.isDirty, isTrue);
    expect(saved.frontImageSynced, isFalse);
    expect(saved.backImageSynced, isTrue);
    expect(saved.lumeImageSynced, isFalse);
  });

  test('markLocalCollectionDirtyForUpload re-dirties clean watches and measurements for empty cloud account', () async {
    final watchBox = Hive.box<Watches>('WatchBox');
    final accuracyBox = Hive.box<Measurement>('AccuracyBox');

    final w1 = buildBaseWatch(
      id: 'w-1',
      updatedAt: DateTime.utc(2026, 1, 1),
      isDirty: false,
      isDeleted: false,
      frontImagePath: '/img/f1.jpg',
      backImagePath: '',
      lumeImagePath: '/img/l1.jpg',
      frontImageSynced: true,
      backImageSynced: true,
      lumeImageSynced: true,
    );
    final w2 = buildBaseWatch(
      id: 'w-2',
      updatedAt: DateTime.utc(2026, 1, 1),
      isDirty: false,
      isDeleted: false,
      frontImagePath: '',
      backImagePath: '',
      lumeImagePath: '',
      frontImageSynced: true,
      backImageSynced: true,
      lumeImageSynced: true,
    );
    final k1 = await watchBox.add(w1);
    final k2 = await watchBox.add(w2);

    final m1 = Measurement()
      ..id = 'm-1'
      ..watchKey = k1
      ..watchId = 'w-1'
      ..baseLine = true
      ..atomicTime = DateTime.utc(2026, 1, 1)
      ..watchTime = DateTime.utc(2026, 1, 1)
      ..rawAccuracy = 1.2
      ..updatedAt = DateTime.utc(2026, 1, 1)
      ..isDeleted = false
      ..isDirty = false;
    final m2 = Measurement()
      ..id = 'm-2'
      ..watchKey = k2
      ..watchId = 'w-2'
      ..baseLine = false
      ..atomicTime = DateTime.utc(2026, 1, 2)
      ..watchTime = DateTime.utc(2026, 1, 2)
      ..rawAccuracy = 2.0
      ..updatedAt = DateTime.utc(2026, 1, 2)
      ..isDeleted = false
      ..isDirty = false;
    await accuracyBox.add(m1);
    await accuracyBox.add(m2);

    // Exclude w-2 first (e.g. merge with remoteIds containing w-2)
    final partialCount = await SyncService.markLocalCollectionDirtyForUpload(
      excludeWatchIds: {'w-2'},
    );
    expect(partialCount, 1);
    expect(watchBox.get(k1)!.isDirty, isTrue);
    expect(watchBox.get(k1)!.frontImageSynced, isFalse);
    expect(watchBox.get(k1)!.backImageSynced, isTrue);
    expect(watchBox.get(k1)!.lumeImageSynced, isFalse);
    expect(watchBox.get(k2)!.isDirty, isFalse);
    expect(accuracyBox.values.firstWhere((m) => m.id == 'm-1').isDirty, isTrue);
    expect(accuracyBox.values.firstWhere((m) => m.id == 'm-2').isDirty, isFalse);

    // Full empty-remote pass marks remaining watch and measurement dirty
    final fullCount = await SyncService.markLocalCollectionDirtyForUpload();
    expect(fullCount, 1);
    expect(watchBox.get(k2)!.isDirty, isTrue);
    expect(accuracyBox.values.firstWhere((m) => m.id == 'm-2').isDirty, isTrue);
  });

  test('regenerateAllCloudUuids mints fresh watch & measurement UUIDs preserving links and marks all dirty', () async {
    final watchBox = Hive.box<Watches>('WatchBox');
    final accuracyBox = Hive.box<Measurement>('AccuracyBox');

    SyncService.lastWatchSyncTime = DateTime.utc(2026, 5, 1);
    SyncService.lastMeasurementSyncTime = DateTime.utc(2026, 5, 1);

    final w1 = buildBaseWatch(
      id: 'prod-watch-1',
      updatedAt: DateTime.utc(2026, 1, 1),
      isDirty: false,
      isDeleted: false,
      frontImagePath: '/img/f1.jpg',
      backImagePath: '',
      lumeImagePath: '/img/l1.jpg',
      frontImageSynced: true,
      backImageSynced: true,
      lumeImageSynced: true,
    );
    final w2 = buildBaseWatch(
      id: 'prod-watch-2',
      updatedAt: DateTime.utc(2026, 1, 1),
      isDirty: false,
      isDeleted: false,
      frontImagePath: '',
      backImagePath: '/img/b2.jpg',
      lumeImagePath: '',
      frontImageSynced: true,
      backImageSynced: true,
      lumeImageSynced: true,
    );
    final k1 = await watchBox.add(w1);
    final k2 = await watchBox.add(w2);

    final m1 = Measurement()
      ..id = 'prod-m-1'
      ..watchKey = k1
      ..watchId = 'prod-watch-1'
      ..baseLine = true
      ..atomicTime = DateTime.utc(2026, 1, 1)
      ..watchTime = DateTime.utc(2026, 1, 1)
      ..rawAccuracy = 0.5
      ..updatedAt = DateTime.utc(2026, 1, 1)
      ..isDeleted = false
      ..isDirty = false;
    final m2 = Measurement()
      ..id = 'prod-m-2'
      ..watchKey = k2
      ..watchId = null // fallback via watchKey
      ..baseLine = false
      ..atomicTime = DateTime.utc(2026, 1, 2)
      ..watchTime = DateTime.utc(2026, 1, 2)
      ..rawAccuracy = 1.5
      ..updatedAt = DateTime.utc(2026, 1, 2)
      ..isDeleted = false
      ..isDirty = false;
    await accuracyBox.add(m1);
    await accuracyBox.add(m2);

    final result = await CloudMigrationUtil.regenerateAllCloudUuids(triggerSync: false);

    expect(result.watchesUpdated, 2);
    expect(result.measurementsUpdated, 2);
    expect(result.orphanedMeasurementsUpdated, 0);

    final newW1 = watchBox.get(k1)!;
    final newW2 = watchBox.get(k2)!;
    expect(newW1.id, isNot('prod-watch-1'));
    expect(newW2.id, isNot('prod-watch-2'));
    expect(newW1.id, isNot(newW2.id));
    expect(newW1.isDirty, isTrue);
    expect(newW1.frontImageSynced, isFalse);
    expect(newW1.backImageSynced, isTrue);
    expect(newW1.lumeImageSynced, isFalse);
    expect(newW2.isDirty, isTrue);
    expect(newW2.backImageSynced, isFalse);

    final savedMeasurements = accuracyBox.values.toList();
    final savedM1 = savedMeasurements.firstWhere((m) => m.watchKey == k1);
    final savedM2 = savedMeasurements.firstWhere((m) => m.watchKey == k2);
    expect(savedM1.id, isNot('prod-m-1'));
    expect(savedM1.watchId, newW1.id);
    expect(savedM1.isDirty, isTrue);
    expect(savedM2.id, isNot('prod-m-2'));
    expect(savedM2.watchId, newW2.id);
    expect(savedM2.isDirty, isTrue);

    expect(SyncService.lastWatchSyncTime, isNull);
    expect(SyncService.lastMeasurementSyncTime, isNull);
  });
}
