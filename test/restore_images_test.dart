import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/backup_restore_methods.dart';
import 'package:wristcheck/model/watches.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';
import 'package:wristcheck/ui/backup/restore.dart';

void main() {
  late Directory tempDir;
  late Directory appDocsDir;
  late Directory backupDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('wristcheck_restore_images_test_');
    Hive.init(tempDir.path);
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(WatchesAdapter());
    }
  });

  setUp(() async {
    appDocsDir = Directory(p.join(tempDir.path, 'app_docs'));
    if (await appDocsDir.exists()) {
      await appDocsDir.delete(recursive: true);
    }
    await appDocsDir.create(recursive: true);

    backupDir = Directory(p.join(tempDir.path, 'backup_images'));
    if (await backupDir.exists()) {
      await backupDir.delete(recursive: true);
    }
    await backupDir.create(recursive: true);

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

  test('restoreWatchImagesFromDirectory matches saved paths first, then falls back to filename, and reports rejected files', () async {
    final box = Hive.box<Watches>('WatchBox');

    final omega = makeWatch(
      id: 'w-omega',
      manufacturer: 'Omega',
      model: 'Speedmaster',
      // Custom path in DB (tests Pass 1 path-first matching)
      frontImagePath: '/img/legacy_custom_omega.jpg',
      // Empty path in DB (tests Pass 2 filename matching with exact key)
      backImagePath: '',
      // Missing path in DB (not present in backup dir, tests Pass 2 filename matching with shifted key)
      lumeImagePath: '/img/missing_old_lume.jpg',
    );
    final omegaKey = await box.add(omega);

    final seiko = makeWatch(
      id: 'w-seiko',
      manufacturer: 'Seiko',
      model: 'SKX007',
      frontImagePath: '',
      backImagePath: '',
      lumeImagePath: '',
    );
    final seikoKey = await box.add(seiko);

    // Pass 1 file (matches omega.frontImagePath basename)
    await File(p.join(backupDir.path, 'legacy_custom_omega.jpg')).writeAsBytes([1, 2, 3]);

    // Pass 2 files
    await File(p.join(backupDir.path, '123456${omegaKey}OmegaSpeedmaster_back.jpg')).writeAsBytes([4, 5, 6]);
    await File(p.join(backupDir.path, '65432199OmegaSpeedmaster_lume.jpg')).writeAsBytes([7, 8, 9]);
    await File(p.join(backupDir.path, 'SeikoSKX007_front.jpg')).writeAsBytes([10, 11, 12]);

    // Duplicate for already-restored omega front slot -> should be rejected
    await File(p.join(backupDir.path, '111111${omegaKey}OmegaSpeedmaster_front.jpg')).writeAsBytes([13]);

    // Unmatched / invalid files -> should be rejected with reasons
    await File(p.join(backupDir.path, '9999990PatekNautilus_front.jpg')).writeAsBytes([14]);
    await File(p.join(backupDir.path, 'random_photo.jpg')).writeAsBytes([15]);
    await File(p.join(backupDir.path, '1234560OmegaSpeedmaster_back_thumb.png')).writeAsBytes([16]);
    await File(p.join(backupDir.path, 'notes.txt')).writeAsBytes([17]);
    // Hidden OS dotfile -> should be ignored cleanly
    await File(p.join(backupDir.path, '.DS_Store')).writeAsBytes([18]);

    final result = await BackupRestoreMethods.restoreWatchImagesFromDirectory(
      backupDir.path,
      appDocsDirOverride: appDocsDir,
      triggerSync: false,
    );

    expect(result.databaseWasEmpty, isFalse);
    expect(result.totalFilesScanned, 9);
    expect(result.matchedByPathCount, 1);
    expect(result.matchedByFilenameCount, 3);
    expect(result.restoredCount, 4);
    expect(result.watchesUpdatedCount, 2);
    expect(result.rejectedCount, 5);

    final updatedOmega = box.get(omegaKey)!;
    expect(updatedOmega.frontImagePath, '/img/legacy_custom_omega.jpg');
    expect(updatedOmega.backImagePath, '/img/123456${omegaKey}OmegaSpeedmaster_back.jpg');
    expect(updatedOmega.lumeImagePath, '/img/65432199OmegaSpeedmaster_lume.jpg');
    expect(updatedOmega.frontImageSynced, isFalse);
    expect(updatedOmega.backImageSynced, isFalse);
    expect(updatedOmega.lumeImageSynced, isFalse);
    expect(updatedOmega.isDirty, isTrue);

    expect(File('${appDocsDir.path}${updatedOmega.frontImagePath}').existsSync(), isTrue);
    expect(File('${appDocsDir.path}${updatedOmega.backImagePath}').existsSync(), isTrue);
    expect(File('${appDocsDir.path}${updatedOmega.lumeImagePath}').existsSync(), isTrue);

    final updatedSeiko = box.get(seikoKey)!;
    expect(updatedSeiko.frontImagePath, '/img/SeikoSKX007_front.jpg');
    expect(updatedSeiko.frontImageSynced, isFalse);
    expect(updatedSeiko.isDirty, isTrue);
    expect(File('${appDocsDir.path}${updatedSeiko.frontImagePath}').existsSync(), isTrue);

    final rejectedMap = {
      for (final item in result.rejectedFiles) item.fileName: item.reason,
    };
    expect(
      rejectedMap['111111${omegaKey}OmegaSpeedmaster_front.jpg'],
      contains('already has a front image'),
    );
    expect(
      rejectedMap['9999990PatekNautilus_front.jpg'],
      'No matching watch found in database',
    );
    expect(
      rejectedMap['random_photo.jpg'],
      'Filename does not specify slot (_front, _back, or _lume)',
    );
    expect(
      rejectedMap['1234560OmegaSpeedmaster_back_thumb.png'],
      'Thumbnail file skipped',
    );
    expect(
      rejectedMap['notes.txt'],
      'Unsupported file type',
    );
  });

  test('restoreWatchImagesFromDirectory reports databaseWasEmpty when no watches exist', () async {
    await File(p.join(backupDir.path, '1234560OmegaSpeedmaster_front.jpg')).writeAsBytes([1, 2]);
    await File(p.join(backupDir.path, '1234570OmegaSpeedmaster_back.jpg')).writeAsBytes([3, 4]);

    final result = await BackupRestoreMethods.restoreWatchImagesFromDirectory(
      backupDir.path,
      appDocsDirOverride: appDocsDir,
      triggerSync: false,
    );

    expect(result.databaseWasEmpty, isTrue);
    expect(result.totalFilesScanned, 2);
    expect(result.restoredCount, 0);
    expect(result.rejectedCount, 2);
    expect(
      result.rejectedFiles.every((r) => r.reason == 'No watches found in database'),
      isTrue,
    );
  });

  testWidgets('Restore screen guides DB restore first, keeps Restore Watch Images enabled, and displays counts & rejected details', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'appPurchased': true});
    await WristCheckPreferences.init();

    const mockResult = ImageRestoreResult(
      sourceDirectoryPath: '/tmp/backup_images',
      totalFilesScanned: 5,
      matchedByPathCount: 2,
      matchedByFilenameCount: 1,
      watchesUpdatedCount: 2,
      rejectedFiles: [
        RejectedImageRestoreItem(
          fileName: 'unknown_watch_front.jpg',
          reason: 'No matching watch found in database',
        ),
        RejectedImageRestoreItem(
          fileName: 'readme.txt',
          reason: 'Unsupported file type',
        ),
      ],
      databaseWasEmpty: false,
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Restore(
          pickDirectoryOverride: () async => '/tmp/backup_images',
          restoreImagesOverride: (dir) async => mockResult,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Guidance text directing user to restore DB first
    expect(
      find.textContaining('Restore your database first'),
      findsWidgets,
    );

    // Restore Watch Images button is present and enabled even though no DB file was picked
    final restoreImagesButton = find.widgetWithText(ElevatedButton, 'Restore Watch Images');
    expect(restoreImagesButton, findsOneWidget);
    final ElevatedButton buttonWidget = tester.widget(restoreImagesButton);
    expect(buttonWidget.onPressed, isNotNull);

    // Tap Restore Watch Images
    await tester.ensureVisible(restoreImagesButton);
    await tester.tap(restoreImagesButton);
    await tester.pumpAndSettle();

    // Verify result dialog shows counts and rejected file details
    final dialogFinder = find.byType(AlertDialog);
    expect(dialogFinder, findsOneWidget);
    expect(find.descendant(of: dialogFinder, matching: find.text('Image Restore Complete')), findsOneWidget);
    expect(find.descendant(of: dialogFinder, matching: find.text('5')), findsOneWidget); // Total files scanned
    expect(find.descendant(of: dialogFinder, matching: find.text('3')), findsOneWidget); // Images restored
    expect(find.descendant(of: dialogFinder, matching: find.text('unknown_watch_front.jpg')), findsOneWidget);
    expect(find.descendant(of: dialogFinder, matching: find.text('No matching watch found in database')), findsOneWidget);
    expect(find.descendant(of: dialogFinder, matching: find.text('readme.txt')), findsOneWidget);
    expect(find.descendant(of: dialogFinder, matching: find.text('Unsupported file type')), findsOneWidget);

    // Dismiss dialog and verify inline summary card remains visible
    await tester.tap(find.descendant(of: dialogFinder, matching: find.text('OK')));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Image Restore Complete'), findsOneWidget);
    expect(find.text('View rejected files'), findsOneWidget);
  });

  test('restoreWatchImagesFromDirectory stages content:// SAF URIs, records SAF download errors, and cleans up staging dir', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('com.stifdev.wristcheck/saf');

    final box = Hive.box<Watches>('WatchBox');
    final omega = makeWatch(
      id: 'w-omega-saf',
      manufacturer: 'Omega',
      model: 'Seamaster',
      frontImagePath: '',
      backImagePath: '',
      lumeImagePath: '',
    );
    final omegaKey = await box.add(omega);

    final stagingDir = Directory(p.join(tempDir.path, 'saf_staging_mock'));
    await stagingDir.create(recursive: true);
    await File(p.join(stagingDir.path, 'OmegaSeamaster_front.jpg'))
        .writeAsBytes([10, 20, 30]);
    await File(p.join(stagingDir.path, 'OmegaSeamaster_front_thumb.png'))
        .writeAsBytes([]);

    const safUri =
        'content://com.google.android.apps.docs.storage/tree/acc%3D3%3Bdoc%3Dencoded%3Dabc';

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      if (call.method == 'stageSafDirectory') {
        expect(call.arguments, {'uri': safUri});
        return {
          'stagingDir': stagingDir.path,
          'downloadErrors': [
            {
              'fileName': 'OmegaSeamaster_back.jpg',
              'reason': 'Failed to read file from selected folder: network offline',
            },
          ],
        };
      }
      return null;
    });

    try {
      final result = await BackupRestoreMethods.restoreWatchImagesFromDirectory(
        safUri,
        appDocsDirOverride: appDocsDir,
        triggerSync: false,
      );

      expect(result.sourceDirectoryPath, safUri);
      expect(result.totalFilesScanned, 3);
      expect(result.restoredCount, 1);
      expect(result.rejectedCount, 2);
      expect(stagingDir.existsSync(), isFalse);

      final updatedOmega = box.get(omegaKey)!;
      expect(updatedOmega.frontImagePath, '/img/OmegaSeamaster_front.jpg');
      expect(
        File('${appDocsDir.path}${updatedOmega.frontImagePath}').existsSync(),
        isTrue,
      );

      final rejectedMap = {
        for (final item in result.rejectedFiles) item.fileName: item.reason,
      };
      expect(
        rejectedMap['OmegaSeamaster_front_thumb.png'],
        'Thumbnail file skipped',
      );
      expect(
        rejectedMap['OmegaSeamaster_back.jpg'],
        'Failed to read file from selected folder: network offline',
      );
    } finally {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    }
  });

  test('restoreWatchImagesFromDirectory stages iOS file:// security-scoped URIs and cleans up staging dir', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('com.stifdev.wristcheck/saf');

    final box = Hive.box<Watches>('WatchBox');
    final rolex = makeWatch(
      id: 'w-rolex-ios',
      manufacturer: 'Rolex',
      model: 'Submariner',
      frontImagePath: '',
      backImagePath: '',
      lumeImagePath: '',
    );
    final rolexKey = await box.add(rolex);

    final stagingDir = Directory(p.join(tempDir.path, 'ios_staging_mock'));
    await stagingDir.create(recursive: true);
    await File(p.join(stagingDir.path, 'RolexSubmariner_front.jpg'))
        .writeAsBytes([1, 2, 3]);

    const iosFileUri = 'file:///private/var/mobile/Library/Mobile%20Documents/com~apple~CloudDocs/WatchBackup/';

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      if (call.method == 'stageSafDirectory') {
        expect(call.arguments, {'uri': iosFileUri});
        return {
          'stagingDir': stagingDir.path,
          'downloadErrors': <Map<String, String>>[],
        };
      }
      return null;
    });

    try {
      final result = await BackupRestoreMethods.restoreWatchImagesFromDirectory(
        iosFileUri,
        appDocsDirOverride: appDocsDir,
        triggerSync: false,
      );

      expect(result.sourceDirectoryPath, iosFileUri);
      expect(result.totalFilesScanned, 1);
      expect(result.restoredCount, 1);
      expect(result.rejectedCount, 0);
      expect(stagingDir.existsSync(), isFalse);

      final updatedRolex = box.get(rolexKey)!;
      expect(updatedRolex.frontImagePath, '/img/RolexSubmariner_front.jpg');
      expect(
        File('${appDocsDir.path}${updatedRolex.frontImagePath}').existsSync(),
        isTrue,
      );
    } finally {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    }
  });
}
