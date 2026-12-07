import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wristcheck/controllers/sync_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';
import 'package:wristcheck/sync/sync_eta_estimator.dart';
import 'package:wristcheck/ui/widgets/first_sync_dialog.dart';
import 'package:wristcheck/ui/widgets/sync_status_banner.dart';

void main() {
  setUp(() async {
    Get.reset();
    Get.testMode = true;
    FirstSyncDialogHelper.isDialogOpen = false;
    SharedPreferences.setMockInitialValues({});
    await WristCheckPreferences.init();
  });

  tearDown(() {
    FirstSyncDialogHelper.isDialogOpen = false;
    Get.reset();
  });

  Widget buildTestApp(Widget home) {
    return GetMaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    );
  }

  group('SyncEtaEstimator', () {
    test('returns null while images remain and no batch has been sampled', () {
      final estimator = SyncEtaEstimator();
      expect(
        estimator.estimateRemaining(remainingImages: 10, remainingRecords: 5),
        isNull,
      );
    });

    test('computes wall-clock effective rate across parallel batches with EMA', () {
      final estimator = SyncEtaEstimator();
      // 3 images in parallel finished in 1.5s wall time -> 0.5s per image
      estimator.recordBatch(
        itemCount: 3,
        elapsed: const Duration(milliseconds: 1500),
      );
      expect(estimator.smoothedSecondsPerImage, closeTo(0.5, 0.001));

      final firstEst = estimator.estimateRemaining(
        remainingImages: 10,
        remainingRecords: 0,
      );
      expect(firstEst, const Duration(seconds: 5));

      // Next batch of 2 images takes 3.0s -> 1.5s/image
      // EMA: 0.35 * 1.5 + 0.65 * 0.5 = 0.85s/image
      estimator.recordBatch(
        itemCount: 2,
        elapsed: const Duration(milliseconds: 3000),
      );
      expect(estimator.smoothedSecondsPerImage, closeTo(0.85, 0.001));

      final secondEst = estimator.estimateRemaining(
        remainingImages: 10,
        remainingRecords: 0,
      );
      expect(secondEst, const Duration(seconds: 9));
    });

    test('returns Duration.zero when no images or records remain', () {
      final estimator = SyncEtaEstimator();
      expect(
        estimator.estimateRemaining(remainingImages: 0, remainingRecords: 0),
        Duration.zero,
      );
    });

    test('quantizeRemaining formats clean buckets', () {
      expect(
        SyncEtaEstimator.quantizeRemaining(Duration.zero),
        (value: 0, unit: 'almost_done'),
      );
      expect(
        SyncEtaEstimator.quantizeRemaining(const Duration(seconds: 10)),
        (value: 15, unit: 'less_than_15s'),
      );
      expect(
        SyncEtaEstimator.quantizeRemaining(const Duration(seconds: 22)),
        (value: 25, unit: 'seconds'),
      );
      expect(
        SyncEtaEstimator.quantizeRemaining(const Duration(seconds: 58)),
        (value: 1, unit: 'minutes'),
      );
      expect(
        SyncEtaEstimator.quantizeRemaining(const Duration(seconds: 125)),
        (value: 3, unit: 'minutes'),
      );
      expect(
        SyncEtaEstimator.quantizeRemaining(const Duration(minutes: 75)),
        (value: 75, unit: 'hours_minutes'),
      );
    });
  });

  group('WristCheckPreferences first sync tracking', () {
    test('tracks completed and notice-shown flags per userId on device', () async {
      expect(WristCheckPreferences.hasCompletedFirstSync('user-1'), isFalse);
      expect(WristCheckPreferences.hasShownFirstSyncNotice('user-1'), isFalse);

      await WristCheckPreferences.markFirstSyncNoticeShown('user-1');
      expect(WristCheckPreferences.hasShownFirstSyncNotice('user-1'), isTrue);
      expect(WristCheckPreferences.hasCompletedFirstSync('user-1'), isFalse);
      expect(WristCheckPreferences.hasShownFirstSyncNotice('user-2'), isFalse);

      await WristCheckPreferences.markFirstSyncCompleted('user-1');
      expect(WristCheckPreferences.hasCompletedFirstSync('user-1'), isTrue);
      expect(WristCheckPreferences.hasCompletedFirstSync('user-2'), isFalse);

      await WristCheckPreferences.clearFirstSyncState();
      expect(WristCheckPreferences.hasCompletedFirstSync('user-1'), isFalse);
      expect(WristCheckPreferences.hasShownFirstSyncNotice('user-1'), isFalse);
    });
  });

  group('SyncController progress and ETA', () {
    test('beginSyncSession initializes progress, banner visibility, and ETA state', () {
      final controller = Get.put(SyncController());
      controller.beginSyncSession(
        isFirstSync: true,
        isManualSync: false,
        direction: FirstSyncDirection.download,
      );

      expect(controller.status.value, SyncStatusState.inProgress);
      expect(controller.isFirstSync.value, isTrue);
      expect(controller.showHomeSyncBanner, isTrue);
      expect(controller.overallProgress, 0.0);
      expect(controller.estimatedSecondsRemaining.value, -1);

      controller.watchTotal.value = 10;
      controller.watchSynced.value = 10;
      controller.accuracyTotal.value = 10;
      controller.accuracySynced.value = 10;
      controller.imageTotal.value = 20;
      controller.imageSynced.value = 10;

      controller.recordImageBatch(
        count: 3,
        elapsed: const Duration(seconds: 3),
      );

      // 0.15 * 1.0 + 0.15 * 1.0 + 0.70 * 0.5 = 0.65
      expect(controller.overallProgress, closeTo(0.65, 0.001));
      expect(controller.estimatedSecondsRemaining.value, 10);

      controller.dismissHomeBanner();
      expect(controller.showHomeSyncBanner, isFalse);

      controller.setStatus(SyncStatusState.upToDate);
      expect(controller.isFirstSync.value, isFalse);
      expect(controller.overallProgress, 1.0);
    });
  });

  group('FirstSyncAlertDialog & SyncStatusBanner widget tests', () {
    testWidgets('FirstSyncAlertDialog shows download copy and dismisses on Got it',
        (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const Scaffold(
            body: FirstSyncAlertDialog(direction: FirstSyncDirection.download),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Initial Cloud Sync'), findsOneWidget);
      expect(
        find.textContaining('downloaded from the cloud'),
        findsOneWidget,
      );
      expect(
        find.textContaining('keep WristTrack open and connected to the internet'),
        findsOneWidget,
      );
      expect(find.text('Got it'), findsOneWidget);
    });

    testWidgets('FirstSyncAlertDialog shows upload copy when uploading', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const Scaffold(
            body: FirstSyncAlertDialog(direction: FirstSyncDirection.upload),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('uploaded to the cloud'), findsOneWidget);
    });

    testWidgets('SyncStatusBanner displays ETA and hides when dismissed', (tester) async {
      final controller = Get.put(SyncController());
      controller.beginSyncSession(
        isFirstSync: true,
        isManualSync: false,
        direction: FirstSyncDirection.download,
      );
      controller.watchTotal.value = 5;
      controller.watchSynced.value = 5;
      controller.accuracyTotal.value = 5;
      controller.accuracySynced.value = 5;
      controller.imageTotal.value = 10;
      controller.imageSynced.value = 5;
      controller.recordImageBatch(
        count: 5,
        elapsed: const Duration(seconds: 20),
      );

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: Column(
              children: [
                SyncStatusBanner(onTap: () {}),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('First sync in progress'), findsOneWidget);
      expect(find.text('65%'), findsOneWidget);
      expect(find.text('~20 sec remaining'), findsOneWidget);
      expect(find.text('Keep app open & online'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pump();

      expect(find.text('First sync in progress'), findsNothing);
    });

    testWidgets('FirstSyncDialogHelper displays dialog once when flagged', (tester) async {
      final controller = Get.put(SyncController());
      controller.triggerFirstSyncAlert(FirstSyncDirection.download);

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: Builder(
              builder: (context) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  FirstSyncDialogHelper.maybeShowFirstSyncDialog(context);
                });
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Initial Cloud Sync'), findsOneWidget);
      expect(controller.shouldShowFirstSyncAlert.value, isFalse);

      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();

      expect(find.text('Initial Cloud Sync'), findsNothing);
    });
  });
}
