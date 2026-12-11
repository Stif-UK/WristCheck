import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:wristcheck/model/ai_recap_config.dart';
import 'package:wristcheck/model/enums/watch_status_enum.dart';
import 'package:wristcheck/model/enums/wrist_recap_enums.dart';
import 'package:wristcheck/model/watches.dart';
import 'package:wristcheck/util/recap_insight_payload_builder.dart';

Watches _makeWatch({
  required String manufacturer,
  required String model,
  String? status = 'In Collection',
  bool favourite = false,
  List<DateTime> wearList = const [],
  String? category,
  String? movement,
  String? primaryColour,
  String? secondaryColour,
  double? caseDiameter,
  String? caseMaterial,
  DateTime? purchaseDate,
  DateTime? soldDate,
  int? purchasePrice,
  int? soldPrice,
  int? value,
  String? serialNumber,
  String? notes,
  DateTime? nextServiceDue,
  bool? isDeleted,
}) {
  return Watches()
    ..manufacturer = manufacturer
    ..model = model
    ..status = status
    ..favourite = favourite
    ..wearList = List<DateTime>.from(wearList)
    ..category = category
    ..movement = movement
    ..primaryColour = primaryColour
    ..secondaryColour = secondaryColour
    ..caseDiameter = caseDiameter
    ..caseMaterial = caseMaterial
    ..purchaseDate = purchaseDate
    ..soldDate = soldDate
    ..purchasePrice = purchasePrice
    ..soldPrice = soldPrice
    ..value = value
    ..serialNumber = serialNumber
    ..notes = notes
    ..nextServiceDue = nextServiceDue
    ..serviceInterval = 5
    ..isDeleted = isDeleted;
}

void main() {
  const defaultConfig = AiRecapConfig(
    enabled: true,
    monthlyCost: 1,
    annualCost: 1,
    minWearsMonthly: 3,
    minWearsAnnual: 10,
  );

  group('RecapInsightPayloadBuilder eligibility', () {
    test('enforces completed or final-day boundary for monthly, leap-year, and annual', () {
      final watches = [
        _makeWatch(
          manufacturer: 'Tudor',
          model: 'BB58',
          wearList: [
            DateTime(2026, 11, 1),
            DateTime(2026, 11, 2),
            DateTime(2026, 11, 3),
            DateTime(2024, 2, 1),
            DateTime(2024, 2, 2),
            DateTime(2024, 2, 3),
            ...List.generate(10, (i) => DateTime(2026, 1, i + 1)),
          ],
        ),
      ];

      // Day before end of Nov -> ineligible
      final nov29 = RecapInsightPayloadBuilder.evaluateEligibility(
        allWatches: watches,
        periodType: WristRecapEnums.monthly,
        month: 11,
        year: 2026,
        config: defaultConfig,
        now: DateTime(2026, 11, 29, 23, 59),
      );
      expect(nov29.isPeriodCompletedOrFinalDay, isFalse);
      expect(nov29.isEligible, isFalse);
      expect(nov29.unlockDate, DateTime(2026, 11, 30));

      // Final day of Nov -> eligible
      final nov30 = RecapInsightPayloadBuilder.evaluateEligibility(
        allWatches: watches,
        periodType: WristRecapEnums.monthly,
        month: 11,
        year: 2026,
        config: defaultConfig,
        now: DateTime(2026, 11, 30, 8, 0),
      );
      expect(nov30.isPeriodCompletedOrFinalDay, isTrue);
      expect(nov30.isEligible, isTrue);

      // Leap year Feb 28 vs Feb 29 (2024)
      final feb28 = RecapInsightPayloadBuilder.evaluateEligibility(
        allWatches: watches,
        periodType: WristRecapEnums.monthly,
        month: 2,
        year: 2024,
        config: defaultConfig,
        now: DateTime(2024, 2, 28),
      );
      expect(feb28.isPeriodCompletedOrFinalDay, isFalse);
      expect(feb28.unlockDate, DateTime(2024, 2, 29));

      final feb29 = RecapInsightPayloadBuilder.evaluateEligibility(
        allWatches: watches,
        periodType: WristRecapEnums.monthly,
        month: 2,
        year: 2024,
        config: defaultConfig,
        now: DateTime(2024, 2, 29),
      );
      expect(feb29.isEligible, isTrue);

      // Annual Dec 30 vs Dec 31
      final dec30 = RecapInsightPayloadBuilder.evaluateEligibility(
        allWatches: watches,
        periodType: WristRecapEnums.annually,
        month: 12,
        year: 2026,
        config: defaultConfig,
        now: DateTime(2026, 12, 30),
      );
      expect(dec30.isPeriodCompletedOrFinalDay, isFalse);
      expect(dec30.unlockDate, DateTime(2026, 12, 31));

      final dec31 = RecapInsightPayloadBuilder.evaluateEligibility(
        allWatches: watches,
        periodType: WristRecapEnums.annually,
        month: 12,
        year: 2026,
        config: defaultConfig,
        now: DateTime(2026, 12, 31),
      );
      expect(dec31.isEligible, isTrue);

      // Unsupported periods
      final rolling = RecapInsightPayloadBuilder.evaluateEligibility(
        allWatches: watches,
        periodType: WristRecapEnums.last30days,
        month: 11,
        year: 2026,
        config: defaultConfig,
        now: DateTime(2026, 12, 10),
      );
      expect(rolling.isSupportedPeriod, isFalse);
      expect(rolling.isEligible, isFalse);
    });

    test('enforces configured min wears threshold', () {
      final watches = [
        _makeWatch(
          manufacturer: 'Seiko',
          model: 'SKX007',
          wearList: [DateTime(2026, 11, 1), DateTime(2026, 11, 2)],
        ),
      ];
      final eval = RecapInsightPayloadBuilder.evaluateEligibility(
        allWatches: watches,
        periodType: WristRecapEnums.monthly,
        month: 11,
        year: 2026,
        config: defaultConfig,
        now: DateTime(2026, 12, 1),
      );
      expect(eval.isPeriodCompletedOrFinalDay, isTrue);
      expect(eval.meetsMinWears, isFalse);
      expect(eval.totalWears, 2);
      expect(eval.minWearsRequired, 3);
      expect(eval.isEligible, isFalse);
    });
  });

  group('RecapInsightPayloadBuilder aggregation & privacy', () {
    test('computes streaks (deduped per day), unworn filtering, statuses, movement, and excludes private fields', () {
      final tudor = _makeWatch(
        manufacturer: 'Tudor',
        model: 'Black Bay 58',
        category: 'Diver',
        movement: 'Mechanical - Automatic',
        primaryColour: 'Black',
        caseDiameter: 39.0,
        caseMaterial: 'Steel',
        favourite: true,
        purchasePrice: 3800,
        serialNumber: 'SECRET-SN-123',
        notes: 'Private collector note',
        nextServiceDue: DateTime(2026, 12, 1),
        wearList: [
          // 3-day streak with duplicate wears on Nov 2
          DateTime(2026, 11, 1, 9, 0),
          DateTime(2026, 11, 2, 8, 0),
          DateTime(2026, 11, 2, 19, 0),
          DateTime(2026, 11, 3, 9, 0),
          // Prior month wears for MoM delta & trend
          DateTime(2026, 10, 5),
          DateTime(2026, 10, 6),
        ],
      );

      final soldSeiko = _makeWatch(
        manufacturer: 'Seiko',
        model: 'SPB143',
        status: WatchStatusEnum.sold.toDbString(),
        category: 'Diver',
        movement: 'Mechanical - Automatic',
        primaryColour: 'Grey',
        caseDiameter: 40.5,
        caseMaterial: 'Steel',
        soldDate: DateTime(2026, 11, 20),
        soldPrice: 950,
        wearList: [
          DateTime(2026, 11, 2, 14, 0), // multi-watch day with Tudor!
          DateTime(2026, 11, 14, 10, 0), // Saturday
        ],
      );

      final loanedGs = _makeWatch(
        manufacturer: 'Grand Seiko',
        model: 'SBGM221',
        status: WatchStatusEnum.onLoan.toDbString(),
        category: 'Dress',
        movement: 'Mechanical - Automatic',
        primaryColour: 'Cream',
        caseDiameter: 39.5,
        caseMaterial: 'Steel',
        purchaseDate: DateTime(2026, 11, 10),
        wearList: [
          DateTime(2026, 11, 15, 11, 0), // Sunday
        ],
      );

      final comebackOmega = _makeWatch(
        manufacturer: 'Omega',
        model: 'Speedmaster',
        category: 'Chronograph',
        movement: 'Mechanical - Manual',
        primaryColour: 'Black',
        caseDiameter: 42.0,
        caseMaterial: 'Steel',
        wearList: [
          DateTime(2026, 5, 1), // 193 days dormant before Nov 10
          DateTime(2026, 11, 10, 9, 0),
        ],
      );

      final unwornInCollection = _makeWatch(
        manufacturer: 'Hamilton',
        model: 'Khaki Field',
        status: WatchStatusEnum.inCollection.toDbString(),
        wearList: [DateTime(2026, 7, 12)],
      );

      final unwornNeverWornInCollection = _makeWatch(
        manufacturer: 'Nomos',
        model: 'Tangente',
        status: WatchStatusEnum.inCollection.toDbString(),
        wearList: [],
      );

      // Should NOT appear in unwornWatches ('On Loan' is ambiguous and excluded)
      final unwornOnLoan = _makeWatch(
        manufacturer: 'Oris',
        model: 'Big Crown',
        status: WatchStatusEnum.onLoan.toDbString(),
        wearList: [DateTime(2026, 8, 1)],
      );
      final wishlistWatch = _makeWatch(
        manufacturer: 'Rolex',
        model: 'Daytona',
        status: WatchStatusEnum.wishlist.toDbString(),
      );
      final archivedWatch = _makeWatch(
        manufacturer: 'Casio',
        model: 'F-91W',
        status: WatchStatusEnum.archived.toDbString(),
        wearList: [DateTime(2026, 11, 18)],
      );
      final deletedWatch = _makeWatch(
        manufacturer: 'Citizen',
        model: 'Promaster',
        isDeleted: true,
        wearList: [DateTime(2026, 11, 19)],
      );

      final all = [
        tudor,
        soldSeiko,
        loanedGs,
        comebackOmega,
        unwornInCollection,
        unwornNeverWornInCollection,
        unwornOnLoan,
        wishlistWatch,
        archivedWatch,
        deletedWatch,
      ];

      final payload = RecapInsightPayloadBuilder.build(
        allWatches: all,
        periodType: WristRecapEnums.monthly,
        month: 11,
        year: 2026,
        locale: 'en-GB',
      );

      expect(payload.periodKey, '2026-11');
      expect(payload.locale, 'en_GB');
      expect(payload.totalWears, 8); // 4 + 2 + 1 + 1 (archived & deleted excluded)

      final data = payload.summaryData;
      expect(data['uniqueWatchesWorn'], 4);
      expect(data['multiWatchDays'], 1); // Nov 2 had Tudor x2 + Seiko x1

      final worn = (data['wornWatches'] as List).cast<Map<String, dynamic>>();
      expect(worn.first['manufacturer'], 'Tudor');
      expect(worn.first['wearCount'], 4);
      expect(worn.first['longestStreakDays'], 3); // Nov 1, 2, 3 (Nov 2 deduped)

      final seikoEntry = worn.firstWhere((w) => w['manufacturer'] == 'Seiko');
      expect(seikoEntry['status'], 'Sold');
      final gsEntry = worn.firstWhere((w) => w['manufacturer'] == 'Grand Seiko');
      expect(gsEntry['status'], 'On Loan');

      // Unworn watches: strictly 'In Collection' — Nomos (never) then Hamilton (2026-07-12);
      // 'On Loan' (Oris) is excluded.
      final unworn = (data['unwornWatches'] as List).cast<Map<String, dynamic>>();
      expect(unworn.length, 2);
      expect(unworn[0]['manufacturer'], 'Nomos');
      expect(unworn[0]['status'], 'In Collection');
      expect(unworn[0]['lastWornDate'], 'never');
      expect(unworn[1]['manufacturer'], 'Hamilton');
      expect(unworn[1]['status'], 'In Collection');
      expect(unworn[1]['lastWornDate'], '2026-07-12');
      expect(unworn[1]['daysSinceLastWorn'], 141);
      expect(unworn.any((w) => w['manufacturer'] == 'Oris'), isFalse);

      // Movement: bought & sold
      final bought = (data['watchesBought'] as List).cast<Map<String, dynamic>>();
      expect(bought.length, 1);
      expect(bought.first['manufacturer'], 'Grand Seiko');
      expect(bought.first['wearsInPeriod'], 1);

      final sold = (data['watchesSold'] as List).cast<Map<String, dynamic>>();
      expect(sold.length, 1);
      expect(sold.first['manufacturer'], 'Seiko');
      expect(sold.first['wearsInPeriod'], 2);

      // Comeback watch
      final comeback = data['comebackWatch'] as Map<String, dynamic>;
      expect(comeback['manufacturer'], 'Omega');
      expect(comeback['dormancyDays'], 193);

      // Taste profile
      final taste = data['tasteProfile'] as Map<String, dynamic>;
      expect(taste['weightedAverageCaseDiameterMm'], isA<double>());
      expect(taste['dominantCaseMaterial'], 'Steel');
      expect((taste['movementFamilySplit'] as Map)['mechanicalPercent'], 100.0);

      // Hard privacy exclusions
      final encoded = jsonEncode(data);
      expect(encoded, isNot(contains('SECRET-SN-123')));
      expect(encoded, isNot(contains('Private collector note')));
      expect(encoded, isNot(contains('purchasePrice')));
      expect(encoded, isNot(contains('soldPrice')));
      expect(encoded, isNot(contains('nextServiceDue')));
      expect(encoded, isNot(contains('3800')));
      expect(encoded, isNot(contains('950')));

      // Determinism: reversed watch order produces identical inputHash
      final reversedPayload = RecapInsightPayloadBuilder.build(
        allWatches: all.reversed.toList(),
        periodType: WristRecapEnums.monthly,
        month: 11,
        year: 2026,
        locale: 'en-GB',
      );
      expect(reversedPayload.inputHash, payload.inputHash);

      // Adding 1 wear changes inputHash
      tudor.wearList.add(DateTime(2026, 11, 25));
      final mutatedPayload = RecapInsightPayloadBuilder.build(
        allWatches: all,
        periodType: WristRecapEnums.monthly,
        month: 11,
        year: 2026,
        locale: 'en-GB',
      );
      expect(mutatedPayload.inputHash, isNot(payload.inputHash));
    });

    test('builds 6-month recentTrend across year rollover and omits when no prior history exists', () {
      final w = _makeWatch(
        manufacturer: 'Tudor',
        model: 'BB58',
        category: 'Diver',
        wearList: [
          DateTime(2025, 6, 15), // 7 months prior -> outside 6-month window
          DateTime(2025, 8, 10),
          DateTime(2025, 11, 5),
          DateTime(2025, 12, 20),
          DateTime(2026, 1, 2),
          DateTime(2026, 1, 3),
          DateTime(2026, 1, 4),
        ],
      );

      final jan2026 = RecapInsightPayloadBuilder.build(
        allWatches: [w],
        periodType: WristRecapEnums.monthly,
        month: 1,
        year: 2026,
      );

      final trend =
          (jan2026.summaryData['recentTrend'] as List).cast<Map<String, dynamic>>();
      expect(trend.map((e) => e['m']).toList(), ['2025-08', '2025-11', '2025-12']);
      expect(trend.last['topWatch'], 'Tudor BB58');
      expect(trend.last['topCat'], 'Diver');

      // No prior history -> recentTrend omitted cleanly
      final brandNewWatch = _makeWatch(
        manufacturer: 'Omega',
        model: 'Aqua Terra',
        wearList: [
          DateTime(2026, 1, 1),
          DateTime(2026, 1, 2),
          DateTime(2026, 1, 3),
        ],
      );
      final noPrior = RecapInsightPayloadBuilder.build(
        allWatches: [brandNewWatch],
        periodType: WristRecapEnums.monthly,
        month: 1,
        year: 2026,
      );
      expect(noPrior.summaryData.containsKey('recentTrend'), isFalse);
      expect(noPrior.summaryData.containsKey('previousPeriodDelta'), isFalse);
    });

    test('builds annual seasonality and previousYearSummary for annual recaps', () {
      final tudor = _makeWatch(
        manufacturer: 'Tudor',
        model: 'BB58',
        category: 'Diver',
        wearList: [
          DateTime(2025, 3, 10),
          DateTime(2025, 3, 11),
          DateTime(2026, 1, 5),
          DateTime(2026, 7, 10),
          DateTime(2026, 7, 11),
        ],
      );
      final nomos = _makeWatch(
        manufacturer: 'Nomos',
        model: 'Orion',
        category: 'Dress',
        wearList: [DateTime(2026, 12, 1), DateTime(2026, 12, 2)],
      );

      final annual = RecapInsightPayloadBuilder.build(
        allWatches: [tudor, nomos],
        periodType: WristRecapEnums.annually,
        month: 12,
        year: 2026,
      );

      expect(annual.periodKey, '2026');
      final seasonality = (annual.summaryData['annualSeasonality'] as List)
          .cast<Map<String, dynamic>>();
      expect(seasonality.map((m) => m['month']).toList(), [1, 7, 12]);
      expect(seasonality.last['topWatch'], 'Nomos Orion');

      final prevYear =
          annual.summaryData['previousYearSummary'] as Map<String, dynamic>;
      expect(prevYear['year'], 2025);
      expect(prevYear['totalWears'], 2);
      expect(prevYear['topBrand'], 'Tudor');
    });
  });
}
