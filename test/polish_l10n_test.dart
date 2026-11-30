import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syncfusion_localizations/syncfusion_localizations.dart';
import 'package:wristcheck/controllers/language_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/enums/language_enum.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';
import 'package:wristcheck/ui/settings/language_selection.dart';

void main() {
  setUp(() {
    Get.reset();
    Get.testMode = true;
  });

  tearDown(() {
    Get.reset();
  });

  test('LanguageEnum includes Polish with pl locale', () {
    expect(LanguageEnum.values, contains(LanguageEnum.pl));
    expect(LanguageEnum.pl.name, 'Polski');
    expect(LanguageEnum.pl.locale, const Locale('pl'));
  });

  test('All localization delegates support Locale(pl)', () {
    const pl = Locale('pl');
    expect(AppLocalizations.supportedLocales, contains(pl));
    expect(AppLocalizations.delegate.isSupported(pl), isTrue);
    expect(GlobalMaterialLocalizations.delegate.isSupported(pl), isTrue);
    expect(GlobalCupertinoLocalizations.delegate.isSupported(pl), isTrue);
    expect(GlobalWidgetsLocalizations.delegate.isSupported(pl), isTrue);
    expect(SfGlobalLocalizations.delegate.isSupported(pl), isTrue);
  });

  test('DateFormat formats dates in pl', () async {
    await initializeDateFormatting('pl', null);
    final formatted =
        DateFormat('yMMMd', const Locale('pl').toString()).format(DateTime(2026, 3, 15));
    expect(formatted.toLowerCase(), contains('mar'));
  });

  testWidgets('LanguageSelection displays Polski and marks it selected when active',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'language': 'pl'});
    await WristCheckPreferences.init();

    final controller = Get.put(LanguageController());

    await tester.pumpWidget(
      Obx(
        () => MaterialApp(
          locale: controller.language.value,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            SfGlobalLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: LanguageSelection(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Język'), findsOneWidget);

    final plTile = find.text('Polski');
    await tester.scrollUntilVisible(plTile, 100);
    expect(plTile, findsOneWidget);

    final plListTile = find.ancestor(
      of: plTile,
      matching: find.byType(ListTile),
    );
    expect(
      find.descendant(of: plListTile, matching: find.byIcon(Icons.check)),
      findsOneWidget,
    );
  });

  testWidgets('AppLocalizations renders Polish translations and plural forms',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'language': 'pl'});
    await WristCheckPreferences.init();

    final controller = Get.put(LanguageController());
    expect(controller.language.value, const Locale('pl'));

    await tester.pumpWidget(
      MaterialApp(
        locale: controller.language.value,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          SfGlobalLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            final l10n = AppLocalizations.of(context)!;
            return Scaffold(
              body: Column(
                children: [
                  Text(l10n.settings),
                  Text(l10n.restoreWatchImages),
                  Text(l10n.nWatches(1)),
                  Text(l10n.nWatches(2)),
                  Text(l10n.nWatches(5)),
                ],
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ustawienia'), findsOneWidget);
    expect(find.text('Przywróć zdjęcia zegarków'), findsOneWidget);
    expect(find.text('1 zegarek'), findsOneWidget);
    expect(find.text('2 zegarki'), findsOneWidget);
    expect(find.text('5 zegarków'), findsOneWidget);
  });

  testWidgets('LanguageSelection is scrollable on compact viewports',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await WristCheckPreferences.init();
    Get.put(LanguageController());

    tester.view.physicalSize = const Size(400, 320);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          SfGlobalLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: LanguageSelection(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Scrollbar), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('Polski'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('Polski'),
      100,
      scrollable: find.byType(Scrollable),
    );
    await tester.pumpAndSettle();

    expect(find.text('Polski'), findsOneWidget);
  });
}
