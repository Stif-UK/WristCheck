import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wristcheck/controllers/language_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/measurement.dart';
import 'package:wristcheck/model/upload_methods.dart';
import 'package:wristcheck/model/watches.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';
import 'package:wristcheck/ui/widgets/watch_formfield.dart';
import 'package:wristcheck/util/cloud_migration_util.dart';
import 'package:wristcheck/util/view_watch_helper.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    await initializeDateFormatting();
    tempDir = await Directory.systemTemp.createTemp('wristcheck_date_sync_test_');
    Hive.init(tempDir.path);
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(WatchesAdapter());
    }
  });

  setUp(() async {
    Get.reset();
    if (Hive.isBoxOpen('WatchBox')) {
      await Hive.box<Watches>('WatchBox').clear();
    } else {
      await Hive.openBox<Watches>('WatchBox');
    }
    SharedPreferences.setMockInitialValues({
      'appPurchased': false,
      'locale': 'en_US',
    });
    await WristCheckPreferences.init();
  });

  tearDownAll(() async {
    if (Hive.isBoxOpen('WatchBox')) {
      await Hive.box<Watches>('WatchBox').close();
    }
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Watches buildBaseWatch({
    String id = 'watch-1',
    String manufacturer = 'Omega',
    String model = 'Speedmaster',
    int serviceInterval = 5,
  }) {
    return Watches.fromJson({
      'id': id,
      'manufacturer': manufacturer,
      'model': model,
      'favourite': false,
      'service_interval': serviceInterval,
      'wear_list': <String>[],
      'is_deleted': false,
      'front_image_synced': true,
      'back_image_synced': true,
      'lume_image_synced': true,
    });
  }

  group('Watches & Measurement serialization date guard', () {
    test('Watches.toJson strips out-of-range dates that would emit +YYYYYY ISO strings', () {
      final watch = buildBaseWatch(id: 'watch-bad-date')
        ..purchaseDate = DateTime(20375, 5, 3)
        ..lastServicedDate = DateTime(25, 5, 3)
        ..nextServiceDue = DateTime(20380, 5, 3)
        ..soldDate = DateTime(2024, 6, 15)
        ..deliveryDate = DateTime(20375, 1, 1)
        ..warrantyEndDate = DateTime(2029, 6, 15)
        ..wearList = [
          DateTime(2025, 1, 10),
          DateTime(20375, 5, 3),
          DateTime(1800, 1, 1),
        ]
        ..updatedAt = DateTime.utc(20375, 1, 1);

      final json = watch.toJson();

      expect(json['purchase_date'], isNull);
      expect(json['last_serviced_date'], isNull);
      expect(json['next_service_due'], isNull);
      expect(json['delivery_date'], isNull);
      expect(json['sold_date'], DateTime(2024, 6, 15).toIso8601String());
      expect(json['warranty_end_date'], DateTime(2029, 6, 15).toIso8601String());
      expect(json['wear_list'], [DateTime(2025, 1, 10).toIso8601String()]);

      final updatedAtStr = json['updated_at'] as String;
      expect(updatedAtStr.startsWith('+'), isFalse);
      expect(DateTime.parse(updatedAtStr).year, inInclusiveRange(2020, 2100));
    });

    test('Watches.toJson keeps valid next_service_due beyond 2100 when within 2200', () {
      final watch = buildBaseWatch(
        id: 'watch-future-service',
        manufacturer: 'Rolex',
        model: 'Explorer',
        serviceInterval: 50,
      )
        ..purchaseDate = DateTime(2080, 1, 1)
        ..nextServiceDue = DateTime(2130, 1, 1);

      final json = watch.toJson();
      expect(json['purchase_date'], DateTime(2080, 1, 1).toIso8601String());
      expect(json['next_service_due'], DateTime(2130, 1, 1).toIso8601String());
    });

    test('Measurement.toJson replaces out-of-range timestamps with safe current timestamps', () {
      final measurement = Measurement.fromJson({
        'id': 'meas-1',
        'watch_id': 'watch-1',
        'base_line': true,
      })
        ..watchKey = 1
        ..atomicTime = DateTime(20375, 5, 3)
        ..watchTime = DateTime(25, 1, 1)
        ..updatedAt = DateTime.utc(20375, 5, 3);

      final json = measurement.toJson('user-1');

      for (final key in ['atomic_time', 'watch_time', 'updated_at']) {
        final value = json[key] as String;
        expect(value.startsWith('+'), isFalse);
        expect(DateTime.parse(value).year, inInclusiveRange(2020, 2100));
      }
    });
  });

  group('Date input parser year bounds', () {
    test('UploadMethods.parseFlexibleDate rejects out-of-range years', () {
      expect(UploadMethods.parseFlexibleDate('+020375-05-03'), isNull);
      expect(UploadMethods.parseFlexibleDate('03/05/20375'), isNull);
      expect(UploadMethods.parseFlexibleDate('May 3, 20375'), isNull);
      expect(UploadMethods.parseFlexibleDate('03/05/25'), isNull);
      expect(UploadMethods.parseFlexibleDate('2025-05-03'), DateTime(2025, 5, 3));
      expect(UploadMethods.parseFlexibleDate('03/05/2025'), DateTime(2025, 5, 3));
    });

    testWidgets('ViewWatchHelper.getDateFromFieldString rejects out-of-range years', (tester) async {
      Get.put(LanguageController());
      late BuildContext capturedContext;

      await tester.pumpWidget(
        GetMaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              capturedContext = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(capturedContext, isNotNull);
      expect(ViewWatchHelper.getDateFromFieldString('May 3, 20375'), isNull);
      expect(ViewWatchHelper.getDateFromFieldString('May 3, 2025'), DateTime(2025, 5, 3));
    });

    testWidgets('WatchFormField with datePicker=true renders readOnly TextField', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WatchFormField(
              fieldTitle: 'Purchase Date',
              hintText: 'Purchase Date',
              textCapitalization: TextCapitalization.none,
              controller: controller,
              enabled: true,
              datePicker: true,
            ),
          ),
        ),
      );

      final textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.readOnly, isTrue);
    });
  });

  group('CloudMigrationUtil corrupted date cleanup', () {
    test('migrateExistingWatches clears out-of-range dates and marks watch dirty', () async {
      final box = Hive.box<Watches>('WatchBox');
      final watch = buildBaseWatch(
        id: 'watch-corrupt',
        manufacturer: 'Seiko',
        model: 'SPB143',
        serviceInterval: 5,
      )
        ..purchaseDate = DateTime(2024, 5, 3)
        ..lastServicedDate = DateTime(20375, 5, 3)
        ..nextServiceDue = DateTime(20380, 5, 3)
        ..warrantyEndDate = DateTime(20375, 5, 3)
        ..wearList = [DateTime(2025, 1, 1), DateTime(20375, 5, 3)]
        ..updatedAt = DateTime.utc(2026, 1, 1);
      await box.add(watch);

      CloudMigrationUtil.migrateExistingWatches();

      final saved = box.values.first;
      expect(saved.purchaseDate, DateTime(2024, 5, 3));
      expect(saved.lastServicedDate, isNull);
      expect(saved.nextServiceDue, DateTime(2029, 5, 3));
      expect(saved.warrantyEndDate, isNull);
      expect(saved.wearList, [DateTime(2025, 1, 1)]);
      expect(saved.isDirty, isTrue);
    });
  });
}
