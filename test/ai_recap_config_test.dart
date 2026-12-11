import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wristcheck/config.dart';
import 'package:wristcheck/controllers/ai_credit_controller.dart';
import 'package:wristcheck/controllers/wristcheck_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/ai_recap_config.dart';
import 'package:wristcheck/model/enums/wrist_recap_enums.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';
import 'package:wristcheck/ui/watch_home_drawer.dart';

void main() {
  setUp(() async {
    Get.reset();
    SharedPreferences.setMockInitialValues({
      'appPurchased': false,
      'locale': 'en_US',
    });
    await WristCheckPreferences.init();
    WristCheckConfig.enableAiWatchSearch = true;
    WristCheckConfig.enableAiRecapInsights = true;
    WristCheckConfig.useAnimations = false;
  });

  Widget wrapWithApp(Widget child) {
    return GetMaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    );
  }

  group('AiRecapConfig parsing', () {
    test('parses valid full JSON payload', () {
      const jsonStr =
          '{"enabled":true,"monthly_cost":2,"annual_cost":3,"min_wears_monthly":5,"min_wears_annual":15,"pro_regen_cooldown_hours":12,"max_regens_per_period":4}';
      final cfg = AiRecapConfig.fromJsonString(jsonStr);

      expect(cfg.enabled, isTrue);
      expect(cfg.monthlyCost, 2);
      expect(cfg.annualCost, 3);
      expect(cfg.minWearsMonthly, 5);
      expect(cfg.minWearsAnnual, 15);
      expect(cfg.proRegenCooldownHours, 12);
      expect(cfg.maxRegensPerPeriod, 4);
      expect(cfg.costForPeriod(WristRecapEnums.monthly), 2);
      expect(cfg.costForPeriod(WristRecapEnums.annually), 3);
      expect(cfg.minWearsForPeriod(WristRecapEnums.monthly), 5);
      expect(cfg.minWearsForPeriod(WristRecapEnums.annually), 15);
    });

    test('falls back safely on malformed, empty, or out-of-range values', () {
      expect(AiRecapConfig.fromJsonString(null), AiRecapConfig.defaults);
      expect(AiRecapConfig.fromJsonString(''), AiRecapConfig.defaults);
      expect(AiRecapConfig.fromJsonString('{not valid'), AiRecapConfig.defaults);
      expect(AiRecapConfig.fromJsonString('[1,2,3]'), AiRecapConfig.defaults);

      final invalidBounds = AiRecapConfig.fromJsonString(
        '{"enabled":"true","monthly_cost":-1,"annual_cost":0,"min_wears_monthly":0,"min_wears_annual":-5,"pro_regen_cooldown_hours":-2,"max_regens_per_period":0}',
      );
      expect(invalidBounds.enabled, isTrue);
      expect(invalidBounds.monthlyCost, 1); // negative falls back to default 1
      expect(invalidBounds.annualCost, 0); // 0 is allowed (free promo)
      expect(invalidBounds.minWearsMonthly, 3); // min 1
      expect(invalidBounds.minWearsAnnual, 10); // min 1
      expect(invalidBounds.proRegenCooldownHours, 24); // negative falls back
      expect(invalidBounds.maxRegensPerPeriod, 3); // min 1
    });
  });

  group('WristCheckController & AiCreditController AI Recap gating', () {
    test('resolves availability flags and period credit costs cleanly', () async {
      final wc = Get.put(WristCheckController());
      await wc.refreshAiSearchConfig(enabledOverride: false);
      await wc.refreshAiRecapConfig(
        jsonOverride:
            '{"enabled":true,"monthly_cost":1,"annual_cost":2,"min_wears_monthly":3,"min_wears_annual":10}',
      );

      expect(wc.isAiWatchSearchAvailable, isFalse);
      expect(wc.isAiRecapInsightsAvailable, isTrue);
      expect(wc.isAnyAiFeatureAvailable, isTrue);

      final credit = Get.put(AiCreditController());
      wc.isAppPro(false);
      expect(credit.getRecapCost(WristRecapEnums.monthly), 1);
      expect(credit.getRecapCost(WristRecapEnums.annually), 2);

      wc.isAppPro(true);
      expect(credit.getRecapCost(WristRecapEnums.monthly), 0);
      expect(credit.getRecapCost(WristRecapEnums.annually), 0);

      // Compile-time kill switch overrides remote config
      WristCheckConfig.enableAiRecapInsights = false;
      expect(wc.isAiRecapInsightsAvailable, isFalse);
      expect(wc.isAnyAiFeatureAvailable, isFalse);
    });
  });

  group('WatchHomeDrawer wallet visibility with AI Recap', () {
    testWidgets(
        'shows AI Credit Wallet when AI Search is off but AI Recap is enabled',
        (tester) async {
      final wc = Get.put(WristCheckController());
      await wc.refreshAiSearchConfig(enabledOverride: false);
      await wc.refreshAiRecapConfig(jsonOverride: '{"enabled":true}');
      wc.isAppPro(false);

      final credit = Get.put(AiCreditController());
      credit.applyServerBalance(3);

      await tester.pumpWidget(
        wrapWithApp(
          Scaffold(
            body: WatchHomeDrawer(skipWalletBackendInit: true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('AI Credit Wallet'), findsOneWidget);
      expect(find.text('3 / 10 Credits'), findsOneWidget);
    });

    testWidgets(
        'hides AI Credit Wallet when both AI Search and AI Recap are disabled',
        (tester) async {
      final wc = Get.put(WristCheckController());
      await wc.refreshAiSearchConfig(enabledOverride: false);
      await wc.refreshAiRecapConfig(jsonOverride: '{"enabled":false}');
      wc.isAppPro(false);

      Get.put(AiCreditController());

      await tester.pumpWidget(
        wrapWithApp(
          Scaffold(
            body: WatchHomeDrawer(skipWalletBackendInit: true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('AI Credit Wallet'), findsNothing);
    });
  });
}
