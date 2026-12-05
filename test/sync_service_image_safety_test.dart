import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:path/path.dart' as p;
import 'package:wristcheck/model/watches.dart';
import 'package:wristcheck/sync/sync_service.dart';
import 'package:wristcheck/util/images_util.dart';

void main() {
  late Directory tempDir;
  late Directory appDocsDir;
  late Directory imgDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('wristcheck_sync_img_safety_test_');
    Hive.init(tempDir.path);
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(WatchesAdapter());
    }
  });

  setUp(() async {
    SyncService.supersededPathsForTest.clear();
    appDocsDir = Directory(p.join(tempDir.path, 'app_docs'));
    if (await appDocsDir.exists()) {
      await appDocsDir.delete(recursive: true);
    }
    imgDir = Directory(p.join(appDocsDir.path, 'img'));
    await imgDir.create(recursive: true);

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
    String manufacturer = 'Omega',
    String model = 'Speedmaster',
    String? frontImagePath = '',
    String? backImagePath = '',
    String? lumeImagePath = '',
    bool frontImageSynced = true,
    bool backImageSynced = true,
    bool lumeImageSynced = true,
    int primaryImageIndex = 0,
    DateTime? updatedAt,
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
      'primary_image_index': primaryImageIndex,
      'updated_at': (updatedAt ?? DateTime.utc(2026, 1, 1)).toIso8601String(),
      'is_deleted': false,
      'front_image_synced': frontImageSynced,
      'back_image_synced': backImageSynced,
      'lume_image_synced': lumeImageSynced,
    })
      ..isDirty = false;
  }

  test('changing primaryImageIndex remotely keeps all 3 local image files intact', () async {
    final frontFile = File(p.join(imgDir.path, 'f.jpg'))..writeAsBytesSync([1]);
    final backFile = File(p.join(imgDir.path, 'b.jpg'))..writeAsBytesSync([2]);
    final lumeFile = File(p.join(imgDir.path, 'l.jpg'))..writeAsBytesSync([3]);

    final local = makeWatch(
      id: 'watch-1',
      frontImagePath: '/img/f.jpg',
      backImagePath: '/img/b.jpg',
      lumeImagePath: '/img/l.jpg',
      primaryImageIndex: 0,
      updatedAt: DateTime.utc(2026, 1, 1),
    );
    final remote = makeWatch(
      id: 'watch-1',
      frontImagePath: '/img/f.jpg',
      backImagePath: '/img/b.jpg',
      lumeImagePath: '/img/l.jpg',
      primaryImageIndex: 2,
      updatedAt: DateTime.utc(2026, 1, 2),
    );

    await SyncService.applyRemoteWatchUpdate(
      local,
      remote,
      appDocsDirOverride: appDocsDir,
    );

    expect(frontFile.existsSync(), isTrue);
    expect(backFile.existsSync(), isTrue);
    expect(lumeFile.existsSync(), isTrue);
    expect(SyncService.supersededPathsForTest, isEmpty);
    expect(local.primaryImageIndex, 2);
    expect(local.isDirty, isFalse);
  });

  test('updating a single slot remotely defers deleting old file until download finalizes and leaves other slots untouched', () async {
    final frontFile = File(p.join(imgDir.path, 'f.jpg'))..writeAsBytesSync([1]);
    final backFile = File(p.join(imgDir.path, 'b.jpg'))..writeAsBytesSync([2]);
    final oldLumeFile = File(p.join(imgDir.path, 'old_lume.jpg'))..writeAsBytesSync([3]);
    final oldLumeThumb = File(p.join(imgDir.path, 'old_lume_thumb.png'))..writeAsBytesSync([4]);

    final local = makeWatch(
      id: 'watch-2',
      frontImagePath: '/img/f.jpg',
      backImagePath: '/img/b.jpg',
      lumeImagePath: '/img/old_lume.jpg',
      updatedAt: DateTime.utc(2026, 1, 1),
    );
    final remote = makeWatch(
      id: 'watch-2',
      frontImagePath: '/img/f.jpg',
      backImagePath: '/img/b.jpg',
      lumeImagePath: '/img/new_lume.jpg',
      updatedAt: DateTime.utc(2026, 1, 2),
    );

    await SyncService.applyRemoteWatchUpdate(
      local,
      remote,
      appDocsDirOverride: appDocsDir,
    );

    // Before download finishes, old lume file must still exist on disk
    expect(frontFile.existsSync(), isTrue);
    expect(backFile.existsSync(), isTrue);
    expect(oldLumeFile.existsSync(), isTrue);
    expect(oldLumeThumb.existsSync(), isTrue);
    expect(local.lumeImagePath, '/img/new_lume.jpg');
    expect(SyncService.supersededPathsForTest['watch-2/lume.jpg'], '/img/old_lume.jpg');

    // Simulate new lume download completing
    final newLumeFile = File(p.join(imgDir.path, 'new_lume.jpg'))..writeAsBytesSync([9, 9]);
    await SyncService.finalizeSupersededSlotCleanup(
      appDocsDir,
      'watch-2/lume.jpg',
      activeRelativePath: '/img/new_lume.jpg',
    );

    expect(newLumeFile.existsSync(), isTrue);
    expect(oldLumeFile.existsSync(), isFalse);
    expect(oldLumeThumb.existsSync(), isFalse);
    expect(frontFile.existsSync(), isTrue);
    expect(backFile.existsSync(), isTrue);
  });

  test('clearing a slot remotely removes only that slot file and thumbnail', () async {
    final frontFile = File(p.join(imgDir.path, 'f.jpg'))..writeAsBytesSync([1]);
    final backFile = File(p.join(imgDir.path, 'b.jpg'))..writeAsBytesSync([2]);
    final backThumb = File(p.join(imgDir.path, 'b_thumb.png'))..writeAsBytesSync([3]);
    final lumeFile = File(p.join(imgDir.path, 'l.jpg'))..writeAsBytesSync([4]);

    final local = makeWatch(
      id: 'watch-3',
      frontImagePath: '/img/f.jpg',
      backImagePath: '/img/b.jpg',
      lumeImagePath: '/img/l.jpg',
      updatedAt: DateTime.utc(2026, 1, 1),
    );
    final remote = makeWatch(
      id: 'watch-3',
      frontImagePath: '/img/f.jpg',
      backImagePath: '',
      lumeImagePath: '/img/l.jpg',
      updatedAt: DateTime.utc(2026, 1, 2),
    );

    await SyncService.applyRemoteWatchUpdate(
      local,
      remote,
      appDocsDirOverride: appDocsDir,
    );

    expect(frontFile.existsSync(), isTrue);
    expect(backFile.existsSync(), isFalse);
    expect(backThumb.existsSync(), isFalse);
    expect(lumeFile.existsSync(), isTrue);
    expect(local.backImagePath, '');
  });

  test('unsynced local image file on disk is preserved when remote update has newer timestamp', () async {
    final unsyncedFront = File(p.join(imgDir.path, 'local_unsynced_front.jpg'))
      ..writeAsBytesSync([7, 8, 9]);

    final remoteTime = DateTime.utc(2026, 2, 1);
    final local = makeWatch(
      id: 'watch-4',
      frontImagePath: '/img/local_unsynced_front.jpg',
      frontImageSynced: false,
      updatedAt: DateTime.utc(2026, 1, 1),
    )..isDirty = true;

    final remote = makeWatch(
      id: 'watch-4',
      frontImagePath: '',
      frontImageSynced: true,
      updatedAt: remoteTime,
    )..notes = 'Updated remotely';

    await SyncService.applyRemoteWatchUpdate(
      local,
      remote,
      appDocsDirOverride: appDocsDir,
    );

    expect(unsyncedFront.existsSync(), isTrue);
    expect(local.frontImagePath, '/img/local_unsynced_front.jpg');
    expect(local.frontImageSynced, isFalse);
    expect(local.notes, 'Updated remotely');
    expect(local.isDirty, isTrue);
    expect(local.updatedAt!.isAfter(remoteTime), isTrue);
  });

  test('deleteImageByIndex queues remote Storage removal only when a non-empty slot is deleted', () async {
    final box = Hive.box<Watches>('WatchBox');
    final watch = makeWatch(
      id: 'watch-5',
      frontImagePath: '/img/f.jpg',
      backImagePath: '',
      frontImageSynced: true,
      backImageSynced: true,
    );
    await box.add(watch);

    final frontFile = File(p.join(imgDir.path, 'f.jpg'))..writeAsBytesSync([1]);

    // Deleting populated front slot marks it unsynced for Storage removal
    await ImagesUtil.deleteImageByIndex(
      watch,
      0,
      syncToCloud: true,
      triggerSync: false,
      appDocsDirOverride: appDocsDir,
    );
    expect(frontFile.existsSync(), isFalse);
    expect(watch.frontImagePath, '');
    expect(watch.frontImageSynced, isFalse);
    expect(
      SyncService.classifySlotPushAction(watch.frontImagePath, watch.frontImageSynced),
      SlotPushAction.removeRemote,
    );

    // Deleting an already-empty slot leaves it synced (no spurious Storage remove)
    await ImagesUtil.deleteImageByIndex(
      watch,
      1,
      syncToCloud: true,
      triggerSync: false,
      appDocsDirOverride: appDocsDir,
    );
    expect(
      SyncService.classifySlotPushAction(watch.backImagePath, watch.backImageSynced),
      SlotPushAction.noop,
    );

    // Non-empty unsynced slot is upload; non-empty synced slot is noop
    expect(
      SyncService.classifySlotPushAction('/img/new.jpg', false),
      SlotPushAction.upload,
    );
    expect(
      SyncService.classifySlotPushAction('/img/new.jpg', true),
      SlotPushAction.noop,
    );
  });
}
