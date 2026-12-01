import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wristcheck/controllers/wristcheck_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';
import 'package:wristcheck/ui/widgets/nba_notifications/wristtrack_global_banner.dart';
import 'package:wristcheck/util/global_notification_helper.dart';

typedef RecordedEvent = ({String name, Map<String, Object> parameters});

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
  });

  setUp(() async {
    Get.reset();
    SharedPreferences.setMockInitialValues({
      'appPurchased': false,
      'locale': 'en_US',
    });
    await WristCheckPreferences.init();
  });

  Widget buildTestApp(Widget child) {
    return GetMaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    );
  }

  WristCheckController seedBannerController({
    String id = 'banner_1',
    String title = 'Important Update',
    String message = 'Check out our latest post.',
    String type = 'announcement',
    String actionUrl = 'https://wristtrack.app/news',
    bool dismissible = true,
    bool showMore = false,
    String extendedMessage = '',
  }) {
    final controller = Get.put(WristCheckController());
    controller.globalBannerId(id);
    controller.globalBannerTitle(title);
    controller.globalBannerMessage(message);
    controller.globalBannerType(type);
    controller.globalBannerActionUrl(actionUrl);
    controller.globalBannerDismissible(dismissible);
    controller.globalBannerShowMore(showMore);
    controller.globalBannerExtendedMessage(extendedMessage);
    controller.globalBannerExpanded(false);
    controller.showGlobalBanner(true);
    return controller;
  }

  group('GlobalNotificationHelper.classifyActionUrl', () {
    test('classifies store review, deep links, and external URLs', () {
      expect(GlobalNotificationHelper.classifyActionUrl(''), '');
      expect(GlobalNotificationHelper.classifyActionUrl('/store'), 'store_review');
      expect(GlobalNotificationHelper.classifyActionUrl('/review'), 'store_review');
      expect(GlobalNotificationHelper.classifyActionUrl('wristcheck://store'), 'store_review');
      expect(GlobalNotificationHelper.classifyActionUrl('wristcheck://review'), 'store_review');
      expect(GlobalNotificationHelper.classifyActionUrl('/pro'), 'deep_link');
      expect(GlobalNotificationHelper.classifyActionUrl('wristcheck://stats'), 'deep_link');
      expect(GlobalNotificationHelper.classifyActionUrl('https://wristtrack.app/blog'), 'external_url');
    });
  });

  group('WristtrackGlobalBanner analytics', () {
    testWidgets('logs global_banner_shown once per banner ID across remounts', (tester) async {
      final controller = seedBannerController(
        id: 'promo_march',
        type: 'info',
        actionUrl: 'https://wristtrack.app/march',
      );
      final events = <RecordedEvent>[];

      await tester.pumpWidget(
        buildTestApp(
          WristtrackGlobalBanner(
            onAnalyticsEvent: (name, params) => events.add((name: name, parameters: params)),
            onHandleBannerTap: (_, __) {},
          ),
        ),
      );
      await tester.pump();

      expect(events, hasLength(1));
      expect(events.first.name, 'global_banner_shown');
      expect(events.first.parameters, {
        'banner_id': 'promo_march',
        'banner_type': 'info',
        'has_action_url': 'true',
        'url': 'https://wristtrack.app/march',
      });

      // Simulate tab switch remount with the same banner ID
      await tester.pumpWidget(buildTestApp(const SizedBox.shrink()));
      await tester.pumpWidget(
        buildTestApp(
          WristtrackGlobalBanner(
            onAnalyticsEvent: (name, params) => events.add((name: name, parameters: params)),
            onHandleBannerTap: (_, __) {},
          ),
        ),
      );
      await tester.pump();

      expect(events, hasLength(1));

      // New banner ID should log a new impression
      controller.globalBannerId('promo_april');
      await tester.pumpWidget(buildTestApp(const SizedBox.shrink()));
      await tester.pumpWidget(
        buildTestApp(
          WristtrackGlobalBanner(
            onAnalyticsEvent: (name, params) => events.add((name: name, parameters: params)),
            onHandleBannerTap: (_, __) {},
          ),
        ),
      );
      await tester.pump();

      expect(events, hasLength(2));
      expect(events.last.name, 'global_banner_shown');
      expect(events.last.parameters['banner_id'], 'promo_april');
    });

    testWidgets('logs global_banner_clicked and global_banner_link_clicked when tapping banner with URL', (tester) async {
      final controller = seedBannerController(
        id: 'survey_2026',
        title: 'Take our survey',
        type: 'announcement',
        actionUrl: 'https://wristtrack.app/survey',
      );
      final events = <RecordedEvent>[];
      final tappedUrls = <String>[];

      await tester.pumpWidget(
        buildTestApp(
          WristtrackGlobalBanner(
            onAnalyticsEvent: (name, params) => events.add((name: name, parameters: params)),
            onHandleBannerTap: (_, url) => tappedUrls.add(url),
          ),
        ),
      );
      await tester.pump();

      events.clear();
      await tester.tap(find.text('Take our survey'));
      await tester.pump();

      expect(tappedUrls, ['https://wristtrack.app/survey']);
      expect(controller.showGlobalBanner.value, isFalse);
      expect(events.map((e) => e.name).toList(), [
        'global_banner_clicked',
        'global_banner_link_clicked',
      ]);

      expect(events[0].parameters, {
        'banner_id': 'survey_2026',
        'banner_type': 'announcement',
        'has_action_url': 'true',
        'url': 'https://wristtrack.app/survey',
      });
      expect(events[1].parameters, {
        'url': 'https://wristtrack.app/survey',
        'banner_id': 'survey_2026',
        'banner_type': 'announcement',
        'link_type': 'external_url',
      });
    });

    testWidgets('logs only global_banner_clicked when tapping banner without URL', (tester) async {
      seedBannerController(
        id: 'notice_no_url',
        title: 'Maintenance Notice',
        type: 'warning',
        actionUrl: '',
      );
      final events = <RecordedEvent>[];
      final tappedUrls = <String>[];

      await tester.pumpWidget(
        buildTestApp(
          WristtrackGlobalBanner(
            onAnalyticsEvent: (name, params) => events.add((name: name, parameters: params)),
            onHandleBannerTap: (_, url) => tappedUrls.add(url),
          ),
        ),
      );
      await tester.pump();

      events.clear();
      await tester.tap(find.text('Maintenance Notice'));
      await tester.pump();

      expect(tappedUrls, isEmpty);
      expect(events, hasLength(1));
      expect(events.first.name, 'global_banner_clicked');
      expect(events.first.parameters, {
        'banner_id': 'notice_no_url',
        'banner_type': 'warning',
        'has_action_url': 'false',
      });
    });

    testWidgets('logs global_banner_dismissed when close button is tapped', (tester) async {
      final controller = seedBannerController(
        id: 'dismiss_me',
        type: 'info',
        actionUrl: 'https://wristtrack.app/promo',
      );
      final events = <RecordedEvent>[];

      await tester.pumpWidget(
        buildTestApp(
          WristtrackGlobalBanner(
            onAnalyticsEvent: (name, params) => events.add((name: name, parameters: params)),
            onHandleBannerTap: (_, __) {},
          ),
        ),
      );
      await tester.pump();

      events.clear();
      await tester.tap(find.byType(IconButton));
      await tester.pump();

      expect(controller.showGlobalBanner.value, isFalse);
      expect(events, hasLength(1));
      expect(events.first.name, 'global_banner_dismissed');
      expect(events.first.parameters, {
        'banner_id': 'dismiss_me',
        'banner_type': 'info',
        'has_action_url': 'true',
      });
    });

    testWidgets('logs global_banner_show_more_toggled when show more/less is tapped', (tester) async {
      seedBannerController(
        id: 'expandable_banner',
        showMore: true,
        extendedMessage: 'More details here.',
        actionUrl: '',
      );
      final events = <RecordedEvent>[];

      await tester.pumpWidget(
        buildTestApp(
          WristtrackGlobalBanner(
            onAnalyticsEvent: (name, params) => events.add((name: name, parameters: params)),
            onHandleBannerTap: (_, __) {},
          ),
        ),
      );
      await tester.pump();

      events.clear();
      await tester.tap(find.byType(TextButton));
      await tester.pump();

      expect(events, hasLength(1));
      expect(events.first.name, 'global_banner_show_more_toggled');
      expect(events.first.parameters, {
        'banner_id': 'expandable_banner',
        'expanded': 'true',
      });

      await tester.tap(find.byType(TextButton));
      await tester.pump();

      expect(events, hasLength(2));
      expect(events.last.name, 'global_banner_show_more_toggled');
      expect(events.last.parameters, {
        'banner_id': 'expandable_banner',
        'expanded': 'false',
      });
    });

    testWidgets('truncates URL parameters to 100 characters for Firebase Analytics compliance', (tester) async {
      final longUrl = 'https://wristtrack.app/articles/${'a' * 120}';
      seedBannerController(
        id: 'long_url_banner',
        title: 'Long URL',
        actionUrl: longUrl,
      );
      final events = <RecordedEvent>[];

      await tester.pumpWidget(
        buildTestApp(
          WristtrackGlobalBanner(
            onAnalyticsEvent: (name, params) => events.add((name: name, parameters: params)),
            onHandleBannerTap: (_, __) {},
          ),
        ),
      );
      await tester.pump();

      expect((events.first.parameters['url'] as String).length, 100);

      events.clear();
      await tester.tap(find.text('Long URL'));
      await tester.pump();

      expect((events[1].parameters['url'] as String).length, 100);
      expect(events[1].name, 'global_banner_link_clicked');
    });
  });
}
