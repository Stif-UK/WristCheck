import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:path/path.dart' as p;
import 'package:wristcheck/model/watches.dart';
import 'package:wristcheck/util/images_util.dart';

void main() {
  late Directory tempDir;
  late Directory imgDir;
  late Directory exportTargetDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('wristcheck_img_recovery_test_');
    Hive.init(tempDir.path);
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(WatchesAdapter());
    }
  });

  setUp(() async {
    imgDir = Directory(p.join(tempDir.path, 'img'));
    if (await imgDir.exists()) {
      await imgDir.delete(recursive: true);
    }
    await imgDir.create(recursive: true);

    exportTargetDir = Directory(p.join(tempDir.path, 'export_target'));
    if (await exportTargetDir.exists()) {
      await exportTargetDir.delete(recursive: true);
    }
    await exportTargetDir.create(recursive: true);

    if (Hive.isBoxOpen('WatchBox')) {
      await Hive.box<Watches>('WatchBox').clear();
    } else {
      await Hive.openBox<Watches>('WatchBox');
    }
  });

  tearDownAll(() async {
    if (Hive.isBoxOpen('WatchBox')) {
      await Hive.box<Watches>('WatchBox').close();
    }
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Watches makeWatch({
    required String id,
    required String manufacturer,
    required String model,
    String? frontImagePath = '',
    String? backImagePath = '',
    String? lumeImagePath = '',
  }) {
    return Watches.fromJson({
      'id': id,
      'manufacturer': manufacturer,
      'model': model,
      'favourite': false,
      'service_interval': 5,
      'wear_list': <String>[],
      'front_image_path': frontImagePath,
      'back_image_path': backImagePath,
      'lume_image_path': lumeImagePath,
      'updated_at': DateTime.utc(2026, 1, 1).toIso8601String(),
      'is_deleted': false,
      'front_image_synced': true,
      'back_image_synced': true,
      'lume_image_synced': true,
    })
      ..isDirty = false;
  }

  test('exportAllImgDirectoryFiles exports full images and only orphaned fallback thumbnails', () async {
    await File(p.join(imgDir.path, '1111110OmegaSpeedmaster_front.jpg')).writeAsBytes([1, 2, 3]);
    await File(p.join(imgDir.path, '1111110OmegaSpeedmaster_front_thumb.png')).writeAsBytes([4, 5]);
    await File(p.join(imgDir.path, '2222220OmegaSpeedmaster_lume_thumb.png')).writeAsBytes([6, 7]);

    final result = await ImagesUtil.exportAllImgDirectoryFiles(
      exportTargetDir.path,
      imgDirOverride: imgDir,
    );

    expect(result.totalFilesScanned, 3);
    expect(result.fullImagesExported, 1);
    expect(result.thumbnailFallbacksExported, 1);
    expect(result.failedCount, 0);
    expect(result.exportDirectoryPath, isNotNull);

    final exportedNames = Directory(result.exportDirectoryPath!)
        .listSync()
        .whereType<File>()
        .map((f) => p.basename(f.path))
        .toSet();
    expect(
      exportedNames,
      equals({
        '1111110OmegaSpeedmaster_front.jpg',
        '2222220OmegaSpeedmaster_lume_thumb.png',
      }),
    );
  });

  test('relinkOrphanedImages restores wiped front/back/lume paths and preserves active ones', () async {
    final box = Hive.box<Watches>('WatchBox');

    final watch1 = makeWatch(
      id: 'w-1',
      manufacturer: 'Omega',
      model: 'Speedmaster Pro',
      frontImagePath: '/img/1000010OmegaSpeedmasterPro_front.jpg',
      backImagePath: '',
      lumeImagePath: '',
    );
    final key1 = await box.add(watch1);

    final watch2 = makeWatch(
      id: 'w-2',
      manufacturer: 'Seiko',
      model: 'SKX-007',
      frontImagePath: '',
      backImagePath: '',
      lumeImagePath: '',
    );
    await box.add(watch2);

    // Active file for watch1 front
    await File(p.join(imgDir.path, '1000010OmegaSpeedmasterPro_front.jpg')).writeAsBytes([1]);
    // Orphaned back & lume for watch1 (matching key1)
    await File(p.join(imgDir.path, '100002${key1}OmegaSpeedmasterPro_back.jpg')).writeAsBytes([2]);
    await File(p.join(imgDir.path, '100003${key1}OmegaSpeedmasterPro_lume.jpg')).writeAsBytes([3]);
    // Orphaned lume for watch2 with a shifted/different old key (99)
    await File(p.join(imgDir.path, '10000499SeikoSKX007_lume.jpg')).writeAsBytes([4]);
    // Thumbnail should not be linked directly
    await File(p.join(imgDir.path, '10000499SeikoSKX007_front_thumb.png')).writeAsBytes([5]);

    final result = await ImagesUtil.relinkOrphanedImages(
      imgDirOverride: imgDir,
      triggerSync: false,
    );

    expect(result.orphanedFilesFound, 3);
    expect(result.slotsRestored, 3);
    expect(result.watchesUpdated, 2);

    final updated1 = box.get(key1)!;
    expect(updated1.frontImagePath, '/img/1000010OmegaSpeedmasterPro_front.jpg');
    expect(updated1.backImagePath, '/img/100002${key1}OmegaSpeedmasterPro_back.jpg');
    expect(updated1.lumeImagePath, '/img/100003${key1}OmegaSpeedmasterPro_lume.jpg');
    expect(updated1.backImageSynced, isFalse);
    expect(updated1.lumeImageSynced, isFalse);
    expect(updated1.isDirty, isTrue);

    final updated2 = box.values.firstWhere((w) => w.id == 'w-2');
    expect(updated2.frontImagePath, isEmpty);
    expect(updated2.lumeImagePath, '/img/10000499SeikoSKX007_lume.jpg');
    expect(updated2.lumeImageSynced, isFalse);
    expect(updated2.isDirty, isTrue);
  });

  test('relinkOrphanedImages relinks slots whose path points to a missing file and skips deleted watches', () async {
    final box = Hive.box<Watches>('WatchBox');

    final activeWatch = makeWatch(
      id: 'w-broken-path',
      manufacturer: 'Tudor',
      model: 'Black Bay',
      frontImagePath: '/img/missing_old_front.jpg',
      backImagePath: '/img/existing_back.jpg',
      lumeImagePath: '/img/missing_old_lume.jpg',
    );
    final activeKey = await box.add(activeWatch);

    final deletedWatch = makeWatch(
      id: 'w-deleted',
      manufacturer: 'Casio',
      model: 'F91W',
      frontImagePath: '',
    )..isDeleted = true;
    await box.add(deletedWatch);

    await File(p.join(imgDir.path, 'existing_back.jpg')).writeAsBytes([1]);
    await File(p.join(imgDir.path, '100001${activeKey}TudorBlackBay_front.jpg')).writeAsBytes([2]);
    await File(p.join(imgDir.path, 'TudorBlackBay_lume.jpg')).writeAsBytes([3]);
    await File(p.join(imgDir.path, '1000020CasioF91W_front.jpg')).writeAsBytes([4]);

    final result = await ImagesUtil.relinkOrphanedImages(
      imgDirOverride: imgDir,
      triggerSync: false,
    );

    expect(result.slotsRestored, 2);
    expect(result.watchesUpdated, 1);

    final updated = box.get(activeKey)!;
    expect(updated.frontImagePath, '/img/100001${activeKey}TudorBlackBay_front.jpg');
    expect(updated.backImagePath, '/img/existing_back.jpg');
    expect(updated.lumeImagePath, '/img/TudorBlackBay_lume.jpg');
    expect(updated.frontImageSynced, isFalse);
    expect(updated.lumeImageSynced, isFalse);

    final stillDeleted = box.values.firstWhere((w) => w.id == 'w-deleted');
    expect(stillDeleted.frontImagePath, isEmpty);
  });

  test('saveImage preserves previous image if copy fails and cleans up old file only after replacement succeeds', () async {
    final box = Hive.box<Watches>('WatchBox');
    final watch = makeWatch(
      id: 'w-save',
      manufacturer: 'Rolex',
      model: 'Explorer',
      frontImagePath: '/img/original_front.jpg',
    );
    final key = await box.add(watch);

    final oldFile = File(p.join(imgDir.path, 'original_front.jpg'));
    await oldFile.writeAsBytes([10, 20, 30]);
    final oldThumb = File(p.join(imgDir.path, 'original_front_thumb.png'));
    await oldThumb.writeAsBytes([40, 50]);

    // 1. Attempt to save from a missing source file -> must throw and keep original intact
    await expectLater(
      ImagesUtil.saveImage(
        p.join(tempDir.path, 'does_not_exist.jpg'),
        watch,
        0,
        triggerSync: false,
        appDocsDirOverride: tempDir,
      ),
      throwsA(isA<FileSystemException>()),
    );
    expect(oldFile.existsSync(), isTrue);
    expect(oldThumb.existsSync(), isTrue);
    expect(box.get(key)!.frontImagePath, '/img/original_front.jpg');

    // 2. Save from a valid source file -> replaces path and deletes old file & thumbnail afterward
    final sourceFile = File(p.join(tempDir.path, 'new_source.jpg'));
    await sourceFile.writeAsBytes([1, 2, 3, 4]);

    final saved = await ImagesUtil.saveImage(
      sourceFile.path,
      watch,
      0,
      triggerSync: false,
      appDocsDirOverride: tempDir,
    );

    expect(saved.existsSync(), isTrue);
    expect(saved.readAsBytesSync(), [1, 2, 3, 4]);
    expect(oldFile.existsSync(), isFalse);
    expect(oldThumb.existsSync(), isFalse);
    expect(box.get(key)!.frontImagePath, '/img/${p.basename(saved.path)}');
    expect(box.get(key)!.frontImageSynced, isFalse);
    expect(box.get(key)!.isDirty, isTrue);
  });

  test('deleteAllImages deletes local files and thumbnails without marking Hive records dirty', () async {
    final box = Hive.box<Watches>('WatchBox');
    final originalUpdatedAt = DateTime.utc(2026, 1, 1);
    final watch = makeWatch(
      id: 'w-delete-all',
      manufacturer: 'Omega',
      model: 'Seamaster',
      frontImagePath: '/img/seamaster_front.jpg',
      backImagePath: '/img/seamaster_back.jpg',
      lumeImagePath: '/img/seamaster_lume.jpg',
    );
    final key = await box.add(watch);

    final frontFile = File(p.join(imgDir.path, 'seamaster_front.jpg'))..writeAsBytesSync([1]);
    final frontThumb = File(p.join(imgDir.path, 'seamaster_front_thumb.png'))..writeAsBytesSync([2]);
    final backFile = File(p.join(imgDir.path, 'seamaster_back.jpg'))..writeAsBytesSync([3]);
    final lumeFile = File(p.join(imgDir.path, 'seamaster_lume.jpg'))..writeAsBytesSync([4]);

    await ImagesUtil.deleteAllImages(appDocsDirOverride: tempDir);

    expect(frontFile.existsSync(), isFalse);
    expect(frontThumb.existsSync(), isFalse);
    expect(backFile.existsSync(), isFalse);
    expect(lumeFile.existsSync(), isFalse);

    // Persisted watch in Hive must not be marked dirty or have its updatedAt bumped
    final stored = box.get(key)!;
    expect(stored.isDirty, isFalse);
    expect(stored.updatedAt, originalUpdatedAt);
  });
}
