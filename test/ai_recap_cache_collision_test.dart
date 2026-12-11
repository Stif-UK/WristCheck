import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wristcheck/config.dart';
import 'package:wristcheck/controllers/ai_recap_insight_controller.dart';
import 'package:wristcheck/controllers/wristcheck_controller.dart';
import 'package:wristcheck/model/ai_recap_insight.dart';
import 'package:wristcheck/model/enums/wrist_recap_enums.dart';
import 'package:wristcheck/model/watches.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';
import 'package:wristcheck/services/ai_recap_cache_store.dart';
import 'package:wristcheck/services/ai_recap_insight_service.dart';
import 'package:wristcheck/util/recap_insight_payload_builder.dart';

AiRecapInsight _makeInsight({
  required String headline,
  required String inputHash,
  String periodKey = '2026-11',
  WristRecapEnums periodType = WristRecapEnums.monthly,
  String locale = 'en',
  int regenCount = 0,
}) {
  return AiRecapInsight(
    headline: headline,
    summary: 'Summary for $headline',
    highlights: const ['Highlight 1', 'Highlight 2'],
    unwornSpotlight: 'Spotlight',
    rotationTip: 'Try something new next month!',
    periodType: periodType,
    periodKey: periodKey,
    locale: locale,
    inputHash: inputHash,
    generatedAt: DateTime.utc(2026, 12, 1, 10, 0),
    regenCount: regenCount,
    model: 'gemini-3.5-flash-lite',
  );
}

Watches _makeSampleWatch(List<DateTime> wears) {
  return Watches()
    ..manufacturer = 'Tudor'
    ..model = 'Black Bay 58'
    ..status = 'In Collection'
    ..favourite = true
    ..serviceInterval = 5
    ..wearList = wears;
}

void main() {
  setUp(() async {
    Get.reset();
    SharedPreferences.setMockInitialValues({
      'appPurchased': false,
      'locale': 'en_US',
    });
    await WristCheckPreferences.init();
    WristCheckConfig.enableAiRecapInsights = true;
  });

  group('AiRecapCacheStore collision safety & sign-out hygiene', () {
    test('namespaces signed-in accounts separately and preserves anon cache on sign-out', () async {
      final store = AiRecapCacheStore(storage: InMemoryAiRecapStorage());

      final insightUserA = _makeInsight(headline: 'User A Recap', inputHash: 'aaaa' * 16);
      final insightUserB = _makeInsight(headline: 'User B Recap', inputHash: 'bbbb' * 16);
      final insightAnon = _makeInsight(headline: 'Anon Recap', inputHash: 'cccc' * 16);

      await store.write(userId: 'user-a', isAnonymous: false, insight: insightUserA);
      await store.write(userId: 'user-b', isAnonymous: false, insight: insightUserB);
      await store.write(userId: 'anon-1', isAnonymous: true, insight: insightAnon);

      final readA = await store.read(
        userId: 'user-a',
        isAnonymous: false,
        periodType: WristRecapEnums.monthly,
        periodKey: '2026-11',
        locale: 'en',
      );
      final readB = await store.read(
        userId: 'user-b',
        isAnonymous: false,
        periodType: WristRecapEnums.monthly,
        periodKey: '2026-11',
        locale: 'en',
      );
      expect(readA?.headline, 'User A Recap');
      expect(readB?.headline, 'User B Recap');

      // Explicit sign-out clears user:* entries only
      await store.clearSignedInEntries();

      expect(
        await store.read(
          userId: 'user-a',
          isAnonymous: false,
          periodType: WristRecapEnums.monthly,
          periodKey: '2026-11',
          locale: 'en',
        ),
        isNull,
      );
      expect(
        await store.read(
          userId: 'anon-1',
          isAnonymous: true,
          periodType: WristRecapEnums.monthly,
          periodKey: '2026-11',
          locale: 'en',
        ),
        isNotNull,
      );
    });
  });

  group('AiRecapInsightService hydration & anon-to-account transitions', () {
    test('Device B hydrates signed-in cache from server once and avoids repeat remote reads', () async {
      final store = AiRecapCacheStore(storage: InMemoryAiRecapStorage());
      int remoteFetchCalls = 0;

      final payload = RecapInsightPayloadBuilder.build(
        allWatches: [
          _makeSampleWatch([
            DateTime(2026, 11, 1),
            DateTime(2026, 11, 2),
            DateTime(2026, 11, 3),
          ]),
        ],
        periodType: WristRecapEnums.monthly,
        month: 11,
        year: 2026,
      );

      final serverInsight = _makeInsight(
        headline: 'Synced from Device A',
        inputHash: payload.inputHash,
      );

      final service = AiRecapInsightService(
        cacheStore: store,
        currentUserProvider: () =>
            const AiRecapUserIdentity(userId: 'user-1', isAnonymous: false),
        connectivityChecker: () async => true,
        remoteCacheFetcher: ({
          required userId,
          required periodType,
          required periodKey,
          required locale,
        }) async {
          remoteFetchCalls++;
          return serverInsight;
        },
      );

      final first = await service.loadCachedInsight(payload: payload);
      expect(first.hasInsight, isTrue);
      expect(first.fromRemote, isTrue);
      expect(first.isDataChanged, isFalse);
      expect(first.insight?.headline, 'Synced from Device A');
      expect(remoteFetchCalls, 1);

      // Second read hits local cache with 0 remote calls
      final second = await service.loadCachedInsight(payload: payload);
      expect(second.hasInsight, isTrue);
      expect(second.fromRemote, isFalse);
      expect(remoteFetchCalls, 1);
    });

    test('falls back to matching-hash anonymous local entry after sign-in, but rejects mismatched hashes', () async {
      final store = AiRecapCacheStore(storage: InMemoryAiRecapStorage());

      final payloadOriginal = RecapInsightPayloadBuilder.build(
        allWatches: [
          _makeSampleWatch([
            DateTime(2026, 11, 1),
            DateTime(2026, 11, 2),
            DateTime(2026, 11, 3),
          ]),
        ],
        periodType: WristRecapEnums.monthly,
        month: 11,
        year: 2026,
      );

      // Generated anonymously before sign-in
      await store.write(
        userId: 'anon-device-a',
        isAnonymous: true,
        insight: _makeInsight(
          headline: 'Generated Before Login',
          inputHash: payloadOriginal.inputHash,
        ),
      );

      // Now signed into full account with no server row yet
      final service = AiRecapInsightService(
        cacheStore: store,
        currentUserProvider: () =>
            const AiRecapUserIdentity(userId: 'signed-in-1', isAnonymous: false),
        connectivityChecker: () async => true,
        remoteCacheFetcher: ({
          required userId,
          required periodType,
          required periodKey,
          required locale,
        }) async =>
            null,
      );

      // Matching data -> preserves anonymous insight without collision
      final matching = await service.loadCachedInsight(payload: payloadOriginal);
      expect(matching.hasInsight, isTrue);
      expect(matching.insight?.headline, 'Generated Before Login');
      expect(matching.isDataChanged, isFalse);

      // Different synced watch data -> does NOT collide with old anonymous entry
      final payloadChanged = RecapInsightPayloadBuilder.build(
        allWatches: [
          _makeSampleWatch([
            DateTime(2026, 11, 1),
            DateTime(2026, 11, 2),
            DateTime(2026, 11, 3),
            DateTime(2026, 11, 10),
          ]),
        ],
        periodType: WristRecapEnums.monthly,
        month: 11,
        year: 2026,
      );
      final mismatched = await service.loadCachedInsight(payload: payloadChanged);
      expect(mismatched.hasInsight, isFalse);
    });
  });

  group('AiRecapInsightController state transitions & race safety', () {
    test('detects dataChanged, refreshes cleanly, and ignores stale in-flight period loads', () async {
      final wc = Get.put(WristCheckController());
      await wc.refreshAiRecapConfig(
        jsonOverride: '{"enabled":true,"min_wears_monthly":3}',
      );

      final store = AiRecapCacheStore(storage: InMemoryAiRecapStorage());
      final watch = _makeSampleWatch([
        DateTime(2026, 10, 1),
        DateTime(2026, 10, 2),
        DateTime(2026, 10, 3),
        DateTime(2026, 11, 1),
        DateTime(2026, 11, 2),
        DateTime(2026, 11, 3),
      ]);

      final novPayloadBefore = RecapInsightPayloadBuilder.build(
        allWatches: [watch],
        periodType: WristRecapEnums.monthly,
        month: 11,
        year: 2026,
      );

      // Seed cached insight for original Nov data
      await store.write(
        userId: 'user-1',
        isAnonymous: false,
        insight: _makeInsight(
          headline: 'Original Nov Recap',
          inputHash: novPayloadBefore.inputHash,
        ),
      );

      // Add a back-logged wear to Nov -> triggers stale detection
      watch.wearList.add(DateTime(2026, 11, 28));

      final octRemoteCompleter = Completer<AiRecapInsight?>();

      final service = AiRecapInsightService(
        cacheStore: store,
        currentUserProvider: () =>
            const AiRecapUserIdentity(userId: 'user-1', isAnonymous: false),
        ensureAuthSession: () async =>
            const AiRecapUserIdentity(userId: 'user-1', isAnonymous: false),
        connectivityChecker: () async => true,
        remoteCacheFetcher: ({
          required userId,
          required periodType,
          required periodKey,
          required locale,
        }) async {
          if (periodKey == '2026-10') {
            return octRemoteCompleter.future;
          }
          return null;
        },
        edgeInvoker: ({required body}) async {
          return {
            'insight': {
              'headline': 'Refreshed Nov Recap',
              'summary': 'Updated summary',
              'highlights': ['New wear captured!'],
            },
            'inputHash': body['inputHash'],
            'generatedAt': DateTime.utc(2026, 12, 10).toIso8601String(),
            'regenCount': 1,
            'costCharged': 0,
            'cacheHit': false,
            'dataChanged': false,
            'isPro': true,
          };
        },
      );

      final controller = AiRecapInsightController(service: service);

      // Start slow Oct load, then immediately switch to Nov before Oct completes
      final octFuture = controller.syncForPeriod(
        allWatches: [watch],
        periodType: WristRecapEnums.monthly,
        month: 10,
        year: 2026,
        locale: 'en',
        nowOverride: DateTime(2026, 12, 10),
      );

      await controller.syncForPeriod(
        allWatches: [watch],
        periodType: WristRecapEnums.monthly,
        month: 11,
        year: 2026,
        locale: 'en',
        nowOverride: DateTime(2026, 12, 10),
      );

      // Complete stale Oct response -> must NOT clobber Nov state!
      octRemoteCompleter.complete(
        _makeInsight(
          headline: 'Stale Oct Recap',
          inputHash: 'eeee' * 16,
          periodKey: '2026-10',
        ),
      );
      await octFuture;

      expect(controller.bannerState.value, AiRecapBannerState.readyDataChanged);
      expect(controller.currentInsight.value?.headline, 'Original Nov Recap');

      // Explicit refresh updates to new hash & ready state
      final res = await controller.generate(forceRefresh: true);
      expect(res, isNotNull);
      expect(controller.bannerState.value, AiRecapBannerState.ready);
      expect(controller.currentInsight.value?.headline, 'Refreshed Nov Recap');
      expect(controller.currentInsight.value?.regenCount, 1);
    });
  });
}
