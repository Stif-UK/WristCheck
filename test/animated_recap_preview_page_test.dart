import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rive/rive.dart' show Fit;
import 'package:wristcheck/model/watches.dart';
import 'package:wristcheck/ui/widgets/animations/wt_annual_recap_animation.dart';
import 'package:wristcheck/ui/wrist_recap/animated_recap_preview_page.dart';
import 'package:wristcheck/util/helper_classes.dart';

Watches _makeWatch(String model, String? category) {
  return Watches()
    ..manufacturer = 'TestBrand'
    ..model = model
    ..category = category
    ..wearList = []
    ..favourite = false
    ..frontImagePath = ''
    ..backImagePath = ''
    ..lumeImagePath = ''
    ..status = 'In Collection'
    ..purchaseDate = null
    ..soldDate = null;
}

void main() {
  group('AnimatedRecapPreviewPage.computeTopWatchStyleAndCount', () {
    test('returns N/A and 0 when worn list is empty', () {
      final result = AnimatedRecapPreviewPage.computeTopWatchStyleAndCount([]);
      expect(result.style, 'N/A');
      expect(result.count, 0);
      expect(AnimatedRecapPreviewPage.computeTopWatchStyle([]), 'N/A');
    });

    test('picks category with highest aggregated wear count and returns total wears for that category', () {
      final worn = [
        WornWatchesClass(_makeWatch('Submariner', 'Diver'), 10),
        WornWatchesClass(_makeWatch('Tank', 'Dress'), 7),
        WornWatchesClass(_makeWatch('Calatrava', 'Dress'), 6),
      ];

      final result = AnimatedRecapPreviewPage.computeTopWatchStyleAndCount(worn);
      expect(result.style, 'Dress');
      expect(result.count, 13);
      expect(AnimatedRecapPreviewPage.computeTopWatchStyle(worn), 'Dress');
    });

    test('ignores blank/unassigned categories when a tracked category exists', () {
      final worn = [
        WornWatchesClass(_makeWatch('Unassigned 1', null), 8),
        WornWatchesClass(_makeWatch('Unassigned 2', 'Not Selected'), 8),
        WornWatchesClass(_makeWatch('Speedmaster', 'Chronograph'), 5),
      ];

      final result = AnimatedRecapPreviewPage.computeTopWatchStyleAndCount(worn);
      expect(result.style, 'Chronograph');
      expect(result.count, 5);
    });

    test('returns N/A and 0 when categories are not tracked (all blank/Not Selected)', () {
      final worn = [
        WornWatchesClass(_makeWatch('Unassigned 1', null), 4),
        WornWatchesClass(_makeWatch('Unassigned 2', ''), 2),
        WornWatchesClass(_makeWatch('Unassigned 3', 'Not Selected'), 3),
      ];

      final result = AnimatedRecapPreviewPage.computeTopWatchStyleAndCount(worn);
      expect(result.style, 'N/A');
      expect(result.count, 0);
      expect(AnimatedRecapPreviewPage.computeTopWatchStyle(worn), 'N/A');
    });

    test('resolveTopStyleIcon maps tracked top styles and falls back to EMPTY for N/A', () {
      expect(AnimatedRecapPreviewPage.resolveTopStyleIcon('Diver'), 'DIVER');
      expect(AnimatedRecapPreviewPage.resolveTopStyleIcon('Dress'), 'DRESS');
      expect(AnimatedRecapPreviewPage.resolveTopStyleIcon('Luxury'), 'DRESS');
      expect(AnimatedRecapPreviewPage.resolveTopStyleIcon('Flight'), 'PILOT');
      expect(AnimatedRecapPreviewPage.resolveTopStyleIcon('Chronograph'), 'PILOT');
      expect(AnimatedRecapPreviewPage.resolveTopStyleIcon('Field'), 'FIELD');
      expect(AnimatedRecapPreviewPage.resolveTopStyleIcon('Sports'), 'SPORTS');
      expect(AnimatedRecapPreviewPage.resolveTopStyleIcon('Digital'), 'DIGITAL');
      expect(AnimatedRecapPreviewPage.resolveTopStyleIcon('Smart Watch'), 'SMART');
      expect(AnimatedRecapPreviewPage.resolveTopStyleIcon('N/A'), 'EMPTY');
      expect(AnimatedRecapPreviewPage.resolveTopStyleIcon('Not Selected'), 'EMPTY');
      expect(AnimatedRecapPreviewPage.resolveTopStyleIcon(''), 'EMPTY');
    });
  });

  group('AnimatedRecapPreviewPage.hasEnoughDataForRewind', () {
    test('returns false when 2026 tracked wears is below 30', () {
      expect(AnimatedRecapPreviewPage.hasEnoughDataForRewind(0), isFalse);
      expect(AnimatedRecapPreviewPage.hasEnoughDataForRewind(29), isFalse);
    });

    test('returns true when 2026 tracked wears is 30 or more', () {
      expect(AnimatedRecapPreviewPage.hasEnoughDataForRewind(30), isTrue);
      expect(AnimatedRecapPreviewPage.hasEnoughDataForRewind(31), isTrue);
      expect(AnimatedRecapPreviewPage.hasEnoughDataForRewind(365), isTrue);
    });

    test('countTrackedWearsForYear and hasEnoughDataForRewindFromWatches count only non-deleted 2026 wears', () {
      final watch1 = _makeWatch('Submariner', 'Diver')
        ..wearList = [
          ...List.generate(20, (i) => DateTime(2026, 1, (i % 28) + 1)),
          ...List.generate(15, (i) => DateTime(2025, 6, (i % 28) + 1)),
        ];
      final watch2 = _makeWatch('Speedmaster', 'Chronograph')
        ..wearList = List.generate(9, (i) => DateTime(2026, 2, i + 1));
      final deletedWatch = _makeWatch('DeletedWatch', 'Dress')
        ..isDeleted = true
        ..wearList = List.generate(20, (i) => DateTime(2026, 3, (i % 28) + 1));

      expect(
        AnimatedRecapPreviewPage.countTrackedWearsForYear([watch1, watch2, deletedWatch]),
        29,
      );
      expect(
        AnimatedRecapPreviewPage.hasEnoughDataForRewindFromWatches([watch1, watch2, deletedWatch]),
        isFalse,
      );

      watch2.wearList.add(DateTime(2026, 2, 15));
      expect(
        AnimatedRecapPreviewPage.countTrackedWearsForYear([watch1, watch2, deletedWatch]),
        30,
      );
      expect(
        AnimatedRecapPreviewPage.hasEnoughDataForRewindFromWatches([watch1, watch2, deletedWatch]),
        isTrue,
      );
    });
  });

  group('AnimatedRecapPreviewPage.computeBoughtAndSoldForYear', () {
    test('counts non-deleted watches bought or sold in 2026 regardless of wearList or status', () {
      final watches = [
        // Bought in 2026, never worn
        _makeWatch('BoughtUnworn', 'Diver')
          ..purchaseDate = DateTime(2026, 2, 14)
          ..isDeleted = false,
        // Bought AND sold in 2026, archived, never worn
        _makeWatch('BoughtAndSoldArchived', 'Dress')
          ..status = 'Archived'
          ..purchaseDate = DateTime(2026, 1, 5)
          ..soldDate = DateTime(2026, 8, 20)
          ..isDeleted = null,
        // Bought earlier, sold in 2026
        _makeWatch('SoldOnly2026', 'Pilot')
          ..status = 'Sold'
          ..purchaseDate = DateTime(2024, 5, 1)
          ..soldDate = DateTime(2026, 11, 1)
          ..isDeleted = false,
        // Deleted watch should be excluded even with 2026 dates
        _makeWatch('DeletedWatch', 'Sports')
          ..purchaseDate = DateTime(2026, 3, 10)
          ..soldDate = DateTime(2026, 4, 10)
          ..isDeleted = true,
        // Different years should be excluded
        _makeWatch('OtherYearWatch', 'Field')
          ..purchaseDate = DateTime(2025, 12, 31)
          ..soldDate = DateTime(2027, 1, 1)
          ..isDeleted = false,
      ];

      final result = AnimatedRecapPreviewPage.computeBoughtAndSoldForYear(
        watches,
        year: 2026,
      );

      expect(result.bought, 2);
      expect(result.sold, 2);
    });
  });

  group('AnimatedRecapPreviewPage.hasCategoryTracked', () {
    test('returns false when watch list is empty', () {
      expect(AnimatedRecapPreviewPage.hasCategoryTracked([]), isFalse);
    });

    test('returns false when all watch categories are null, blank, or Not Selected', () {
      final watches = [
        _makeWatch('Watch 1', null)..wearList = [DateTime(2026, 1, 1)],
        _makeWatch('Watch 2', '')..wearList = [DateTime(2026, 2, 1)],
        _makeWatch('Watch 3', 'Not Selected')..wearList = [DateTime(2026, 3, 1)],
      ];
      expect(AnimatedRecapPreviewPage.hasCategoryTracked(watches), isFalse);
    });

    test('returns false when categorized watches have no wears in 2026', () {
      final watches = [
        _makeWatch('UnwornWithCat', 'Diver'),
        _makeWatch('Only2025WithCat', 'Dress')..wearList = [DateTime(2025, 12, 31)],
        _makeWatch('Worn2026Blank', 'Not Selected')..wearList = [DateTime(2026, 5, 1)],
      ];
      expect(AnimatedRecapPreviewPage.hasCategoryTracked(watches), isFalse);
    });

    test('ignores deleted watches and returns false if only deleted watch has category in 2026', () {
      final watches = [
        _makeWatch('ActiveBlank', null)..wearList = [DateTime(2026, 4, 1)],
        _makeWatch('DeletedWithCat', 'Diver')
          ..isDeleted = true
          ..wearList = [DateTime(2026, 4, 2)],
      ];
      expect(AnimatedRecapPreviewPage.hasCategoryTracked(watches), isFalse);
    });

    test('returns true when at least one non-deleted watch worn in 2026 has a category', () {
      final watches = [
        _makeWatch('Watch 1', null)..wearList = [DateTime(2026, 1, 1)],
        _makeWatch('Watch 2', 'Not Selected')..wearList = [DateTime(2026, 2, 1)],
        _makeWatch('Watch 3', 'Dress')..wearList = [DateTime(2026, 3, 1)],
      ];
      expect(AnimatedRecapPreviewPage.hasCategoryTracked(watches), isTrue);
    });
  });

  group('AnimatedRecapPreviewPage top and seasonal icon resolution', () {
    test('computeTopWatches uses non-repeating random icons when categories are blank', () {
      for (int seed = 0; seed < 20; seed++) {
        final worn = [
          WornWatchesClass(_makeWatch('Watch 1', null), 20),
          WornWatchesClass(_makeWatch('Watch 2', ''), 10),
          WornWatchesClass(_makeWatch('Watch 3', 'Not Selected'), 5),
        ];

        final result = AnimatedRecapPreviewPage.computeTopWatches(
          worn,
          random: Random(seed),
        );

        final icons = [result.top1Icon, result.top2Icon, result.top3Icon];
        expect(icons.toSet().length, 3);
        for (final icon in icons) {
          expect(AnimatedRecapPreviewPage.animationStyleIcons, contains(icon));
        }
      }
    });

    test('computeTopWatches avoids tracked category icons for untracked slots while allowing tracked repeats', () {
      for (int seed = 0; seed < 20; seed++) {
        final mixed = [
          WornWatchesClass(_makeWatch('NoCat', null), 30),
          WornWatchesClass(_makeWatch('Submariner', 'Diver'), 20),
          WornWatchesClass(_makeWatch('Tank', 'Dress'), 10),
        ];

        final mixedResult = AnimatedRecapPreviewPage.computeTopWatches(
          mixed,
          random: Random(seed),
        );
        expect(mixedResult.top2Icon, 'DIVER');
        expect(mixedResult.top3Icon, 'DRESS');
        expect(mixedResult.top1Icon, isNot(anyOf('DIVER', 'DRESS')));
        expect(
          AnimatedRecapPreviewPage.animationStyleIcons,
          contains(mixedResult.top1Icon),
        );
      }

      final trackedRepeats = [
        WornWatchesClass(_makeWatch('Submariner', 'Diver'), 30),
        WornWatchesClass(_makeWatch('Seamaster', 'Diver'), 20),
        WornWatchesClass(_makeWatch('NoCat', 'Not Selected'), 10),
      ];
      final repeatResult = AnimatedRecapPreviewPage.computeTopWatches(
        trackedRepeats,
        random: Random(42),
      );
      expect(repeatResult.top1Icon, 'DIVER');
      expect(repeatResult.top2Icon, 'DIVER');
      expect(repeatResult.top3Icon, isNot('DIVER'));
    });

    test('computeSeasonalWatches uses EMPTY icon when category is unavailable and quarter phrases when no watch data exists', () {
      final springWatch = _makeWatch('Explorer', 'Field')
        ..wearList = [DateTime(2026, 4, 10)];
      final autumnBlankWatch = _makeWatch('Unassigned', 'Not Selected')
        ..wearList = [DateTime(2026, 10, 12)];

      final seasons = AnimatedRecapPreviewPage.computeSeasonalWatches(
        [springWatch, autumnBlankWatch],
      );

      expect(seasons.springText, 'TestBrand Explorer');
      expect(seasons.springIcon, 'FIELD');

      expect(seasons.summerText, 'Nothing watched');
      expect(seasons.summerIcon, 'EMPTY');

      expect(seasons.autumnText, 'TestBrand Unassigned');
      expect(seasons.autumnIcon, 'EMPTY');

      expect(seasons.winterText, 'Time to track?');
      expect(seasons.winterIcon, 'EMPTY');

      final allEmpty = AnimatedRecapPreviewPage.computeSeasonalWatches([]);
      expect(allEmpty.springText, 'Nothing wound up on your wrist');
      expect(allEmpty.springIcon, 'EMPTY');
      expect(allEmpty.summerText, 'Nothing watched');
      expect(allEmpty.summerIcon, 'EMPTY');
      expect(allEmpty.autumnText, 'No ticks, tocked');
      expect(allEmpty.autumnIcon, 'EMPTY');
      expect(allEmpty.winterText, 'Time to track?');
      expect(allEmpty.winterIcon, 'EMPTY');
    });
  });

  group('WTAnnualRecapAnimation Rive asset integration', () {
    test('loads assets/animation/wristtrack_rewind 03_12.riv from Flutter asset bundle', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final data = await rootBundle.load('assets/animation/wristtrack_rewind 03_12.riv');
      final bytes = data.buffer.asUint8List();

      expect(bytes.length, greaterThan(4));
      expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIVE');
    });

    test('computeLayoutScaleFactor keeps resized artboard >= 1080x2400 across device aspect ratios', () {
      const phone = Size(402, 874);
      final phoneScale = WTAnnualRecapAnimation.computeLayoutScaleFactor(
        viewportSize: phone,
      );
      expect(phone.width / phoneScale, greaterThanOrEqualTo(1080));
      expect(phone.height / phoneScale, closeTo(2400, 0.001));

      const tablet = Size(820, 1180);
      final tabletScale = WTAnnualRecapAnimation.computeLayoutScaleFactor(
        viewportSize: tablet,
      );
      expect(tablet.width / tabletScale, greaterThanOrEqualTo(1080));
      expect(tablet.height / tabletScale, closeTo(2400, 0.001));

      const narrowPhone = Size(360, 840);
      final narrowScale = WTAnnualRecapAnimation.computeLayoutScaleFactor(
        viewportSize: narrowPhone,
      );
      expect(narrowPhone.width / narrowScale, closeTo(1080, 0.001));
      expect(narrowPhone.height / narrowScale, greaterThanOrEqualTo(2400));
    });

    test('resolveAdaptiveLayout chooses Fit.cover for tall phones, Fit.fill for 16:9 phones, and framed Fit.contain for tablets', () {
      // Pixel 4 / tall modern iPhone
      expect(
        WTAnnualRecapAnimation.resolveAdaptiveLayout(const Size(393, 829)),
        (fit: Fit.cover, useStoryFrame: false),
      );
      expect(
        WTAnnualRecapAnimation.resolveAdaptiveLayout(const Size(402, 874)),
        (fit: Fit.cover, useStoryFrame: false),
      );

      // iPhone SE (16:9)
      expect(
        WTAnnualRecapAnimation.resolveAdaptiveLayout(const Size(375, 667)),
        (fit: Fit.fill, useStoryFrame: false),
      );

      // iPad portrait and landscape
      expect(
        WTAnnualRecapAnimation.resolveAdaptiveLayout(const Size(820, 1180)),
        (fit: Fit.contain, useStoryFrame: true),
      );
      expect(
        WTAnnualRecapAnimation.resolveAdaptiveLayout(const Size(1180, 820)),
        (fit: Fit.contain, useStoryFrame: true),
      );
    });
  });
}
