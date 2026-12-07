import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wristcheck/boxes.dart';
import 'package:wristcheck/config.dart';
import 'package:wristcheck/controllers/accuracy_controller.dart';
import 'package:wristcheck/controllers/watchview_controller.dart';
import 'package:wristcheck/controllers/wristcheck_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/measurement.dart';
import 'package:wristcheck/model/watches.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';
import 'package:wristcheck/ui/Accuracy.dart';
import 'package:wristcheck/ui/watch/header/accuracy_row.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({
      'appPurchased': true,
      'showAccuracyHelp': false,
      'locale': 'en_US',
    });
    await WristCheckPreferences.init();

    tempDir = await Directory.systemTemp.createTemp('wristcheck_accuracy_test_');
    Hive.init(tempDir.path);
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(WatchesAdapter());
    }
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(MeasurementAdapter());
    }
    await Hive.openBox<Watches>('WatchBox', bytes: Uint8List(0));
    await Hive.openBox<Measurement>('AccuracyBox', bytes: Uint8List(0));
  });

  setUp(() async {
    Get.reset();
    Get.testMode = true;
    WristCheckConfig.enableTimeOverride = true;
    WristCheckConfig.customTime = DateTime(2026, 12, 7, 10, 10, 0);
    await Hive.box<Watches>('WatchBox').clear();
    await Hive.box<Measurement>('AccuracyBox').clear();

    Get.put(WristCheckController());
    Get.put(WatchViewController());
  });

  tearDown(() {
    WristCheckConfig.enableTimeOverride = false;
    Get.reset();
  });

  tearDownAll(() async {
    await Hive.box<Watches>('WatchBox').close();
    await Hive.box<Measurement>('AccuracyBox').close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<Watches> createWatch() async {
    final watch = Watches.fromJson({
      'id': 'watch-uuid-1',
      'manufacturer': 'Omega',
      'model': 'Speedmaster',
      'favourite': false,
      'service_interval': 5,
      'wear_list': <String>[],
      'updated_at': DateTime.utc(2026, 12, 7).toIso8601String(),
      'is_deleted': false,
    });
    await Hive.box<Watches>('WatchBox').add(watch);
    return watch;
  }

  testWidgets('Accuracy resets stale valueRecorded from prior visit and records baseline to Hive',
      (WidgetTester tester) async {
    final watch = (await tester.runAsync(() => createWatch()))!;

    // Simulate stale state left over from a previous session in the singleton controller
    final controller = Get.put(AccuracyController());
    controller.updateValueRecorded(true);
    controller.updateIsSaving(false);

    await tester.pumpWidget(
      GetMaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Accuracy(currentWatch: watch),
      ),
    );
    await tester.pumpAndSettle();

    // Should reset to "Record" instead of showing stale "Saved!"
    expect(find.text('Record'), findsOneWidget);
    expect(find.text('Saved!'), findsNothing);
    expect(controller.baseLine.value, isTrue);

    await tester.ensureVisible(find.text('Record'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Record'));
      await Future.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();

    // Saved to Hive and UI updated to Saved!
    final savedMeasurements = Boxes.getMeasurementsForWatch(watch).toList();
    expect(savedMeasurements, hasLength(1));
    expect(savedMeasurements.first.baseLine, isTrue);
    expect(find.text('Saved!'), findsOneWidget);
    expect(controller.data, hasLength(1));
  });

  testWidgets('Accuracy excludes soft-deleted records and defaults baseline to false when records exist',
      (WidgetTester tester) async {
    final watch = await tester.runAsync(() => createWatch());
    final watchKey = watch!.key as int;

    await tester.runAsync(() async {
      await Hive.box<Measurement>('AccuracyBox').addAll([
        Measurement()
          ..watchKey = watchKey
          ..baseLine = true
          ..atomicTime = DateTime(2026, 12, 6, 10, 0)
          ..watchTime = DateTime(2026, 12, 6, 10, 0)
          ..rawAccuracy = null
          ..isDeleted = false,
        Measurement()
          ..watchKey = watchKey
          ..baseLine = false
          ..atomicTime = DateTime(2026, 12, 6, 12, 0)
          ..watchTime = DateTime(2026, 12, 6, 12, 0)
          ..rawAccuracy = 0.0
          ..isDeleted = true,
      ]);
    });

    await tester.pumpWidget(
      GetMaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Accuracy(currentWatch: watch),
      ),
    );
    await tester.pumpAndSettle();

    final controller = Get.find<AccuracyController>();
    expect(controller.data, hasLength(1));
    expect(controller.baseLine.value, isFalse);
  });

  testWidgets('Swiping measurement requires confirmation before deleting',
      (WidgetTester tester) async {
    final watch = await tester.runAsync(() => createWatch());
    final watchKey = watch!.key as int;

    await tester.runAsync(() async {
      await Hive.box<Measurement>('AccuracyBox').add(
        Measurement()
          ..watchKey = watchKey
          ..baseLine = true
          ..atomicTime = DateTime(2026, 12, 6, 10, 0)
          ..watchTime = DateTime(2026, 12, 6, 10, 0)
          ..rawAccuracy = null
          ..isDeleted = false,
      );
    });

    await tester.pumpWidget(
      GetMaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Accuracy(currentWatch: watch),
      ),
    );
    await tester.pumpAndSettle();

    final dismissibleFinder = find.byType(Dismissible);
    expect(dismissibleFinder, findsOneWidget);
    await tester.ensureVisible(dismissibleFinder);
    await tester.pumpAndSettle();

    // Swipe end-to-start -> dialog appears
    await tester.drag(dismissibleFinder, const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);

    // Cancel keeps the record intact
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(Boxes.getMeasurementsForWatch(watch), hasLength(1));
    expect(find.byType(Dismissible), findsOneWidget);

    // Swipe again and confirm Delete -> record is removed
    await tester.drag(find.byType(Dismissible), const Offset(-500, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(Boxes.getMeasurementsForWatch(watch), isEmpty);
    expect(find.byType(Dismissible), findsNothing);
  });

  testWidgets('Recording follow-up measurement computes rate and updates AccuracyRow',
      (WidgetTester tester) async {
    final watch = await createWatch();
    final watchKey = watch.key as int;

    // Baseline taken 24h ago: watch read 10:10:00 at atomic 10:10:00 (0s error)
    await Hive.box<Measurement>('AccuracyBox').add(
      Measurement()
        ..watchKey = watchKey
        ..baseLine = true
        ..atomicTime = DateTime(2026, 12, 6, 10, 10, 0)
        ..watchTime = DateTime(2026, 12, 6, 10, 10, 0)
        ..rawAccuracy = null
        ..isDeleted = false,
    );

    // Current atomic time is 2026-12-07 10:10:00; Accuracy initializes watchDateTime to +1 min (10:11:00)
    // -> watch gained +60s over 24h (+60.0 seconds/day)
    await tester.pumpWidget(
      GetMaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Accuracy(currentWatch: watch),
      ),
    );
    await tester.pumpAndSettle();

    expect(Get.find<AccuracyController>().baseLine.value, isFalse);
    await tester.ensureVisible(find.text('Record'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record'));
    await tester.pumpAndSettle();

    expect(find.text('Saved!'), findsOneWidget);
    final records = Boxes.getMeasurementsForWatch(watch).toList();
    expect(records, hasLength(2));
    final followUp = records.last;
    expect(followUp.baseLine, isFalse);
    expect(followUp.rawAccuracy, isNotNull);
    expect(followUp.rawAccuracy! * 86400.0, closeTo(60.0, 0.01));
  });

  testWidgets('AccuracyRow reacts to AccuracyBox changes', (WidgetTester tester) async {
    final watch = await createWatch();
    final watchKey = watch.key as int;

    await tester.pumpWidget(
      GetMaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: AccuracyRow(currentWatch: watch),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No records tracked'), findsOneWidget);

    await Hive.box<Measurement>('AccuracyBox').add(
      Measurement()
        ..watchKey = watchKey
        ..baseLine = true
        ..atomicTime = DateTime(2026, 12, 7, 10, 0)
        ..watchTime = DateTime(2026, 12, 7, 10, 0)
        ..rawAccuracy = null
        ..isDeleted = false,
    );
    await tester.pumpAndSettle();

    expect(find.text('Measurement in progress...'), findsOneWidget);
  });
}
