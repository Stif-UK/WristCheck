import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wristcheck/model/watches.dart';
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
        _makeWatch('Watch 1', null),
        _makeWatch('Watch 2', ''),
        _makeWatch('Watch 3', 'Not Selected'),
      ];
      expect(AnimatedRecapPreviewPage.hasCategoryTracked(watches), isFalse);
    });

    test('ignores deleted watches and returns false if only deleted watch has category', () {
      final watches = [
        _makeWatch('ActiveBlank', null),
        _makeWatch('DeletedWithCat', 'Diver')..isDeleted = true,
      ];
      expect(AnimatedRecapPreviewPage.hasCategoryTracked(watches), isFalse);
    });

    test('returns true when at least one non-deleted watch has a category', () {
      final watches = [
        _makeWatch('Watch 1', null),
        _makeWatch('Watch 2', 'Not Selected'),
        _makeWatch('Watch 3', 'Dress'),
      ];
      expect(AnimatedRecapPreviewPage.hasCategoryTracked(watches), isTrue);
    });
  });

  group('WTAnnualRecapAnimation Rive asset integration', () {
    test('loads assets/animation/wristtrack_rewind 02_12.riv from Flutter asset bundle', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final data = await rootBundle.load('assets/animation/wristtrack_rewind 02_12.riv');
      final bytes = data.buffer.asUint8List();

      expect(bytes.length, greaterThan(4));
      expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIVE');
    });
  });
}
