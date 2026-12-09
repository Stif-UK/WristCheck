import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wristcheck/controllers/sync_controller.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';
import 'package:wristcheck/util/images_util.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    Get.reset();
    Get.testMode = true;
    SharedPreferences.setMockInitialValues({});
    await WristCheckPreferences.init();
    tempDir = await Directory.systemTemp.createTemp('wristcheck_avatar_test_');
    ImagesUtil.appDocsPath = tempDir.path;
  });

  tearDown(() async {
    ImagesUtil.appDocsPath = null;
    Get.reset();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('Avatar state and cache key management', () {
    test('saveLocalAvatar updates SyncController immediately and increments avatarRevision', () async {
      final controller = Get.put(SyncController());
      expect(controller.userAvatarFile.value, isNull);
      final initialRevision = controller.avatarRevision.value;

      final sourceFile = File('${tempDir.path}/picked.jpg');
      await sourceFile.writeAsBytes([0xFF, 0xD8, 0xFF, 0xD9]);

      final savedFile = await ImagesUtil.saveLocalAvatar(sourceFile);

      expect(savedFile.path, '${tempDir.path}/avatar/avatar.jpg');
      expect(savedFile.existsSync(), isTrue);
      expect(controller.userAvatarFile.value?.path, savedFile.path);
      expect(controller.avatarRevision.value, greaterThan(initialRevision));

      // Saving a second time to the same path still bumps revision for cache busting
      final secondRevision = controller.avatarRevision.value;
      final secondSource = File('${tempDir.path}/picked2.jpg');
      await secondSource.writeAsBytes([0xFF, 0xD8, 0xFF, 0xE0, 0xFF, 0xD9]);

      await ImagesUtil.saveLocalAvatar(secondSource);
      expect(controller.avatarRevision.value, greaterThan(secondRevision));
    });

    test('deleteLocalAvatar removes disk file, clears prefs, and clears SyncController', () async {
      final controller = Get.put(SyncController());
      final sourceFile = File('${tempDir.path}/picked.jpg');
      await sourceFile.writeAsBytes([0xFF, 0xD8, 0xFF, 0xD9]);
      await ImagesUtil.saveLocalAvatar(sourceFile);
      await WristCheckPreferences.setLastAvatarUrl('supabase:u1:123');
      await WristCheckPreferences.setPendingAvatarUpload(true);

      final revBeforeDelete = controller.avatarRevision.value;
      await ImagesUtil.deleteLocalAvatar();

      expect(await ImagesUtil.getLocalAvatar(), isNull);
      expect(controller.userAvatarFile.value, isNull);
      expect(controller.avatarRevision.value, greaterThan(revBeforeDelete));
      expect(WristCheckPreferences.getLastAvatarUrl(), isNull);
      expect(WristCheckPreferences.isPendingAvatarUpload(), isFalse);
    });

    test('resetForSignOut clears userAvatarFile and increments avatarRevision', () async {
      final controller = Get.put(SyncController());
      final sourceFile = File('${tempDir.path}/picked.jpg');
      await sourceFile.writeAsBytes([0xFF, 0xD8, 0xFF, 0xD9]);
      await ImagesUtil.saveLocalAvatar(sourceFile);

      final revBeforeSignOut = controller.avatarRevision.value;
      controller.resetForSignOut();

      expect(controller.userAvatarFile.value, isNull);
      expect(controller.avatarRevision.value, greaterThan(revBeforeSignOut));
    });

    test('buildAvatarCacheKey ignores ephemeral signed-URL tokens and keys off version', () {
      const userId = 'user-123';
      const signedA =
          'https://proj.supabase.co/storage/v1/object/sign/avatars/user-123/avatar.jpg?token=abc&t=1700000000';
      const signedB =
          'https://proj.supabase.co/storage/v1/object/sign/avatars/user-123/avatar.jpg?token=xyz&t=1700000000';
      const signedNewer =
          'https://proj.supabase.co/storage/v1/object/sign/avatars/user-123/avatar.jpg?token=xyz&t=1700009999';

      expect(
        ImagesUtil.buildAvatarCacheKey(userId: userId, avatarUrl: signedA),
        ImagesUtil.buildAvatarCacheKey(userId: userId, avatarUrl: signedB),
      );
      expect(
        ImagesUtil.buildAvatarCacheKey(userId: userId, avatarUrl: signedA),
        isNot(ImagesUtil.buildAvatarCacheKey(userId: userId, avatarUrl: signedNewer)),
      );
      expect(
        ImagesUtil.buildAvatarCacheKey(
          userId: userId,
          avatarUrl: 'https://proj.supabase.co/storage/v1/object/sign/avatars/user-123/avatar.jpg?token=abc',
          avatarUpdatedAt: '1700005555',
        ),
        'supabase:user-123:1700005555',
      );
      expect(
        ImagesUtil.buildAvatarCacheKey(
          userId: userId,
          avatarUrl: 'https://lh3.googleusercontent.com/a/photo123',
        ),
        'https://lh3.googleusercontent.com/a/photo123',
      );
    });
  });
}
