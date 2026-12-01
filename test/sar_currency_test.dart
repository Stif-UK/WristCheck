import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wristcheck/controllers/wristcheck_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/enums/location.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';
import 'package:wristcheck/util/wristcheck_formatter.dart';

void main() {
  setUp(() {
    Get.reset();
    Get.testMode = true;
  });

  tearDown(() {
    Get.reset();
  });

  test('LocationEnum includes sar and maps to/from locale strings', () {
    expect(LocationEnum.values, contains(LocationEnum.sar));
    expect(WristCheckFormatter.getLocaleString(LocationEnum.sar), 'ar_SA');
    expect(WristCheckFormatter.getLocaleEnum('ar_SA'), LocationEnum.sar);
    expect(WristCheckFormatter.getLocaleEnum('en_SA'), LocationEnum.sar);
  });

  test('SAR currency formatting displays SAR symbol and expected decimals', () {
    expect(
      WristCheckFormatter.getCurrencyFormat('ar_SA').format(12345.99),
      'SAR 12,345.99',
    );
    expect(
      WristCheckFormatter.getCurrencyFormat('ar_SA', decimalDigits: 0)
          .format(12345),
      'SAR 12,345',
    );
    expect(
      WristCheckFormatter.getCurrencyFormat('en_SA').format(12345.99),
      'SAR 12,345.99',
    );
    expect(WristCheckFormatter.getCurrencyValue('ar_SA', 1500, 0), 'SAR 1,500');
    expect(WristCheckFormatter.getCurrencyValue('ar_SA', 0, 0), '');
  });

  test('WristCheckController persists SAR locale preference and formats decimals',
      () async {
    SharedPreferences.setMockInitialValues({
      'appPurchased': true,
      'locale': 'en_US',
    });
    await WristCheckPreferences.init();

    final controller = Get.put(WristCheckController());
    await controller.updateLocale(LocationEnum.sar);

    expect(controller.locale.value, LocationEnum.sar);
    expect(WristCheckPreferences.getLocale(), 'ar_SA');
    expect(WristCheckFormatter.getLocalizedDecimal(1234.56, 2), '1,234.56');
  });

  testWidgets('WristCheckFormatter.getLocaleDisplayText returns Saudi Riyal',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      GetMaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            return Text(WristCheckFormatter.getLocaleDisplayText(LocationEnum.sar));
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Saudi Riyal'), findsOneWidget);
  });
}
