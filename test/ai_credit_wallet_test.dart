import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wristcheck/config.dart';
import 'package:wristcheck/controllers/ai_credit_controller.dart';
import 'package:wristcheck/controllers/wristcheck_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';
import 'package:wristcheck/ui/search/ai_credit_wallet_page.dart';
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
    WristCheckConfig.useAnimations = false;
  });

  Widget wrapWithApp(Widget child) {
    return GetMaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    );
  }

  group('WatchHomeDrawer AI Credit Wallet tile', () {
    testWidgets(
        'shows balance near top for non-Pro users when AI search is enabled and opens Wallet on tap',
        (tester) async {
      final wc = Get.put(WristCheckController());
      await wc.refreshAiSearchConfig(
        enabledOverride: true,
        creditsPerAdOverride: 1,
        maxCreditBankOverride: 10,
      );
      wc.isAppPro(false);

      final credit = Get.put(AiCreditController());
      credit.applyServerBalance(4);

      await tester.pumpWidget(
        wrapWithApp(
          Scaffold(
            body: WatchHomeDrawer(skipWalletBackendInit: true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final walletFinder = find.text('AI Credit Wallet');
      final settingsFinder = find.text('Settings');
      expect(walletFinder, findsOneWidget);
      expect(find.text('4 / 10 Credits'), findsOneWidget);

      // Wallet appears above Settings (towards the top of the drawer)
      expect(
        tester.getTopLeft(walletFinder).dy,
        lessThan(tester.getTopLeft(settingsFinder).dy),
      );

      await tester.tap(walletFinder);
      await tester.pumpAndSettle();

      expect(find.byType(AiCreditWalletPage), findsOneWidget);
      expect(find.text('Earn Credits Anytime'), findsOneWidget);
    });

    testWidgets('hides AI Credit Wallet tile for WristTrack Pro users',
        (tester) async {
      final wc = Get.put(WristCheckController());
      await wc.refreshAiSearchConfig(enabledOverride: true);
      wc.isAppPro(true);

      final credit = Get.put(AiCreditController());
      credit.applyServerBalance(4);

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

    testWidgets('hides AI Credit Wallet tile when AI search is disabled',
        (tester) async {
      final wc = Get.put(WristCheckController());
      await wc.refreshAiSearchConfig(enabledOverride: false);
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

  group('AiCreditWalletPage', () {
    testWidgets(
        'displays balance, Watch Ad button, sign-in prompt when guest, and AI feature info',
        (tester) async {
      final wc = Get.put(WristCheckController());
      await wc.refreshAiSearchConfig(
        enabledOverride: true,
        creditsPerAdOverride: 1,
        maxCreditBankOverride: 10,
      );
      wc.isAppPro(false);

      final credit = Get.put(AiCreditController());
      credit.applyServerBalance(3);

      bool watchedAd = false;
      bool openedSignIn = false;
      bool openedPro = false;

      await tester.pumpWidget(
        wrapWithApp(
          AiCreditWalletPage(
            skipBackendInit: true,
            isSignedInOverride: false,
            onWatchAd: () async {
              watchedAd = true;
              credit.applyServerBalance(4);
              return true;
            },
            onOpenSignIn: () async {
              openedSignIn = true;
            },
            onUpgradeToPro: () {
              openedPro = true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('AI Credit Wallet'), findsOneWidget);
      expect(find.text('3 / 10 Credits'), findsOneWidget);
      expect(find.text('Watch Ad (+1)'), findsOneWidget);
      expect(find.text('Upgrade to Pro'), findsOneWidget);
      expect(find.text('Earn Credits Anytime'), findsOneWidget);
      expect(find.text('Follows You Between Devices'), findsOneWidget);
      expect(
        find.text(
          'Sign in to a WristTrack account so your AI credits follow you between devices.',
        ),
        findsOneWidget,
      );
      expect(find.text('Sign In / Account'), findsOneWidget);
      expect(find.text('Use Across AI Features'), findsOneWidget);
      expect(
        find.text(
          'Redeem your credits for any AI-powered feature in WristTrack, such as identifying a watch by image search or getting insights into your data',
        ),
        findsOneWidget,
      );
      expect(find.text('Why credits?'), findsOneWidget);

      await tester.tap(find.text('Why credits?'));
      await tester.pumpAndSettle();
      expect(find.text('Why WristTrack Uses AI Credits'), findsOneWidget);
      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();
      expect(find.text('Why WristTrack Uses AI Credits'), findsNothing);

      await tester.tap(find.text('Watch Ad (+1)'));
      await tester.pumpAndSettle();
      expect(watchedAd, isTrue);
      expect(find.text('4 / 10 Credits'), findsOneWidget);

      await tester.ensureVisible(find.text('Sign In / Account'));
      await tester.tap(find.text('Sign In / Account'));
      await tester.pumpAndSettle();
      expect(openedSignIn, isTrue);

      await tester.ensureVisible(find.text('Upgrade to Pro'));
      await tester.tap(find.text('Upgrade to Pro'));
      await tester.pumpAndSettle();
      expect(openedPro, isTrue);
    });

    testWidgets('shows signed-in sync copy and bank-full state',
        (tester) async {
      final wc = Get.put(WristCheckController());
      await wc.refreshAiSearchConfig(
        enabledOverride: true,
        creditsPerAdOverride: 1,
        maxCreditBankOverride: 10,
      );
      wc.isAppPro(false);

      final credit = Get.put(AiCreditController());
      credit.applyServerBalance(10);

      await tester.pumpWidget(
        wrapWithApp(
          const AiCreditWalletPage(
            skipBackendInit: true,
            isSignedInOverride: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('10 / 10 Credits'), findsOneWidget);
      expect(find.text('Bank Full'), findsOneWidget);
      expect(find.text('Watch Ad (+1)'), findsNothing);
      expect(
        find.text(
          "You're signed in — your credit balance is linked to your WristTrack account and follows you across devices.",
        ),
        findsOneWidget,
      );
      expect(find.text('Sign In / Account'), findsNothing);
    });
  });
}
