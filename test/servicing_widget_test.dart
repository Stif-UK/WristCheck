import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wristcheck/controllers/language_controller.dart';
import 'package:wristcheck/controllers/wristcheck_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/enums/calendar_view_enum.dart';
import 'package:wristcheck/model/watches.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';
import 'package:wristcheck/ui/ServicingWidget.dart';
import 'package:wristcheck/ui/calendar/calendarhome.dart';
import 'package:wristcheck/ui/calendar/schedule_view.dart';
import 'package:wristcheck/ui/more_menu/timeline/timeline_body.dart';
import 'package:wristcheck/ui/more_menu/timeline/wristcheck_timeline_card.dart';
import 'package:wristcheck/util/timeline_helper.dart';

Watches _makeWatch({
  required String manufacturer,
  required String model,
  String status = 'In Collection',
  DateTime? nextServiceDue,
  DateTime? warrantyEndDate,
  DateTime? purchaseDate,
}) {
  return Watches()
    ..manufacturer = manufacturer
    ..model = model
    ..status = status
    ..favourite = false
    ..wearList = <DateTime>[]
    ..frontImagePath = ''
    ..backImagePath = ''
    ..lumeImagePath = ''
    ..nextServiceDue = nextServiceDue
    ..warrantyEndDate = warrantyEndDate
    ..purchaseDate = purchaseDate;
}

void main() {
  late Directory tempDir;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting();
    SharedPreferences.setMockInitialValues({
      'appPurchased': true,
      'locale': 'en_US',
    });
    await WristCheckPreferences.init();

    tempDir = await Directory.systemTemp.createTemp('wristcheck_servicing_test_');
    Hive.init(tempDir.path);
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(WatchesAdapter());
    }
    await Hive.openBox<Watches>('WatchBox', bytes: Uint8List(0));
  });

  setUp(() async {
    Get.reset();
    await Hive.box<Watches>('WatchBox').clear();
    Get.put(WristCheckController());
    Get.put(LanguageController());
  });

  tearDown(() {
    Get.reset();
  });

  tearDownAll(() async {
    await Hive.box<Watches>('WatchBox').close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<void> pumpServicingWidget(WidgetTester tester) async {
    await tester.pumpWidget(
      GetMaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: ServicingWidget(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pumpCalendarHome(WidgetTester tester) async {
    await tester.pumpWidget(
      GetMaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(body: CalendarHome()),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('ServicingWidget timeline refactor', () {
    testWidgets('does not render TabBar and shows empty timeline message when no dates exist',
        (tester) async {
      await Hive.box<Watches>('WatchBox').add(
        _makeWatch(manufacturer: 'Seiko', model: 'Prospex'),
      );

      await pumpServicingWidget(tester);

      expect(find.byType(TabBar), findsNothing);
      expect(find.byType(TabBarView), findsNothing);
      expect(find.byType(TimelineBody), findsOneWidget);
      expect(
        find.text(
          "No data was found to display.\n\nAdd dates to the 'schedule' tab for your watches to populate your timeline.",
        ),
        findsOneWidget,
      );
    });

    testWidgets('renders single vertically scrolling timeline with next service and warranty dates',
        (tester) async {
      final box = Hive.box<Watches>('WatchBox');
      await box.addAll([
        _makeWatch(
          manufacturer: 'Omega',
          model: 'Seamaster',
          nextServiceDue: DateTime(2028, 6, 15),
          warrantyEndDate: DateTime(2027, 3, 10),
          purchaseDate: DateTime(2022, 3, 10),
        ),
        _makeWatch(
          manufacturer: 'Rolex',
          model: 'Explorer',
          nextServiceDue: DateTime(2027, 9, 1),
        ),
        // Non-in-collection watches should not show up
        _makeWatch(
          manufacturer: 'Tudor',
          model: 'Black Bay',
          status: 'Sold',
          nextServiceDue: DateTime(2029, 1, 1),
          warrantyEndDate: DateTime(2029, 2, 1),
        ),
      ]);

      await pumpServicingWidget(tester);

      expect(find.byType(TabBar), findsNothing);
      expect(find.byType(TabBarView), findsNothing);
      expect(find.byType(ListView), findsOneWidget);

      // Both next service and warranty events are shown, without purchase/sold events
      expect(find.text('2027'), findsOneWidget);
      expect(find.text('Omega Seamaster warranty expires'), findsOneWidget);
      expect(find.text('Rolex Explorer next service due'), findsOneWidget);
      expect(find.text('Omega Seamaster purchased'), findsNothing);
      expect(find.text('Tudor Black Bay next service due'), findsNothing);

      // Scroll down to verify remaining timeline tiles are rendered lazily in the scrollable list
      await tester.scrollUntilVisible(
        find.text('Omega Seamaster next service due'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('2028'), findsOneWidget);
      expect(find.text('Omega Seamaster next service due'), findsOneWidget);

      // Chronological order check (2028 -> Omega service)
      final y2028 = tester.getTopLeft(find.text('2028')).dy;
      final omegaService = tester.getTopLeft(find.text('Omega Seamaster next service due')).dy;
      expect(y2028, lessThan(omegaService));
    });

    testWidgets('updates timeline reactively when watch box changes', (tester) async {
      await pumpServicingWidget(tester);
      expect(find.byType(WristCheckTimelineCard), findsNothing);

      await Hive.box<Watches>('WatchBox').add(
        _makeWatch(
          manufacturer: 'Grand Seiko',
          model: 'Snowflake',
          warrantyEndDate: DateTime(2029, 5, 20),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('2029'), findsOneWidget);
      expect(find.text('Grand Seiko Snowflake warranty expires'), findsOneWidget);
    });

    testWidgets('ServicingWidget no longer shows bottom help or calendar toggle buttons',
        (tester) async {
      await pumpServicingWidget(tester);

      expect(find.byIcon(Icons.calendar_month_sharp), findsNothing);
      expect(find.byTooltip('Help'), findsNothing);
    });

    testWidgets('year header sorts before Jan 1 events in ascending timeline', (tester) async {
      await Hive.box<Watches>('WatchBox').add(
        _makeWatch(
          manufacturer: 'Cartier',
          model: 'Tank',
          nextServiceDue: DateTime(2028, 1, 1),
        ),
      );

      await pumpServicingWidget(tester);

      final y2028 = tester.getTopLeft(find.text('2028')).dy;
      final cartierService = tester.getTopLeft(find.text('Cartier Tank next service due')).dy;
      expect(y2028, lessThan(cartierService));

      final events = TimeLineHelper.getTimeLineData(
        true,
        false,
        false,
        false,
        true,
        true,
        false,
        context: tester.element(find.byType(ServicingWidget)),
      );
      expect(events.first.description, '2028');
      expect(events.last.watch?.model, 'Tank');
    });

    testWidgets('uses past tense for dates in the past and future/present tense for today and future dates',
        (tester) async {
      final now = DateTime(2026, 12, 10, 15, 30);
      await Hive.box<Watches>('WatchBox').addAll([
        _makeWatch(
          manufacturer: 'Omega',
          model: 'PastWatch',
          warrantyEndDate: DateTime(2026, 12, 9),
          nextServiceDue: DateTime(2025, 5, 1),
        ),
        _makeWatch(
          manufacturer: 'Rolex',
          model: 'TodayWatch',
          warrantyEndDate: DateTime(2026, 12, 10),
          nextServiceDue: DateTime(2026, 12, 10),
        ),
        _makeWatch(
          manufacturer: 'Tudor',
          model: 'FutureWatch',
          warrantyEndDate: DateTime(2027, 1, 5),
          nextServiceDue: DateTime(2027, 6, 1),
        ),
        _makeWatch(
          manufacturer: 'Sinn',
          model: 'PastPreOrder',
          status: 'Pre-Order',
        )..deliveryDate = DateTime(2026, 11, 1),
        _makeWatch(
          manufacturer: 'Nomos',
          model: 'FuturePreOrder',
          status: 'Pre-Order',
        )..deliveryDate = DateTime(2027, 2, 1),
      ]);

      await pumpServicingWidget(tester);

      final events = TimeLineHelper.getTimeLineData(
        true,
        false,
        false,
        false,
        true,
        true,
        true,
        context: tester.element(find.byType(ServicingWidget)),
        nowOverride: now,
      );

      final descriptions = events.map((e) => e.description).toList();
      expect(descriptions, contains('Omega PastWatch warranty expired'));
      expect(descriptions, contains('Omega PastWatch service was due'));
      expect(descriptions, contains('Rolex TodayWatch warranty expires'));
      expect(descriptions, contains('Rolex TodayWatch next service due'));
      expect(descriptions, contains('Tudor FutureWatch warranty expires'));
      expect(descriptions, contains('Tudor FutureWatch next service due'));
      expect(descriptions, contains('Sinn PastPreOrder pre-order was due'));
      expect(descriptions, contains('Nomos FuturePreOrder pre-order due'));
    });
  });

  group('CalendarHome view selector and schedule help', () {
    testWidgets('renders Calendar, Timeline, Schedule ChoiceChips and switches views',
        (tester) async {
      final controller = Get.find<WristCheckController>();
      await pumpCalendarHome(tester);

      expect(find.byType(ChoiceChip), findsNWidgets(3));
      expect(find.text('Calendar'), findsOneWidget);
      expect(find.text('Timeline'), findsOneWidget);
      expect(find.text('Schedule'), findsOneWidget);

      final screenCenterX = tester.getCenter(find.byType(CalendarHome)).dx;
      final calendarChipLeft = tester.getTopLeft(find.widgetWithText(ChoiceChip, 'Calendar')).dx;
      final scheduleChipRight = tester.getTopRight(find.widgetWithText(ChoiceChip, 'Schedule')).dx;
      final chipGroupCenterX = (calendarChipLeft + scheduleChipRight) / 2;
      expect((chipGroupCenterX - screenCenterX).abs(), lessThan(2.0));

      // Default view is Calendar (ScheduleView) without bottom view toggle button or help icon
      expect(controller.selectedCalendarView.value, CalendarViewEnum.calendar);
      expect(find.byType(ScheduleView), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is FaIcon && w.icon == FontAwesomeIcons.businessTime,
        ),
        findsNothing,
      );
      expect(find.byIcon(Icons.help_outline), findsNothing);

      // Switch to Timeline placeholder
      await tester.tap(find.widgetWithText(ChoiceChip, 'Timeline'));
      await tester.pumpAndSettle();
      expect(controller.selectedCalendarView.value, CalendarViewEnum.timeline);
      expect(find.text('Timeline view coming soon.'), findsOneWidget);
      expect(find.byIcon(Icons.help_outline), findsNothing);

      // Switch to Schedule (ServicingWidget) and verify top-right help icon
      await tester.tap(find.widgetWithText(ChoiceChip, 'Schedule'));
      await tester.pumpAndSettle();
      expect(controller.selectedCalendarView.value, CalendarViewEnum.schedule);
      expect(find.byType(ServicingWidget), findsOneWidget);

      final scheduleViewCenterX = (tester.getTopLeft(find.widgetWithText(ChoiceChip, 'Calendar')).dx +
              tester.getTopRight(find.widgetWithText(ChoiceChip, 'Schedule')).dx) /
          2;
      expect((scheduleViewCenterX - screenCenterX).abs(), lessThan(2.0));

      final helpIcon = find.byIcon(Icons.help_outline);
      expect(helpIcon, findsOneWidget);
      final chipTop = tester.getTopLeft(find.widgetWithText(ChoiceChip, 'Schedule')).dy;
      final helpTopLeft = tester.getTopLeft(helpIcon);
      expect((helpTopLeft.dy - chipTop).abs(), lessThan(24));
      expect(helpTopLeft.dx, greaterThan(tester.getTopRight(find.widgetWithText(ChoiceChip, 'Schedule')).dx));

      // Tapping help icon opens styled help defaultDialog matching other help dialogs
      await tester.tap(helpIcon);
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
      expect(find.text('Service and Warranty schedule'), findsOneWidget);
      expect(
        find.textContaining('This page allows you to view a schedule of tracked service dates'),
        findsOneWidget,
      );
    });
  });
}
