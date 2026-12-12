import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/ai_recap_insight.dart';
import 'package:wristcheck/model/enums/wrist_recap_enums.dart';
import 'package:wristcheck/model/watches.dart';
import 'package:wristcheck/ui/widgets/wrist_reason_title.dart';
import 'package:wristcheck/ui/wrist_recap/wrist_recap_widgets/ai_recap_share_card.dart';
import 'package:wristcheck/ui/wrist_recap/wrist_recap_widgets/ai_recap_share_sheet.dart';
import 'package:wristcheck/util/helper_classes.dart';
import 'package:wristcheck/util/recap_insight_payload_builder.dart';

/// Valid 1x1 transparent PNG bytes for widget/file image testing.
final Uint8List _kTestPngBytes = Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
]);

Watches _makeWatch({
  required String manufacturer,
  required String model,
  List<DateTime> wears = const [],
}) {
  return Watches()
    ..manufacturer = manufacturer
    ..model = model
    ..wearList = wears
    ..favourite = false
    ..frontImagePath = ''
    ..backImagePath = ''
    ..lumeImagePath = '';
}

AiRecapInsight _makeInsight({
  WristRecapEnums periodType = WristRecapEnums.monthly,
  String periodKey = '2026-11',
  String headline = 'Speedmaster Takes the Crown in November',
  String summary =
      'You logged 24 wears across 4 pieces this month, led by an unstoppable 6-day Speedmaster streak and weekend diver duty.',
  List<String> highlights = const [
    'Omega Speedmaster Moonwatch led with 10 wears (41.7% share).',
    'Weekend wrist time leaned heavily toward Seiko SPB143.',
    'Four distinct pieces saw action across 22 tracked days.',
  ],
  String? unwornSpotlight =
      'Your Cartier Tank Must sat patiently in the box all month — last worn 52 days ago.',
  String? rotationTip =
      'Kick off December with the Cartier Tank Must for a sharp midweek change of pace.',
}) {
  return AiRecapInsight(
    headline: headline,
    summary: summary,
    highlights: highlights,
    unwornSpotlight: unwornSpotlight,
    rotationTip: rotationTip,
    periodType: periodType,
    periodKey: periodKey,
    locale: 'en',
    inputHash: 'abc123',
    generatedAt: DateTime.utc(2026, 11, 30, 18, 0),
  );
}

Widget _wrapApp(Widget child) {
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  group('AiRecapShareData.fromRecap', () {
    test('computes stats, share percents, and longest streak from payload', () {
      final w1 = _makeWatch(
        manufacturer: 'Omega',
        model: 'Speedmaster',
        wears: [
          DateTime(2026, 11, 1),
          DateTime(2026, 11, 2),
          DateTime(2026, 11, 3),
          DateTime(2026, 11, 4),
        ],
      );
      final w2 = _makeWatch(
        manufacturer: 'Seiko',
        model: 'SPB143',
        wears: [DateTime(2026, 11, 10), DateTime(2026, 11, 11)],
      );

      final payload = RecapInsightPayloadBuilder.build(
        allWatches: [w1, w2],
        periodType: WristRecapEnums.monthly,
        month: 11,
        year: 2026,
        locale: 'en',
      );

      final data = AiRecapShareData.fromRecap(
        insight: _makeInsight(),
        periodHeaderText: 'November 2026',
        watchesWorn: [
          WornWatchesClass(w2, 2, '33.3'),
          WornWatchesClass(w1, 4, '66.7'),
        ],
        payload: payload,
      );

      expect(data.totalWears, 6);
      expect(data.uniqueWatchesWorn, 2);
      expect(data.topWatches.length, 2);
      expect(data.topWatches.first.label, 'Omega Speedmaster');
      expect(data.topWatchSharePercent, closeTo(66.66, 0.1));
      expect(data.longestStreakDays, 4);
    });

    test('computes longest streak directly from watchesWorn when payload is null', () {
      final w1 = _makeWatch(
        manufacturer: 'Tudor',
        model: 'Black Bay 58',
        wears: [
          DateTime(2026, 11, 5),
          DateTime(2026, 11, 6),
          DateTime(2026, 11, 7),
          DateTime(2026, 10, 1), // outside November
        ],
      );

      final data = AiRecapShareData.fromRecap(
        insight: _makeInsight(),
        periodHeaderText: 'November 2026',
        watchesWorn: [WornWatchesClass(w1, 3, '100.0')],
        month: 11,
        year: 2026,
      );

      expect(data.totalWears, 3);
      expect(data.longestStreakDays, 3);
      expect(data.topWatches.single.label, 'Tudor Black Bay 58');
    });
  });

  group('AiRecapShareCard layout & overflow resilience', () {
    final longTextInsight = _makeInsight(
      headline:
          'An Extraordinarily Long Collector Headline Celebrating Horological Mastery Across Every Single Week of the Year',
      summary:
          'This intentionally verbose summary verifies that long multi-sentence AI recap narratives truncate gracefully with ellipsis across both 4:5 portrait cards and 9:16 vertical stories without ever triggering RenderFlex overflow errors regardless of watch name length.',
      highlights: const [
        'A. Lange & Söhne Datograph Up/Down Lumen Platinum Limited Edition led every single month with a massive share of wrist time.',
        'Vacheron Constantin Historiques Cornes de Vache 1955 dominated dressy weekends and special evening occasions.',
        'Grand Seiko Heritage Collection SBGA211 Snowflake held the longest uninterrupted wear streak of the entire period.',
      ],
      unwornSpotlight:
          'Your Jaeger-LeCoultre Reverso Tribute Monoface Small Seconds in Rose Gold has been resting untouched in the watch box for over 185 consecutive days.',
      rotationTip:
          'Try pairing your Patek Philippe Calatrava Reference 5227G with a casual suede strap next month to bring it back into weekday rotation.',
    );

    final longWatches = [
      const AiRecapShareWatchItem(
        label:
            'A. Lange & Söhne Datograph Up/Down Lumen Platinum Limited Edition',
        wearCount: 18,
        sharePercent: 45.0,
      ),
      const AiRecapShareWatchItem(
        label: 'Vacheron Constantin Historiques Cornes de Vache 1955',
        wearCount: 10,
        sharePercent: 25.0,
      ),
      const AiRecapShareWatchItem(
        label: 'Grand Seiko Heritage Collection SBGA211 Snowflake',
        wearCount: 6,
        sharePercent: 15.0,
      ),
      const AiRecapShareWatchItem(
        label: 'Rolex Explorer II Polar 226570',
        wearCount: 4,
        sharePercent: 10.0,
      ),
      const AiRecapShareWatchItem(
        label: 'Omega Seamaster Aqua Terra 150M',
        wearCount: 1,
        sharePercent: 2.5,
      ),
    ];

    for (final format in AiRecapShareFormat.values) {
      for (final lightTheme in [false, true]) {
        testWidgets(
          'renders cleanly without overflow for ${format.name} (lightTheme=$lightTheme) with missing photos & long text',
          (tester) async {
            tester.view.physicalSize = const Size(800, 900);
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            final data = AiRecapShareData(
              insight: longTextInsight,
              periodHeaderText: 'November 2026',
              totalWears: 40,
              uniqueWatchesWorn: 7,
              topWatchSharePercent: 45.0,
              longestStreakDays: 9,
              topWatches: longWatches,
            );

            await tester.pumpWidget(
              _wrapApp(
                AiRecapShareCard(
                  data: data,
                  format: format,
                  showUnwornSpotlight: true,
                  showRotationTip: true,
                  lightTheme: lightTheme,
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            expect(find.byType(WristReasonTitle), findsOneWidget);
            // Missing images fall back cleanly to styled watch icons.
            expect(find.byIcon(Icons.watch_outlined), findsNWidgets(3));
            expect(find.text('November 2026 · Wrist Recap'), findsOneWidget);
            expect(find.text('40'), findsOneWidget);
            expect(find.text('9d'), findsOneWidget);
          },
        );
      }
    }

    testWidgets(
      'renders annual single-watch hero cleanly and respects section toggles',
      (tester) async {
        tester.view.physicalSize = const Size(800, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final annualInsight = _makeInsight(
          periodType: WristRecapEnums.annually,
          periodKey: '2026',
          headline: 'A One-Watch Year in 2026',
          unwornSpotlight: 'Your Dress Watch waited patiently all year.',
          rotationTip: 'Give the Dress Watch a Sunday spin in January.',
        );

        final data = AiRecapShareData(
          insight: annualInsight,
          periodHeaderText: '2026',
          totalWears: 120,
          uniqueWatchesWorn: 1,
          topWatchSharePercent: 100.0,
          longestStreakDays: 31,
          topWatches: const [
            AiRecapShareWatchItem(
              label: 'Rolex Submariner 124060',
              wearCount: 120,
              sharePercent: 100.0,
            ),
          ],
        );

        await tester.pumpWidget(
          _wrapApp(
            AiRecapShareCard(
              data: data,
              format: AiRecapShareFormat.portrait4x5,
              showUnwornSpotlight: false,
              showRotationTip: false,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('2026 · Wrist Recap'), findsOneWidget);
        expect(find.text('Rolex Submariner 124060'), findsWidgets);
        expect(
          find.text('Your Dress Watch waited patiently all year.'),
          findsNothing,
        );
        expect(
          find.text('Give the Dress Watch a Sunday spin in January.'),
          findsNothing,
        );
      },
    );

    for (final format in AiRecapShareFormat.values) {
      for (final lightTheme in [false, true]) {
        testWidgets(
          'renders stats-only breakdown without overflow for ${format.name} (lightTheme=$lightTheme) with long names & movement',
          (tester) async {
            tester.view.physicalSize = const Size(800, 900);
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            final data = AiRecapShareData(
              insight: null,
              periodType: WristRecapEnums.allData,
              periodHeaderText: 'All Data',
              totalWears: 245,
              uniqueWatchesWorn: 12,
              topWatchSharePercent: 32.0,
              longestStreakDays: 14,
              topWatches: longWatches,
              topBrand: 'A. Lange & Söhne Glashütte i/SA',
              topCategory: 'Mechanical Flyback Chronograph',
              wearsPerDay: 1.4,
              boughtCount: 3,
              soldCount: 2,
            );

            await tester.pumpWidget(
              _wrapApp(
                AiRecapShareCard(
                  data: data,
                  format: format,
                  lightTheme: lightTheme,
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            expect(find.byType(WristReasonTitle), findsNothing);
            expect(find.text('Wrist Recap'), findsOneWidget);
            expect(find.text('Top Rotation'), findsOneWidget);
            expect(find.text('+3 Bought · -2 Sold'), findsOneWidget);
          },
        );
      }
    }
  });

  group('AiRecapShareSheet interactions', () {
    testWidgets(
      'switches formats, toggles sections, shares image, and copies text on compact phone screen',
      (tester) async {
        // Test on iPhone SE logical dimensions to ensure zero overflow on compact screens.
        tester.view.physicalSize = const Size(375, 667);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        String? copiedClipboard;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedClipboard = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        AiRecapShareFormat? capturedFormat;
        AiRecapShareFormat? sharedFormat;
        String? sharedCaption;

        final w1 = _makeWatch(
          manufacturer: 'Omega',
          model: 'Speedmaster',
          wears: [DateTime(2026, 11, 1), DateTime(2026, 11, 2)],
        );
        final w2 = _makeWatch(
          manufacturer: 'Seiko',
          model: 'SPB143',
          wears: [DateTime(2026, 11, 3)],
        );
        final insight = _makeInsight();

        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: AiRecapShareSheet(
                insight: insight,
                periodHeaderText: 'November 2026',
                watchesWorn: [
                  WornWatchesClass(w1, 2, '66.7'),
                  WornWatchesClass(w2, 1, '33.3'),
                ],
                month: 11,
                year: 2026,
                onCaptureImage: (format) async {
                  capturedFormat = format;
                  return Uint8List.fromList([137, 80, 78, 71]);
                },
                onShareImage: ({
                  required bytes,
                  required format,
                  required caption,
                  required sharePositionOrigin,
                }) async {
                  sharedFormat = format;
                  sharedCaption = caption;
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          tester.widget<AiRecapShareCard>(find.byType(AiRecapShareCard)).format,
          AiRecapShareFormat.portrait4x5,
        );

        // Switch to Story 9:16
        await tester.ensureVisible(find.text('Story 9:16'));
        await tester.tap(find.text('Story 9:16'));
        await tester.pumpAndSettle();

        expect(
          tester.widget<AiRecapShareCard>(find.byType(AiRecapShareCard)).format,
          AiRecapShareFormat.story9x16,
        );

        // Toggle Unworn spotlight off, Rotation tip on, Light card on
        await tester.ensureVisible(find.text('Unworn spotlight'));
        await tester.tap(find.text('Unworn spotlight'));
        await tester.tap(find.text('Rotation tip'));
        await tester.tap(find.text('Light card'));
        await tester.pumpAndSettle();

        final updatedCard =
            tester.widget<AiRecapShareCard>(find.byType(AiRecapShareCard));
        expect(updatedCard.showUnwornSpotlight, isFalse);
        expect(updatedCard.showRotationTip, isTrue);
        expect(updatedCard.lightTheme, isTrue);

        // Tap Share Image
        await tester.ensureVisible(find.text('Share Image'));
        await tester.tap(find.text('Share Image'));
        await tester.pumpAndSettle();

        expect(capturedFormat, AiRecapShareFormat.story9x16);
        expect(sharedFormat, AiRecapShareFormat.story9x16);
        expect(sharedCaption, contains('November 2026'));

        // Tap Copy Summary Text
        await tester.ensureVisible(find.text('Copy Summary Text'));
        await tester.tap(find.text('Copy Summary Text'));
        await tester.pumpAndSettle();

        expect(copiedClipboard, insight.toPlainText('November 2026'));
        expect(find.text('AI Recap copied to clipboard.'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Dismiss the snackbar before tapping buttons at the bottom of the compact viewport
        ScaffoldMessenger.of(
          tester.element(find.byType(AiRecapShareSheet)),
        ).hideCurrentSnackBar();
        await tester.pumpAndSettle();

        // Toggle AI insights OFF -> hides spotlight/tip chips & switches to stats-only card
        await tester.ensureVisible(find.text('AI insights'));
        await tester.tap(find.text('AI insights'));
        await tester.pumpAndSettle();

        expect(find.text('Unworn spotlight'), findsNothing);
        expect(find.text('Rotation tip'), findsNothing);
        expect(find.byType(WristReasonTitle), findsNothing);
        expect(find.text('Wrist Recap'), findsOneWidget);
        expect(find.text('Top Rotation'), findsOneWidget);

        // Copy Summary Text now exports stats-only text
        await tester.ensureVisible(find.text('Copy Summary Text'));
        await tester.tap(find.text('Copy Summary Text'));
        await tester.pumpAndSettle();

        expect(copiedClipboard, contains('November 2026 — Wrist Recap'));
        expect(copiedClipboard, contains('Omega Speedmaster'));
        expect(find.text('Wrist Recap copied to clipboard.'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'works without AI insight across non-monthly periods (last30days) with stats-only breakdown',
      (tester) async {
        tester.view.physicalSize = const Size(375, 667);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        String? copiedClipboard;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedClipboard = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        AiRecapShareFormat? sharedFormat;

        final now = DateTime.now();
        final w1 = _makeWatch(
          manufacturer: 'A. Lange & Söhne',
          model: 'Datograph Up/Down Lumen Platinum',
          wears: [
            now.subtract(const Duration(days: 3)),
            now.subtract(const Duration(days: 2)),
            now.subtract(const Duration(days: 1)),
          ],
        );
        final w2 = _makeWatch(
          manufacturer: 'Seiko',
          model: 'SPB143 Prospex Diver',
          wears: [now.subtract(const Duration(days: 5))],
        );
        final w3 = _makeWatch(
          manufacturer: 'Cartier',
          model: 'Tank Must Large',
          wears: [now.subtract(const Duration(days: 7))],
        );
        final w4 = _makeWatch(
          manufacturer: 'Rolex',
          model: 'Explorer 124270',
          wears: [now.subtract(const Duration(days: 9))],
        );

        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: AiRecapShareSheet(
                insight: null,
                periodType: WristRecapEnums.last30days,
                periodHeaderText: 'Last 30 Days',
                watchesWorn: [
                  WornWatchesClass(w1, 3, '50.0'),
                  WornWatchesClass(w2, 1, '16.7'),
                  WornWatchesClass(w3, 1, '16.7'),
                  WornWatchesClass(w4, 1, '16.7'),
                ],
                topBrand: 'A. Lange & Söhne',
                topCategory: 'Chronograph',
                wearsPerDay: 0.2,
                boughtCount: 1,
                soldCount: 1,
                onCaptureImage: (_) async =>
                    Uint8List.fromList([137, 80, 78, 71]),
                onShareImage: ({
                  required bytes,
                  required format,
                  required caption,
                  required sharePositionOrigin,
                }) async {
                  sharedFormat = format;
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        // AI-specific chips & branding must not appear when no AI insight exists.
        expect(find.text('AI insights'), findsNothing);
        expect(find.text('Unworn spotlight'), findsNothing);
        expect(find.text('Rotation tip'), findsNothing);
        expect(find.byType(WristReasonTitle), findsNothing);
        expect(find.text('Wrist Recap'), findsOneWidget);
        expect(find.text('Last 30 Days'), findsOneWidget);
        expect(find.text('Top Rotation'), findsOneWidget);
        expect(find.text('+1 Bought · -1 Sold'), findsOneWidget);

        // Switch to Story 9:16 and Light card — zero overflow
        await tester.ensureVisible(find.text('Story 9:16'));
        await tester.tap(find.text('Story 9:16'));
        await tester.tap(find.text('Light card'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Share image works without AI insight
        await tester.ensureVisible(find.text('Share Image'));
        await tester.tap(find.text('Share Image'));
        await tester.pumpAndSettle();
        expect(sharedFormat, AiRecapShareFormat.story9x16);

        // Copy Summary Text produces stats-only summary
        await tester.ensureVisible(find.text('Copy Summary Text'));
        await tester.tap(find.text('Copy Summary Text'));
        await tester.pumpAndSettle();
        expect(copiedClipboard, contains('Last 30 Days — Wrist Recap'));
        expect(copiedClipboard, contains('6 wears · 4 watches'));
        expect(copiedClipboard, contains('Top Brand: A. Lange & Söhne'));
        expect(copiedClipboard, contains('+1 bought'));
        expect(find.text('Wrist Recap copied to clipboard.'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'renders custom background photo with header/footer pill surrounds and zero overflow across formats & modes',
      (tester) async {
        tester.view.physicalSize = const Size(800, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bgProvider = MemoryImage(_kTestPngBytes);

        for (final format in AiRecapShareFormat.values) {
          for (final includeAi in [true, false]) {
            for (final lightTheme in [false, true]) {
              final data = AiRecapShareData(
                insight: includeAi ? _makeInsight() : null,
                periodType: WristRecapEnums.monthly,
                periodHeaderText: 'November 2026',
                totalWears: 28,
                uniqueWatchesWorn: 5,
                topWatchSharePercent: 42.0,
                longestStreakDays: 7,
                topWatches: const [
                  AiRecapShareWatchItem(
                    label: 'Omega Speedmaster Professional Moonwatch',
                    wearCount: 12,
                    sharePercent: 42.9,
                  ),
                  AiRecapShareWatchItem(
                    label: 'Seiko Prospex SPB143 Diver',
                    wearCount: 8,
                    sharePercent: 28.6,
                  ),
                  AiRecapShareWatchItem(
                    label: 'Cartier Tank Must Large',
                    wearCount: 5,
                    sharePercent: 17.9,
                  ),
                  AiRecapShareWatchItem(
                    label: 'Rolex Explorer 124270',
                    wearCount: 3,
                    sharePercent: 10.7,
                  ),
                ],
                topBrand: 'Omega',
                topCategory: 'Chronograph',
                wearsPerDay: 0.9,
                boughtCount: 1,
              );

              await tester.pumpWidget(
                _wrapApp(
                  AiRecapShareCard(
                    data: data,
                    format: format,
                    showAiInsights: includeAi,
                    showUnwornSpotlight: true,
                    showRotationTip: true,
                    lightTheme: lightTheme,
                    backgroundImageProvider: bgProvider,
                  ),
                ),
              );
              await tester.pumpAndSettle();

              expect(tester.takeException(), isNull);
              expect(
                find.byKey(const Key('share_card_background_image')),
                findsOneWidget,
              );
              expect(
                find.byKey(const Key('share_card_header_pill')),
                findsOneWidget,
              );
              expect(
                find.byKey(const Key('share_card_footer_pill')),
                findsOneWidget,
              );
            }
          }
        }
      },
    );

    testWidgets(
      'picks photo cropped to active format, offers re-crop on format switch, and clears cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(420, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final tempDir = Directory.systemTemp.createTempSync('wc_share_bg_');
        addTearDown(() {
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });
        final sourceFile = File('${tempDir.path}/source.png')
          ..writeAsBytesSync(_kTestPngBytes);
        final cropped4x5 = File('${tempDir.path}/crop_4x5.png')
          ..writeAsBytesSync(_kTestPngBytes);
        final cropped9x16 = File('${tempDir.path}/crop_9x16.png')
          ..writeAsBytesSync(_kTestPngBytes);

        AiRecapShareFormat? pickedFormat;
        AiRecapShareFormat? recroppedFormat;
        File? recroppedSource;

        final w1 = _makeWatch(
          manufacturer: 'Omega',
          model: 'Speedmaster',
          wears: [DateTime(2026, 11, 1), DateTime(2026, 11, 2)],
        );

        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: AiRecapShareSheet(
                insight: _makeInsight(),
                periodHeaderText: 'November 2026',
                watchesWorn: [WornWatchesClass(w1, 2, '100.0')],
                month: 11,
                year: 2026,
                onPickBackgroundImage: (format) async {
                  pickedFormat = format;
                  return (sourceFile: sourceFile, croppedFile: cropped4x5);
                },
                onRecropBackgroundImage: (source, format) async {
                  recroppedSource = source;
                  recroppedFormat = format;
                  return cropped9x16;
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Initially no background image or pill surrounds
        expect(
          find.byKey(const Key('share_card_background_image')),
          findsNothing,
        );
        expect(find.byKey(const Key('share_card_header_pill')), findsNothing);
        expect(find.text('Re-crop photo'), findsNothing);

        // Pick photo while Portrait 4:5 is active
        await tester.ensureVisible(find.text('Photo background'));
        await tester.tap(find.text('Photo background'));
        await tester.pumpAndSettle();

        expect(pickedFormat, AiRecapShareFormat.portrait4x5);
        expect(
          find.byKey(const Key('share_card_background_image')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('share_card_header_pill')), findsOneWidget);
        expect(find.byKey(const Key('share_card_footer_pill')), findsOneWidget);
        expect(find.text('Re-crop photo'), findsNothing);

        // Switch format to Story 9:16 -> Re-crop photo chip appears
        await tester.ensureVisible(find.text('Story 9:16'));
        await tester.tap(find.text('Story 9:16'));
        await tester.pumpAndSettle();

        expect(find.text('Re-crop photo'), findsOneWidget);

        // Tap Re-crop photo -> crops original sourceFile to Story 9:16
        await tester.ensureVisible(find.text('Re-crop photo'));
        await tester.tap(find.text('Re-crop photo'));
        await tester.pumpAndSettle();

        expect(recroppedSource?.path, sourceFile.path);
        expect(recroppedFormat, AiRecapShareFormat.story9x16);
        expect(find.text('Re-crop photo'), findsNothing);
        expect(
          tester
              .widget<AiRecapShareCard>(find.byType(AiRecapShareCard))
              .backgroundImageFile
              ?.path,
          cropped9x16.path,
        );

        // Clear photo via InputChip delete icon
        final chipFinder = find.ancestor(
          of: find.text('Photo background'),
          matching: find.byType(InputChip),
        );
        final deleteIconFinder = find.descendant(
          of: chipFinder,
          matching: find.byIcon(Icons.close),
        );
        await tester.ensureVisible(deleteIconFinder);
        await tester.tap(deleteIconFinder);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('share_card_background_image')),
          findsNothing,
        );
        expect(find.byKey(const Key('share_card_header_pill')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
