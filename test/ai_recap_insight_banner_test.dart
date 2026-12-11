import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wristcheck/controllers/ai_credit_controller.dart';
import 'package:wristcheck/controllers/ai_recap_insight_controller.dart';
import 'package:wristcheck/controllers/language_controller.dart';
import 'package:wristcheck/controllers/wristcheck_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/ai_recap_config.dart';
import 'package:wristcheck/model/ai_recap_insight.dart';
import 'package:wristcheck/model/enums/watch_status_enum.dart';
import 'package:wristcheck/model/enums/wrist_recap_enums.dart';
import 'package:wristcheck/model/watches.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';
import 'package:wristcheck/services/ai_recap_cache_store.dart';
import 'package:wristcheck/services/ai_recap_insight_service.dart';
import 'package:wristcheck/ui/wrist_recap/wrist_recap_home.dart';
import 'package:wristcheck/ui/wrist_recap/wrist_recap_segments/ai_recap_insight_card.dart';

Watches _makeWatch({
  required String manufacturer,
  required String model,
  required List<DateTime> wears,
  String? status,
}) {
  final w = Watches()
    ..manufacturer = manufacturer
    ..model = model
    ..status = status ?? WatchStatusEnum.inCollection.toDbString()
    ..favourite = false
    ..serviceInterval = 5
    ..wearList = wears;
  return w;
}

Map<String, dynamic> _fakeEdgeSuccessResponse({
  required String inputHash,
  String headline = 'November belonged to your diver',
  String summary = 'You kept a tight rotation anchored by your Tudor.',
  List<String> highlights = const [
    'Tudor Black Bay 58 led with 60% of wrist time.',
    'Longest streak hit 4 days in a row.',
  ],
  String? unwornSpotlight = 'Your Seiko Alpinist sat quietly in the box.',
  String? rotationTip = 'Try giving the Alpinist a weekend outing next month.',
  int remainingCredits = 4,
  int regenCount = 0,
}) {
  return {
    'cacheHit': false,
    'dataChanged': false,
    'costCharged': 1,
    'remainingCredits': remainingCredits,
    'regenCount': regenCount,
    'model': 'gemini-3.5-flash-lite',
    'generatedAt': '2026-12-01T10:00:00.000Z',
    'inputHash': inputHash,
    'insight': {
      'headline': headline,
      'summary': summary,
      'highlights': highlights,
      'unwornSpotlight': unwornSpotlight,
      'rotationTip': rotationTip,
    },
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('en');
  });

  setUp(() async {
    Get.reset();
    SharedPreferences.setMockInitialValues({
      'appPurchased': false,
      'locale': 'en_US',
    });
    await WristCheckPreferences.init();
    Get.put(LanguageController());
  });

  Future<void> pumpBanner(
    WidgetTester tester, {
    required AiRecapInsightController controller,
    required AiCreditController creditController,
    WristRecapEnums periodType = WristRecapEnums.monthly,
    int month = 11,
    int year = 2026,
    String periodHeaderText = 'November 2026',
    List<String>? loggedEvents,
    VoidCallback? onUpgradeToPro,
    Future<bool> Function()? watchAdHandler,
  }) async {
    await tester.pumpWidget(
      GetMaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(
          body: SingleChildScrollView(
            child: AiRecapInsightCard(
              periodType: periodType,
              month: month,
              year: year,
              periodHeaderText: periodHeaderText,
              controller: controller,
              creditController: creditController,
              skipCreditRefresh: true,
              onUpgradeToPro: onUpgradeToPro ?? () {},
              watchAdHandler: watchAdHandler,
              onAnalyticsEvent: loggedEvents == null
                  ? null
                  : (name, params) async {
                      loggedEvents.add(name);
                    },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('AiRecapInsightCard states & interactions', () {
    testWidgets(
      'hides banner on unsupported periods (last30days) or when feature disabled',
      (tester) async {
        final wc = Get.put(WristCheckController());
        wc.aiRecapConfig.value = const AiRecapConfig(enabled: true);
        final creditController = Get.put(AiCreditController());
        final service = AiRecapInsightService(
          cacheStore: AiRecapCacheStore(storage: InMemoryAiRecapStorage()),
          currentUserProvider: () =>
              const AiRecapUserIdentity(userId: null, isAnonymous: true),
          connectivityChecker: () async => true,
        );
        final controller = AiRecapInsightController(service: service);

        final watch = _makeWatch(
          manufacturer: 'Omega',
          model: 'Speedmaster',
          wears: List.generate(8, (i) => DateTime(2026, 11, i + 1)),
        );

        await controller.syncForPeriod(
          allWatches: [watch],
          periodType: WristRecapEnums.last30days,
          month: 11,
          year: 2026,
          locale: 'en',
          nowOverride: DateTime(2026, 12, 1),
        );

        await pumpBanner(
          tester,
          controller: controller,
          creditController: creditController,
          periodType: WristRecapEnums.last30days,
        );

        expect(find.byType(WristReasonTitle), findsNothing);

        // Also hidden when disabled via Remote Config
        wc.aiRecapConfig.value = const AiRecapConfig(enabled: false);
        await controller.syncForPeriod(
          allWatches: [watch],
          periodType: WristRecapEnums.monthly,
          month: 11,
          year: 2026,
          locale: 'en',
          nowOverride: DateTime(2026, 12, 1),
        );
        await tester.pumpAndSettle();
        expect(find.byType(WristReasonTitle), findsNothing);
      },
    );

    testWidgets(
      'shows in-progress period teaser and below-min-wears teaser with analytics',
      (tester) async {
        final wc = Get.put(WristCheckController());
        wc.aiRecapConfig.value =
            const AiRecapConfig(enabled: true, minWearsMonthly: 5);
        final creditController = Get.put(AiCreditController());
        final service = AiRecapInsightService(
          cacheStore: AiRecapCacheStore(storage: InMemoryAiRecapStorage()),
          currentUserProvider: () =>
              const AiRecapUserIdentity(userId: null, isAnonymous: true),
          connectivityChecker: () async => true,
        );
        final controller = AiRecapInsightController(service: service);
        final events = <String>[];

        final watch = _makeWatch(
          manufacturer: 'Tudor',
          model: 'Black Bay 58',
          wears: [DateTime(2026, 11, 2), DateTime(2026, 11, 5)],
        );

        // 1. In-progress month (Nov 15 -> unlocks Nov 30)
        await controller.syncForPeriod(
          allWatches: [watch],
          periodType: WristRecapEnums.monthly,
          month: 11,
          year: 2026,
          locale: 'en',
          nowOverride: DateTime(2026, 11, 15),
        );

        await pumpBanner(
          tester,
          controller: controller,
          creditController: creditController,
          loggedEvents: events,
        );

        expect(
          find.textContaining('Your November AI Recap unlocks on'),
          findsOneWidget,
        );
        expect(events, contains('ai_recap_teaser_shown'));

        // 2. Completed month but only 2/5 wears
        await controller.syncForPeriod(
          allWatches: [watch],
          periodType: WristRecapEnums.monthly,
          month: 11,
          year: 2026,
          locale: 'en',
          nowOverride: DateTime(2026, 12, 1),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Log at least 5 wears to unlock your AI Recap (2/5 tracked)',
          ),
          findsOneWidget,
        );
        expect(find.byType(LinearProgressIndicator), findsOneWidget);
      },
    );

    testWidgets(
      'Pro user generates insight, renders sections, and copies plain text',
      (tester) async {
        final wc = Get.put(WristCheckController());
        wc.isAppPro(true);
        wc.aiRecapConfig.value =
            const AiRecapConfig(enabled: true, minWearsMonthly: 5);
        final creditController = Get.put(AiCreditController());
        final completer = Completer<Map<String, dynamic>>();
        String? capturedClipboardText;

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final args = call.arguments as Map<dynamic, dynamic>;
            capturedClipboardText = args['text'] as String?;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final service = AiRecapInsightService(
          cacheStore: AiRecapCacheStore(storage: InMemoryAiRecapStorage()),
          currentUserProvider: () =>
              const AiRecapUserIdentity(userId: 'pro-1', isAnonymous: false),
          ensureAuthSession: () async =>
              const AiRecapUserIdentity(userId: 'pro-1', isAnonymous: false),
          connectivityChecker: () async => true,
          remoteCacheFetcher: ({
            required userId,
            required periodType,
            required periodKey,
            required locale,
          }) async =>
              null,
          edgeInvoker: ({required body}) => completer.future,
          rcAppUserIdProvider: () async => 'rc-pro-1',
        );
        final controller = AiRecapInsightController(service: service);
        final events = <String>[];

        final watch = _makeWatch(
          manufacturer: 'Tudor',
          model: 'Black Bay 58',
          wears: List.generate(6, (i) => DateTime(2026, 11, i + 1)),
        );

        await controller.syncForPeriod(
          allWatches: [watch],
          periodType: WristRecapEnums.monthly,
          month: 11,
          year: 2026,
          locale: 'en',
          nowOverride: DateTime(2026, 12, 1),
        );

        await pumpBanner(
          tester,
          controller: controller,
          creditController: creditController,
          loggedEvents: events,
        );

        final semantics = tester.ensureSemantics();
        await tester.pump();
        final titleWidget =
            tester.widget<WristReasonTitle>(find.byType(WristReasonTitle));
        expect(titleWidget.brandTitle, 'Wrist Reason');
        expect(titleWidget.suffix, 'Insights');
        expect(find.bySemanticsLabel('Wrist Reason Insights'), findsOneWidget);
        semantics.dispose();

        final richText = tester.widget<RichText>(
          find.descendant(
            of: find.byType(WristReasonTitle),
            matching: find.byType(RichText),
          ),
        );
        final rootSpan = richText.text as TextSpan;
        final innerSpan = (rootSpan.children != null &&
                rootSpan.children!.length == 1 &&
                rootSpan.children!.first is TextSpan)
            ? rootSpan.children!.first as TextSpan
            : rootSpan;
        final brandSpan = innerSpan.children![0] as TextSpan;
        final suffixSpan = innerSpan.children![2] as TextSpan;
        expect(brandSpan.text, 'Wrist Reason');
        expect(brandSpan.style?.fontFamily, 'RobotoSlab');
        expect(brandSpan.style?.fontWeight, FontWeight.w700);
        expect(brandSpan.style?.letterSpacing, lessThan(0));
        expect(suffixSpan.text, 'Insights');
        expect(suffixSpan.style?.fontFamily, 'Roboto');
        expect(suffixSpan.style?.fontWeight, FontWeight.w400);
        expect(
          suffixSpan.style!.fontSize!,
          closeTo(brandSpan.style!.fontSize! * 0.80, 0.01),
        );

        expect(find.text('Pro · Unlimited'), findsOneWidget);
        expect(find.text('Generate AI Recap'), findsOneWidget);

        // Tap generate -> loading state
        await tester.tap(find.text('Generate AI Recap'));
        await tester.pump();
        expect(find.text('Analysing your wrist time...'), findsOneWidget);

        // Resolve response -> rendered insight
        completer.complete(
          _fakeEdgeSuccessResponse(
            inputHash: controller.currentPayload.value!.inputHash,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('November belonged to your diver'), findsOneWidget);
        expect(
          find.text('You kept a tight rotation anchored by your Tudor.'),
          findsOneWidget,
        );
        expect(
          find.text('Tudor Black Bay 58 led with 60% of wrist time.'),
          findsOneWidget,
        );
        expect(find.text('Unworn Spotlight'), findsOneWidget);
        expect(
          find.text('Your Seiko Alpinist sat quietly in the box.'),
          findsOneWidget,
        );
        expect(events, containsAll(['ai_recap_generate_tapped', 'ai_recap_generated']));

        // Copy button copies plain text & logs analytics
        await tester.tap(find.byTooltip('Copy summary'));
        await tester.pumpAndSettle();

        expect(capturedClipboardText, contains('November 2026'));
        expect(capturedClipboardText, contains('November belonged to your diver'));
        expect(find.text('AI Recap copied to clipboard.'), findsOneWidget);
        expect(events, contains('ai_recap_copied'));
      },
    );

    testWidgets(
      'Non-Pro with 0 credits opens shared Insufficient Credits dialog without Enter Manually',
      (tester) async {
        final wc = Get.put(WristCheckController());
        wc.isAppPro(false);
        wc.aiRecapConfig.value = const AiRecapConfig(
          enabled: true,
          minWearsMonthly: 5,
          monthlyCost: 1,
        );
        final creditController = Get.put(AiCreditController());
        creditController.balance(0);

        final service = AiRecapInsightService(
          cacheStore: AiRecapCacheStore(storage: InMemoryAiRecapStorage()),
          currentUserProvider: () =>
              const AiRecapUserIdentity(userId: null, isAnonymous: true),
          connectivityChecker: () async => true,
        );
        final controller = AiRecapInsightController(service: service);

        final watch = _makeWatch(
          manufacturer: 'Seiko',
          model: 'SPB143',
          wears: List.generate(6, (i) => DateTime(2026, 11, i + 1)),
        );

        await controller.syncForPeriod(
          allWatches: [watch],
          periodType: WristRecapEnums.monthly,
          month: 11,
          year: 2026,
          locale: 'en',
          nowOverride: DateTime(2026, 12, 1),
        );

        await pumpBanner(
          tester,
          controller: controller,
          creditController: creditController,
        );

        expect(find.text('0 / 10 credits'), findsOneWidget);
        expect(find.text('Why credits?'), findsOneWidget);
        expect(find.text('Generate AI Recap (1 credit)'), findsOneWidget);

        await tester.tap(find.text('Generate AI Recap (1 credit)'));
        await tester.pumpAndSettle();

        expect(find.text('More Credits Needed'), findsOneWidget);
        expect(find.text('Upgrade to Pro'), findsOneWidget);
        expect(find.textContaining('Watch Ad'), findsOneWidget);
        // Must NOT show Watch Search's "Enter Manually" button
        expect(find.text('Enter Manually'), findsNothing);
      },
    );

    testWidgets(
      'shows muted offline hint when uncached and offline, but displays cached insight offline',
      (tester) async {
        final wc = Get.put(WristCheckController());
        wc.isAppPro(true);
        wc.aiRecapConfig.value =
            const AiRecapConfig(enabled: true, minWearsMonthly: 5);
        final creditController = Get.put(AiCreditController());
        final storage = InMemoryAiRecapStorage();
        final cacheStore = AiRecapCacheStore(storage: storage);

        final service = AiRecapInsightService(
          cacheStore: cacheStore,
          currentUserProvider: () =>
              const AiRecapUserIdentity(userId: null, isAnonymous: true),
          connectivityChecker: () async => false,
        );
        final controller = AiRecapInsightController(service: service);

        final watch = _makeWatch(
          manufacturer: 'Tudor',
          model: 'Pelagos 39',
          wears: List.generate(6, (i) => DateTime(2026, 11, i + 1)),
        );

        // 1. Offline + uncached -> muted offline hint, no Generate button
        await controller.syncForPeriod(
          allWatches: [watch],
          periodType: WristRecapEnums.monthly,
          month: 11,
          year: 2026,
          locale: 'en',
          nowOverride: DateTime(2026, 12, 1),
        );

        await pumpBanner(
          tester,
          controller: controller,
          creditController: creditController,
        );

        expect(
          find.text('Connect to the internet to generate your AI Recap.'),
          findsOneWidget,
        );
        expect(find.text('Generate AI Recap'), findsNothing);

        // 2. Write local cache and resync offline -> renders cached insight seamlessly
        await cacheStore.write(
          userId: null,
          isAnonymous: true,
          insight: AiRecapInsight(
            periodType: WristRecapEnums.monthly,
            periodKey: '2026-11',
            locale: 'en',
            inputHash: controller.currentPayload.value!.inputHash,
            headline: 'Offline cached summary works',
            summary: 'Rendered straight from local Hive cache.',
            highlights: const ['Zero network needed.'],
            generatedAt: DateTime.utc(2026, 12, 1),
          ),
        );

        await controller.syncForPeriod(
          allWatches: [watch],
          periodType: WristRecapEnums.monthly,
          month: 11,
          year: 2026,
          locale: 'en',
          nowOverride: DateTime(2026, 12, 1),
        );
        await tester.pumpAndSettle();

        expect(find.text('Offline cached summary works'), findsOneWidget);
        expect(
          find.text('Connect to the internet to generate your AI Recap.'),
          findsNothing,
        );
      },
    );

    testWidgets(
      'displays data-changed strip, confirms refresh, and surfaces cooldown snackbar',
      (tester) async {
        final wc = Get.put(WristCheckController());
        wc.isAppPro(false);
        wc.aiRecapConfig.value = const AiRecapConfig(
          enabled: true,
          minWearsMonthly: 5,
          monthlyCost: 1,
          maxRegensPerPeriod: 3,
        );
        final creditController = Get.put(AiCreditController());
        creditController.balance(5);

        final storage = InMemoryAiRecapStorage();
        final cacheStore = AiRecapCacheStore(storage: storage);
        await cacheStore.write(
          userId: 'user-1',
          isAnonymous: false,
          insight: AiRecapInsight(
            periodType: WristRecapEnums.monthly,
            periodKey: '2026-11',
            locale: 'en',
            inputHash: 'stale-hash-from-earlier',
            headline: 'Old November summary',
            summary: 'Generated before new wears were logged.',
            highlights: const ['5 wears logged.'],
            generatedAt: DateTime.utc(2026, 12, 1),
            regenCount: 0,
          ),
        );

        final service = AiRecapInsightService(
          cacheStore: cacheStore,
          currentUserProvider: () =>
              const AiRecapUserIdentity(userId: 'user-1', isAnonymous: false),
          ensureAuthSession: () async =>
              const AiRecapUserIdentity(userId: 'user-1', isAnonymous: false),
          connectivityChecker: () async => true,
          edgeInvoker: ({required body}) async {
            expect(body['forceRefresh'], isTrue);
            throw const AiRecapRegenCooldownException(retryAfterSeconds: 7200);
          },
          rcAppUserIdProvider: () async => null,
        );
        final controller = AiRecapInsightController(service: service);

        final watch = _makeWatch(
          manufacturer: 'Grand Seiko',
          model: 'SBGA211',
          wears: List.generate(7, (i) => DateTime(2026, 11, i + 1)),
        );

        await controller.syncForPeriod(
          allWatches: [watch],
          periodType: WristRecapEnums.monthly,
          month: 11,
          year: 2026,
          locale: 'en',
          nowOverride: DateTime(2026, 12, 1),
        );

        await pumpBanner(
          tester,
          controller: controller,
          creditController: creditController,
        );

        expect(find.text('Old November summary'), findsOneWidget);
        expect(
          find.text(
            'Your wear data has changed since this summary was generated.',
          ),
          findsOneWidget,
        );
        expect(find.text('Refresh'), findsOneWidget);

        await tester.tap(find.text('Refresh'));
        await tester.pumpAndSettle();

        expect(find.text('Refresh AI Recap?'), findsOneWidget);
        expect(
          find.textContaining('will use 1 AI credit'),
          findsOneWidget,
        );

        await tester.tap(find.text('Refresh Summary'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('wait about 2 hours before refreshing again'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'ResponsiveWristRecapBody renders aiInsightBanner full-width above carousel and 2-column grid',
      (tester) async {
        tester.view.physicalSize = const Size(1000, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          GetMaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: ResponsiveWristRecapBody(
                aiInsightBanner:
                    Container(key: const Key('ai_banner'), height: 140),
                watchesWornCarousel:
                    Container(key: const Key('carousel'), height: 200),
                cards: [
                  Container(key: const Key('card1'), height: 150),
                  Container(key: const Key('card2'), height: 150),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final banner = tester.getRect(find.byKey(const Key('ai_banner')));
        final carousel = tester.getRect(find.byKey(const Key('carousel')));
        final c1 = tester.getRect(find.byKey(const Key('card1')));
        final c2 = tester.getRect(find.byKey(const Key('card2')));

        expect(banner.width, 1000.0);
        expect(banner.bottom, lessThanOrEqualTo(carousel.top));
        expect(carousel.bottom, lessThanOrEqualTo(c1.top));
        expect(c1.top, c2.top);
      },
    );
  });
}
