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

  test('LanguageEnum includes Brazilian Portuguese with pt_BR locale', () {
    expect(LanguageEnum.values, contains(LanguageEnum.ptBR));
    expect(LanguageEnum.ptBR.name, 'Português (Brasil)');
    expect(LanguageEnum.ptBR.locale, const Locale('pt', 'BR'));
  });

  test('LanguageController.parseLocale handles region tags correctly', () {
    expect(LanguageController.parseLocale('pt-BR'), const Locale('pt', 'BR'));
    expect(LanguageController.parseLocale('pt_BR'), const Locale('pt', 'BR'));
    expect(LanguageController.parseLocale('pt'), const Locale('pt'));
    expect(LanguageController.parseLocale('en'), const Locale('en'));
  });

  test('All localization delegates support Locale(pt, BR)', () {
    const ptBr = Locale('pt', 'BR');
    expect(AppLocalizations.supportedLocales, contains(ptBr));
    expect(AppLocalizations.delegate.isSupported(ptBr), isTrue);
    expect(GlobalMaterialLocalizations.delegate.isSupported(ptBr), isTrue);
    expect(GlobalCupertinoLocalizations.delegate.isSupported(ptBr), isTrue);
    expect(GlobalWidgetsLocalizations.delegate.isSupported(ptBr), isTrue);
    expect(SfGlobalLocalizations.delegate.isSupported(ptBr), isTrue);
  });

  test('DateFormat formats dates in pt_BR', () async {
    await initializeDateFormatting('pt_BR', null);
    final formatted = DateFormat('yMMMd', const Locale('pt', 'BR').toString())
        .format(DateTime(2026, 3, 15));
    expect(formatted.toLowerCase(), contains('mar'));
  });

  testWidgets('LanguageSelection displays Brazilian Portuguese and marks it selected when active',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'language': 'pt-BR'});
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

    expect(find.text('Idioma'), findsOneWidget);

    final ptBrTile = find.text('Português (Brasil)');
    await tester.scrollUntilVisible(ptBrTile, 100);
    expect(ptBrTile, findsOneWidget);

    final ptBrListTile = find.ancestor(
      of: ptBrTile,
      matching: find.byType(ListTile),
    );
    expect(
      find.descendant(of: ptBrListTile, matching: find.byIcon(Icons.check)),
      findsOneWidget,
    );
  });

  testWidgets('LanguageController restores pt-BR preference on startup',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'language': 'pt-BR'});
    await WristCheckPreferences.init();

    final controller = Get.put(LanguageController());
    expect(controller.language.value, const Locale('pt', 'BR'));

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
                  Text(l10n.nWatches(2)),
                ],
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Configurações'), findsOneWidget);
    expect(find.text('Restaurar Imagens dos Relógios'), findsOneWidget);
    expect(find.text('2 relógios'), findsOneWidget);
  });
}
