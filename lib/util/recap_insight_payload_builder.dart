import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:wristcheck/model/ai_recap_config.dart';
import 'package:wristcheck/model/enums/movement_enum.dart';
import 'package:wristcheck/model/enums/watch_status_enum.dart';
import 'package:wristcheck/model/enums/wrist_recap_enums.dart';
import 'package:wristcheck/model/watches.dart';

@immutable
class RecapEligibilityResult {
  const RecapEligibilityResult({
    required this.isSupportedPeriod,
    required this.isPeriodCompletedOrFinalDay,
    required this.unlockDate,
    required this.totalWears,
    required this.minWearsRequired,
  });

  final bool isSupportedPeriod;
  final bool isPeriodCompletedOrFinalDay;
  final DateTime? unlockDate;
  final int totalWears;
  final int minWearsRequired;

  bool get meetsMinWears => totalWears >= minWearsRequired;

  bool get isEligible =>
      isSupportedPeriod && isPeriodCompletedOrFinalDay && meetsMinWears;
}

@immutable
class RecapConsolidatedPayload {
  const RecapConsolidatedPayload({
    required this.periodType,
    required this.periodKey,
    required this.locale,
    required this.totalWears,
    required this.summaryData,
    required this.inputHash,
  });

  final WristRecapEnums periodType;
  final String periodKey;
  final String locale;
  final int totalWears;
  final Map<String, dynamic> summaryData;
  final String inputHash;

  String get periodTypeKey =>
      periodType == WristRecapEnums.annually ? 'annually' : 'monthly';
}

/// Pure-Dart aggregator that builds the consolidated JSON payload and
/// deterministic SHA-256 `inputHash` for Monthly & Annual AI WristRecap insights.
///
/// Privacy guarantees: never serializes financial values (`purchasePrice`,
/// `soldPrice`, `value`), `serialNumber`, `notes`, dealer/buyer names,
/// servicing dates, or accuracy measurements.
class RecapInsightPayloadBuilder {
  static const int maxWornWatches = 20;
  static const int maxUnwornWatches = 20;
  static const int maxTrendMonths = 6;
  static const int monthlyComebackThresholdDays = 45;
  static const int annualComebackThresholdDays = 120;

  static bool isSupportedPeriod(WristRecapEnums periodType) {
    return periodType == WristRecapEnums.monthly ||
        periodType == WristRecapEnums.annually;
  }

  static String formatPeriodKey(
    WristRecapEnums periodType, {
    required int month,
    required int year,
  }) {
    if (periodType == WristRecapEnums.annually) {
      return year.toString().padLeft(4, '0');
    }
    return '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}';
  }

  static String normalizeLocaleTag(String? rawLocale) {
    if (rawLocale == null || rawLocale.trim().isEmpty) return 'en';
    final cleaned = rawLocale.trim().replaceAll('-', '_');
    final parts = cleaned.split('_');
    if (parts.length >= 2 && parts[1].isNotEmpty) {
      return '${parts[0].toLowerCase()}_${parts[1].toUpperCase()}';
    }
    return parts[0].toLowerCase();
  }

  static int daysInMonth(int year, int month) {
    return DateTime(year, month + 1, 0).day;
  }

  static int daysInYear(int year) {
    final isLeap = (year % 4 == 0 && year % 100 != 0) || (year % 400 == 0);
    return isLeap ? 366 : 365;
  }

  /// Evaluates whether [periodType]/[month]/[year] is eligible to generate an AI Recap
  /// based on local [now] (completed period or final day of period) and configured min wears.
  static RecapEligibilityResult evaluateEligibility({
    required List<Watches> allWatches,
    required WristRecapEnums periodType,
    required int month,
    required int year,
    required AiRecapConfig config,
    DateTime? now,
  }) {
    final minWears = config.minWearsForPeriod(periodType);
    if (!isSupportedPeriod(periodType)) {
      return RecapEligibilityResult(
        isSupportedPeriod: false,
        isPeriodCompletedOrFinalDay: false,
        unlockDate: null,
        totalWears: 0,
        minWearsRequired: minWears,
      );
    }

    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final DateTime unlockDate = periodType == WristRecapEnums.annually
        ? DateTime(year, 12, 31)
        : DateTime(year, month, daysInMonth(year, month));

    final bool isCompletedOrFinalDay = !today.isBefore(unlockDate);

    final activeWatches = _filterNonArchived(allWatches);
    int totalWears = 0;
    for (final w in activeWatches) {
      totalWears += _wearsInPeriod(w, periodType, month, year).length;
    }

    return RecapEligibilityResult(
      isSupportedPeriod: true,
      isPeriodCompletedOrFinalDay: isCompletedOrFinalDay,
      unlockDate: unlockDate,
      totalWears: totalWears,
      minWearsRequired: minWears,
    );
  }

  /// Builds the consolidated summary payload and deterministic SHA-256 `inputHash`.
  static RecapConsolidatedPayload build({
    required List<Watches> allWatches,
    required WristRecapEnums periodType,
    required int month,
    required int year,
    String locale = 'en',
  }) {
    if (!isSupportedPeriod(periodType)) {
      throw ArgumentError(
        'RecapInsightPayloadBuilder only supports monthly and annually periods.',
      );
    }

    final normalizedLocale = normalizeLocaleTag(locale);
    final periodKey = formatPeriodKey(periodType, month: month, year: year);
    final periodStart = periodType == WristRecapEnums.annually
        ? DateTime(year, 1, 1)
        : DateTime(year, month, 1);
    final periodEnd = periodType == WristRecapEnums.annually
        ? DateTime(year, 12, 31, 23, 59, 59)
        : DateTime(year, month, daysInMonth(year, month), 23, 59, 59);
    final periodEndDay = DateTime(periodEnd.year, periodEnd.month, periodEnd.day);
    final totalDaysInPeriod = periodType == WristRecapEnums.annually
        ? daysInYear(year)
        : daysInMonth(year, month);

    final nonArchived = _filterNonArchived(allWatches);

    // 1. Collect wears in period per watch + global daily wear counts
    final List<_WornWatchEntry> wornEntries = [];
    final Map<DateTime, int> dailyTotalWearCounts = {};
    final Map<String, int> weekdayWatchCounts = {};
    final Map<String, int> weekendWatchCounts = {};
    int totalWears = 0;
    int weekdayWears = 0;
    int weekendWears = 0;

    for (final watch in nonArchived) {
      final wears = _wearsInPeriod(watch, periodType, month, year);
      if (wears.isEmpty) continue;

      totalWears += wears.length;
      final label = _watchLabel(watch);
      final streak = computeLongestStreakInPeriod(wears);
      wornEntries.add(
        _WornWatchEntry(
          watch: watch,
          wears: wears,
          longestStreakDays: streak,
        ),
      );

      for (final d in wears) {
        final dayKey = DateTime(d.year, d.month, d.day);
        dailyTotalWearCounts[dayKey] = (dailyTotalWearCounts[dayKey] ?? 0) + 1;
        final isWeekend =
            d.weekday == DateTime.saturday || d.weekday == DateTime.sunday;
        if (isWeekend) {
          weekendWears++;
          weekendWatchCounts[label] = (weekendWatchCounts[label] ?? 0) + 1;
        } else {
          weekdayWears++;
          weekdayWatchCounts[label] = (weekdayWatchCounts[label] ?? 0) + 1;
        }
      }
    }

    // Deterministic sort: count DESC, manufacturer ASC, model ASC
    wornEntries.sort((a, b) {
      final cmp = b.wears.length.compareTo(a.wears.length);
      if (cmp != 0) return cmp;
      final mCmp = a.watch.manufacturer
          .toLowerCase()
          .compareTo(b.watch.manufacturer.toLowerCase());
      if (mCmp != 0) return mCmp;
      return a.watch.model.toLowerCase().compareTo(b.watch.model.toLowerCase());
    });

    final int uniqueWatchesWorn = wornEntries.length;
    final int daysWithAnyWear = dailyTotalWearCounts.length;
    final int untrackedDays =
        (totalDaysInPeriod - daysWithAnyWear).clamp(0, totalDaysInPeriod);
    final int multiWatchDays =
        dailyTotalWearCounts.values.where((count) => count >= 2).length;

    // 2. Worn watches list (capped at maxWornWatches)
    final topWorn = wornEntries.take(maxWornWatches).map((entry) {
      final w = entry.watch;
      final count = entry.wears.length;
      final share = _round1(totalWears > 0 ? (count / totalWears) * 100 : 0);
      final status = _safe(() => w.status);
      final category = _safe(() => w.category);
      final movement = _safe(() => w.movement);
      final primaryColour = _safe(() => w.primaryColour);
      final secondaryColour = _safe(() => w.secondaryColour);
      final caseDiameter = _safe(() => w.caseDiameter);
      final caseMaterial = _safe(() => w.caseMaterial);
      final map = <String, dynamic>{
        'manufacturer': w.manufacturer.trim(),
        'model': w.model.trim(),
        'wearCount': count,
        'sharePercent': share,
        'status': WatchStatusEnumExtension.fromDbString(status).toDbString(),
        'favourite': _safe(() => w.favourite) ?? false,
        'longestStreakDays': entry.longestStreakDays,
      };
      if (_isFieldPopulated(category)) map['category'] = category!.trim();
      if (_isFieldPopulated(movement)) map['movement'] = movement!.trim();
      if (_isFieldPopulated(primaryColour)) {
        map['primaryColour'] = primaryColour!.trim();
      }
      if (_isFieldPopulated(secondaryColour)) {
        map['secondaryColour'] = secondaryColour!.trim();
      }
      if (caseDiameter != null && caseDiameter > 0) {
        map['caseDiameter'] = _round1(caseDiameter);
      }
      if (_isFieldPopulated(caseMaterial)) {
        map['caseMaterial'] = caseMaterial!.trim();
      }
      return map;
    }).toList();

    final int otherWornWatchesCount =
        (wornEntries.length - topWorn.length).clamp(0, wornEntries.length);

    // 3. Aggregate breakdowns + completeness flags
    final Map<String, int> brandCounts = {};
    final Map<String, int> categoryCounts = {};
    final Map<String, int> movementCounts = {};
    final Map<String, int> colourCounts = {};
    final Map<String, int> statusCounts = {};
    final Map<String, int> materialCounts = {};

    bool categoriesComplete = true;
    bool coloursComplete = true;
    bool statusComplete = true;

    double diameterWeightedSum = 0;
    int diameterWearCount = 0;
    int materialWearCount = 0;
    int movementWearCount = 0;
    int mechanicalWears = 0;
    int quartzWears = 0;
    int smartwatchWears = 0;
    int otherMovementWears = 0;

    for (final entry in wornEntries) {
      final w = entry.watch;
      final c = entry.wears.length;
      final category = _safe(() => w.category);
      final primaryColour = _safe(() => w.primaryColour);
      final secondaryColour = _safe(() => w.secondaryColour);
      final status = _safe(() => w.status);
      final movement = _safe(() => w.movement);
      final caseDiameter = _safe(() => w.caseDiameter);
      final caseMaterial = _safe(() => w.caseMaterial);

      final brand = w.manufacturer.trim();
      if (brand.isNotEmpty) {
        brandCounts[brand] = (brandCounts[brand] ?? 0) + c;
      }

      if (_isFieldPopulated(category)) {
        final cat = category!.trim();
        categoryCounts[cat] = (categoryCounts[cat] ?? 0) + c;
      } else {
        categoriesComplete = false;
      }

      if (_isFieldPopulated(primaryColour) ||
          _isFieldPopulated(secondaryColour)) {
        if (_isFieldPopulated(primaryColour)) {
          final p = primaryColour!.trim();
          colourCounts[p] = (colourCounts[p] ?? 0) + c;
        }
        if (_isFieldPopulated(secondaryColour)) {
          final s = secondaryColour!.trim();
          colourCounts[s] = (colourCounts[s] ?? 0) + c;
        }
      } else {
        coloursComplete = false;
      }

      if (!_isFieldPopulated(status)) {
        statusComplete = false;
      }
      final statusStr =
          WatchStatusEnumExtension.fromDbString(status).toDbString();
      statusCounts[statusStr] = (statusCounts[statusStr] ?? 0) + c;

      if (_isFieldPopulated(movement)) {
        final mov = movement!.trim();
        movementCounts[mov] = (movementCounts[mov] ?? 0) + c;
        movementWearCount += c;
        final movEnum = MovementEnumLocalization.fromDbString(mov);
        switch (movEnum) {
          case MovementEnum.mechanical:
          case MovementEnum.automatic:
          case MovementEnum.tourbillon:
          case MovementEnum.springdrive:
            mechanicalWears += c;
            break;
          case MovementEnum.analogue_quartz:
          case MovementEnum.digital_quartz:
          case MovementEnum.ana_digi_quartz:
          case MovementEnum.solar:
          case MovementEnum.mechaquartz:
          case MovementEnum.kinetic:
          case MovementEnum.tuning_fork:
            quartzWears += c;
            break;
          case MovementEnum.smartwatch:
            smartwatchWears += c;
            break;
          case MovementEnum.other:
          case MovementEnum.blank:
            otherMovementWears += c;
            break;
        }
      }

      if (caseDiameter != null && caseDiameter > 0) {
        diameterWeightedSum += caseDiameter * c;
        diameterWearCount += c;
      }

      if (_isFieldPopulated(caseMaterial)) {
        final mat = caseMaterial!.trim();
        materialCounts[mat] = (materialCounts[mat] ?? 0) + c;
        materialWearCount += c;
      }
    }

    // 4. Unworn active watches (strictly 'In Collection' with 0 wears in period;
    // 'On Loan' is excluded because users may use it for watches borrowed from others
    // or lent out, making "wear it again" spotlights invalid).
    final Set<Watches> wornWatchSet = wornEntries.map((e) => e.watch).toSet();
    final List<_UnwornWatchEntry> unwornEntries = [];
    int activeInCollectionSize = 0;
    int activeInCollectionWorn = 0;

    for (final w in nonArchived) {
      final statusEnum =
          WatchStatusEnumExtension.fromDbString(_safe(() => w.status));
      if (statusEnum != WatchStatusEnum.inCollection) continue;

      activeInCollectionSize++;
      if (wornWatchSet.contains(w)) {
        activeInCollectionWorn++;
        continue;
      }

      DateTime? lastWornBeforeEnd;
      for (final d in _safeWearList(w)) {
        if (!d.isAfter(periodEnd)) {
          if (lastWornBeforeEnd == null || d.isAfter(lastWornBeforeEnd)) {
            lastWornBeforeEnd = d;
          }
        }
      }

      final int? daysSinceLastWorn = lastWornBeforeEnd == null
          ? null
          : periodEndDay
              .difference(DateTime(
                lastWornBeforeEnd.year,
                lastWornBeforeEnd.month,
                lastWornBeforeEnd.day,
              ))
              .inDays
              .clamp(0, 99999);

      unwornEntries.add(
        _UnwornWatchEntry(
          watch: w,
          statusDb: statusEnum.toDbString(),
          lastWorn: lastWornBeforeEnd,
          daysSinceLastWorn: daysSinceLastWorn,
        ),
      );
    }

    // Longest-unworn first (never-worn first, then largest daysSinceLastWorn)
    unwornEntries.sort((a, b) {
      if (a.daysSinceLastWorn == null && b.daysSinceLastWorn != null) {
        return -1;
      }
      if (a.daysSinceLastWorn != null && b.daysSinceLastWorn == null) {
        return 1;
      }
      if (a.daysSinceLastWorn != null && b.daysSinceLastWorn != null) {
        final cmp = b.daysSinceLastWorn!.compareTo(a.daysSinceLastWorn!);
        if (cmp != 0) return cmp;
      }
      final mCmp = a.watch.manufacturer
          .toLowerCase()
          .compareTo(b.watch.manufacturer.toLowerCase());
      if (mCmp != 0) return mCmp;
      return a.watch.model.toLowerCase().compareTo(b.watch.model.toLowerCase());
    });

    final unwornList = unwornEntries.take(maxUnwornWatches).map((e) {
      final map = <String, dynamic>{
        'manufacturer': e.watch.manufacturer.trim(),
        'model': e.watch.model.trim(),
        'status': e.statusDb,
        'favourite': _safe(() => e.watch.favourite) ?? false,
        'lastWornDate': e.lastWorn == null ? 'never' : _formatIsoDate(e.lastWorn!),
      };
      if (e.daysSinceLastWorn != null) {
        map['daysSinceLastWorn'] = e.daysSinceLastWorn;
      }
      return map;
    }).toList();

    // 5. Collection movement: watches bought & sold in period
    final List<Map<String, dynamic>> watchesBought = [];
    final List<Map<String, dynamic>> watchesSold = [];
    for (final w in nonArchived) {
      final wearsCount = _wearsInPeriod(w, periodType, month, year).length;
      final purchaseDate = _safe(() => w.purchaseDate);
      final soldDate = _safe(() => w.soldDate);
      if (purchaseDate != null &&
          _isDateInPeriod(purchaseDate, periodType, month, year)) {
        watchesBought.add({
          'manufacturer': w.manufacturer.trim(),
          'model': w.model.trim(),
          'purchaseDate': _formatIsoDate(purchaseDate),
          'wearsInPeriod': wearsCount,
          'sharePercent':
              _round1(totalWears > 0 ? (wearsCount / totalWears) * 100 : 0),
        });
      }
      if (soldDate != null &&
          _isDateInPeriod(soldDate, periodType, month, year)) {
        watchesSold.add({
          'manufacturer': w.manufacturer.trim(),
          'model': w.model.trim(),
          'soldDate': _formatIsoDate(soldDate),
          'wearsInPeriod': wearsCount,
        });
      }
    }
    watchesBought.sort((a, b) => (a['purchaseDate'] as String)
        .compareTo(b['purchaseDate'] as String));
    watchesSold.sort(
        (a, b) => (a['soldDate'] as String).compareTo(b['soldDate'] as String));

    // 6. Rotation diversity & concentration
    final double collectionCoveragePercent = activeInCollectionSize > 0
        ? _round1((activeInCollectionWorn / activeInCollectionSize) * 100)
        : 0;
    final double topWatchSharePercent = wornEntries.isNotEmpty && totalWears > 0
        ? _round1((wornEntries.first.wears.length / totalWears) * 100)
        : 0;
    final int top3Wears =
        wornEntries.take(3).fold<int>(0, (sum, e) => sum + e.wears.length);
    final double top3SharePercent =
        totalWears > 0 ? _round1((top3Wears / totalWears) * 100) : 0;

    // 7. Comeback Watch (longest dormancy broken in this period)
    final int comebackThreshold = periodType == WristRecapEnums.annually
        ? annualComebackThresholdDays
        : monthlyComebackThresholdDays;
    Map<String, dynamic>? comebackWatch;
    int maxDormancyDays = -1;

    for (final entry in wornEntries) {
      final sortedPeriodWears = List<DateTime>.from(entry.wears)..sort();
      final firstWearInPeriod = sortedPeriodWears.first;
      DateTime? lastPriorWear;
      for (final d in _safeWearList(entry.watch)) {
        if (d.isBefore(periodStart)) {
          if (lastPriorWear == null || d.isAfter(lastPriorWear)) {
            lastPriorWear = d;
          }
        }
      }
      if (lastPriorWear == null) continue;
      final gapDays = DateTime(
        firstWearInPeriod.year,
        firstWearInPeriod.month,
        firstWearInPeriod.day,
      )
          .difference(DateTime(
            lastPriorWear.year,
            lastPriorWear.month,
            lastPriorWear.day,
          ))
          .inDays;
      if (gapDays >= comebackThreshold && gapDays > maxDormancyDays) {
        maxDormancyDays = gapDays;
        comebackWatch = {
          'manufacturer': entry.watch.manufacturer.trim(),
          'model': entry.watch.model.trim(),
          'dormancyDays': gapDays,
          'previousWearDate': _formatIsoDate(lastPriorWear),
          'wearsInPeriod': entry.wears.length,
        };
      }
    }

    // 8. Previous period comparison & multi-period evolution
    final Map<String, dynamic>? previousPeriodDelta = _buildPreviousPeriodDelta(
      nonArchived: nonArchived,
      periodType: periodType,
      month: month,
      year: year,
      currentTotalWears: totalWears,
      currentUniqueWatches: uniqueWatchesWorn,
    );

    final List<Map<String, dynamic>> recentTrend =
        periodType == WristRecapEnums.monthly
            ? _buildRecentMonthlyTrend(nonArchived, month: month, year: year)
            : const [];

    final Map<String, dynamic>? ytdMilestones =
        periodType == WristRecapEnums.monthly
            ? _buildYtdMilestones(
                nonArchived,
                month: month,
                year: year,
                currentTotalWears: totalWears,
                currentUniqueWatches: uniqueWatchesWorn,
                currentTopWatch: wornEntries.isNotEmpty
                    ? _watchLabel(wornEntries.first.watch)
                    : null,
              )
            : null;

    final Map<String, dynamic>? previousYearSummary =
        periodType == WristRecapEnums.annually
            ? _buildPreviousYearSummary(
                nonArchived,
                previousYear: year - 1,
                activeInCollectionSize: activeInCollectionSize,
              )
            : null;

    final List<Map<String, dynamic>> annualSeasonality =
        periodType == WristRecapEnums.annually
            ? _buildAnnualSeasonality(nonArchived, year: year)
            : const [];

    // 9. Physical taste profile (only include populated signals >= 50% of wears)
    final Map<String, dynamic> tasteProfile = {};
    if (totalWears > 0 && diameterWearCount >= (totalWears * 0.5)) {
      tasteProfile['weightedAverageCaseDiameterMm'] =
          _round1(diameterWeightedSum / diameterWearCount);
    }
    if (totalWears > 0 && movementWearCount >= (totalWears * 0.5)) {
      tasteProfile['movementFamilySplit'] = {
        'mechanicalPercent':
            _round1((mechanicalWears / movementWearCount) * 100),
        'quartzPercent': _round1((quartzWears / movementWearCount) * 100),
        if (smartwatchWears > 0)
          'smartwatchPercent':
              _round1((smartwatchWears / movementWearCount) * 100),
        if (otherMovementWears > 0)
          'otherPercent':
              _round1((otherMovementWears / movementWearCount) * 100),
      };
    }
    if (totalWears > 0 &&
        materialWearCount >= (totalWears * 0.5) &&
        materialCounts.isNotEmpty) {
      final sortedMat = _sortedBreakdown(materialCounts, materialWearCount);
      tasteProfile['dominantCaseMaterial'] = sortedMat.first['name'];
    }

    final summaryData = <String, dynamic>{
      'periodType':
          periodType == WristRecapEnums.annually ? 'annually' : 'monthly',
      'periodKey': periodKey,
      'daysInPeriod': totalDaysInPeriod,
      'totalWears': totalWears,
      'uniqueWatchesWorn': uniqueWatchesWorn,
      'daysWithAnyWear': daysWithAnyWear,
      'untrackedDays': untrackedDays,
      'multiWatchDays': multiWatchDays,
      'wornWatches': topWorn,
      if (otherWornWatchesCount > 0)
        'otherWornWatchesCount': otherWornWatchesCount,
      'topBrands': _sortedBreakdown(brandCounts, totalWears, limit: 10),
      'topCategories': _sortedBreakdown(categoryCounts, totalWears, limit: 10),
      'topMovements': _sortedBreakdown(movementCounts, totalWears, limit: 8),
      'topColours': _sortedBreakdown(
        colourCounts,
        colourCounts.values.fold<int>(0, (s, v) => s + v),
        limit: 8,
      ),
      'statusBreakdown': _sortedBreakdown(statusCounts, totalWears, limit: 8),
      'completeness': {
        'categoriesComplete': categoriesComplete,
        'coloursComplete': coloursComplete,
        'statusComplete': statusComplete,
      },
      'unwornWatches': unwornList,
      'totalUnwornActiveCount': unwornEntries.length,
      'rotationDiversity': {
        'activeCollectionSize': activeInCollectionSize,
        'collectionCoveragePercent': collectionCoveragePercent,
        'topWatchSharePercent': topWatchSharePercent,
        'top3SharePercent': top3SharePercent,
      },
      'weekdayVsWeekend': {
        'weekdayWears': weekdayWears,
        'weekendWears': weekendWears,
        if (_topKey(weekdayWatchCounts) != null)
          'topWeekdayWatch': _topKey(weekdayWatchCounts),
        if (_topKey(weekendWatchCounts) != null)
          'topWeekendWatch': _topKey(weekendWatchCounts),
      },
      if (watchesBought.isNotEmpty) 'watchesBought': watchesBought,
      if (watchesSold.isNotEmpty) 'watchesSold': watchesSold,
      if (comebackWatch != null) 'comebackWatch': comebackWatch,
      if (previousPeriodDelta != null)
        'previousPeriodDelta': previousPeriodDelta,
      if (recentTrend.isNotEmpty) 'recentTrend': recentTrend,
      if (ytdMilestones != null) 'ytdMilestones': ytdMilestones,
      if (previousYearSummary != null)
        'previousYearSummary': previousYearSummary,
      if (annualSeasonality.isNotEmpty) 'annualSeasonality': annualSeasonality,
      if (tasteProfile.isNotEmpty) 'tasteProfile': tasteProfile,
    };

    final inputHash = computeDeterministicHash(summaryData);

    return RecapConsolidatedPayload(
      periodType: periodType,
      periodKey: periodKey,
      locale: normalizedLocale,
      totalWears: totalWears,
      summaryData: summaryData,
      inputHash: inputHash,
    );
  }

  /// Computes the longest consecutive-day wear streak from a list of wear timestamps.
  /// Multiple wears on the same calendar day are deduplicated to 1 day.
  static int computeLongestStreakInPeriod(List<DateTime> wears) {
    if (wears.isEmpty) return 0;
    final uniqueDays = wears
        .map((d) => DateTime.utc(d.year, d.month, d.day))
        .toSet()
        .toList()
      ..sort();

    int longest = 1;
    int current = 1;
    for (int i = 1; i < uniqueDays.length; i++) {
      final diffDays = uniqueDays[i].difference(uniqueDays[i - 1]).inDays;
      if (diffDays == 1) {
        current++;
        if (current > longest) longest = current;
      } else if (diffDays > 1) {
        current = 1;
      }
    }
    return longest;
  }

  /// Computes a canonical SHA-256 hex digest with recursively sorted map keys.
  static String computeDeterministicHash(Map<String, dynamic> data) {
    final canonical = _canonicalize(data);
    final encoded = jsonEncode(canonical);
    return sha256.convert(utf8.encode(encoded)).toString();
  }

  static dynamic _canonicalize(dynamic value) {
    if (value is Map) {
      final sortedKeys = value.keys.map((k) => k.toString()).toList()..sort();
      return <String, dynamic>{
        for (final k in sortedKeys) k: _canonicalize(value[k]),
      };
    }
    if (value is List) {
      return value.map(_canonicalize).toList();
    }
    return value;
  }

  static T? _safe<T>(T? Function() reader) {
    try {
      return reader();
    } catch (_) {
      return null;
    }
  }

  static List<DateTime> _safeWearList(Watches watch) {
    return _safe(() => watch.wearList) ?? const [];
  }

  static List<Watches> _filterNonArchived(List<Watches> allWatches) {
    return allWatches.where((w) {
      if (_safe(() => w.isDeleted) == true) return false;
      return _safe(() => w.status) != WatchStatusEnum.archived.toDbString();
    }).toList();
  }

  static List<DateTime> _wearsInPeriod(
    Watches watch,
    WristRecapEnums periodType,
    int month,
    int year,
  ) {
    return _safeWearList(watch)
        .where((d) => _isDateInPeriod(d, periodType, month, year))
        .toList();
  }

  static bool _isDateInPeriod(
    DateTime date,
    WristRecapEnums periodType,
    int month,
    int year,
  ) {
    if (periodType == WristRecapEnums.annually) {
      return date.year == year;
    }
    return date.year == year && date.month == month;
  }

  static bool _isFieldPopulated(String? value) {
    if (value == null) return false;
    final trimmed = value.trim();
    return trimmed.isNotEmpty &&
        trimmed != 'Not Entered' &&
        trimmed != 'Not Selected';
  }

  static String _watchLabel(Watches w) =>
      '${w.manufacturer.trim()} ${w.model.trim()}'.trim();

  static String _formatIsoDate(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  static double _round1(double value) =>
      (value * 10).roundToDouble() / 10.0;

  static List<Map<String, dynamic>> _sortedBreakdown(
    Map<String, int> counts,
    int denominator, {
    int limit = 10,
  }) {
    final entries = counts.entries.toList()
      ..sort((a, b) {
        final cmp = b.value.compareTo(a.value);
        if (cmp != 0) return cmp;
        return a.key.toLowerCase().compareTo(b.key.toLowerCase());
      });
    return entries.take(limit).map((e) {
      return {
        'name': e.key,
        'count': e.value,
        'sharePercent':
            _round1(denominator > 0 ? (e.value / denominator) * 100 : 0),
      };
    }).toList();
  }

  static String? _topKey(Map<String, int> counts) {
    if (counts.isEmpty) return null;
    final entries = counts.entries.toList()
      ..sort((a, b) {
        final cmp = b.value.compareTo(a.value);
        if (cmp != 0) return cmp;
        return a.key.toLowerCase().compareTo(b.key.toLowerCase());
      });
    return entries.first.key;
  }

  static Map<String, dynamic>? _buildPreviousPeriodDelta({
    required List<Watches> nonArchived,
    required WristRecapEnums periodType,
    required int month,
    required int year,
    required int currentTotalWears,
    required int currentUniqueWatches,
  }) {
    int prevYear = year;
    int prevMonth = month;
    if (periodType == WristRecapEnums.annually) {
      prevYear = year - 1;
    } else {
      if (month == 1) {
        prevMonth = 12;
        prevYear = year - 1;
      } else {
        prevMonth = month - 1;
      }
    }

    int prevWears = 0;
    int prevUnique = 0;
    String? prevTopWatch;
    int prevTopCount = 0;

    for (final w in nonArchived) {
      final c = _wearsInPeriod(w, periodType, prevMonth, prevYear).length;
      if (c > 0) {
        prevWears += c;
        prevUnique++;
        final label = _watchLabel(w);
        if (c > prevTopCount ||
            (c == prevTopCount &&
                prevTopWatch != null &&
                label.toLowerCase().compareTo(prevTopWatch.toLowerCase()) <
                    0)) {
          prevTopCount = c;
          prevTopWatch = label;
        }
      }
    }

    if (prevWears == 0) return null;

    return {
      'previousPeriodKey':
          formatPeriodKey(periodType, month: prevMonth, year: prevYear),
      'previousTotalWears': prevWears,
      'wearDelta': currentTotalWears - prevWears,
      'uniqueWatchesDelta': currentUniqueWatches - prevUnique,
      if (prevTopWatch != null) 'previousTopWatch': prevTopWatch,
    };
  }

  /// Builds up to [maxTrendMonths] prior months' compact trend snapshots
  /// ordered chronologically (oldest -> most recent prior month).
  static List<Map<String, dynamic>> _buildRecentMonthlyTrend(
    List<Watches> nonArchived, {
    required int month,
    required int year,
  }) {
    final List<Map<String, dynamic>> trend = [];

    for (int offset = maxTrendMonths; offset >= 1; offset--) {
      final target = DateTime(year, month - offset, 1);
      final tYear = target.year;
      final tMonth = target.month;

      int mWears = 0;
      int mUnique = 0;
      String? topWatch;
      int topWatchCount = 0;
      final Map<String, int> catCounts = {};

      for (final w in nonArchived) {
        final c = _wearsInPeriod(w, WristRecapEnums.monthly, tMonth, tYear)
            .length;
        if (c == 0) continue;
        mWears += c;
        mUnique++;
        final label = _watchLabel(w);
        if (c > topWatchCount ||
            (c == topWatchCount &&
                topWatch != null &&
                label.toLowerCase().compareTo(topWatch.toLowerCase()) < 0)) {
          topWatchCount = c;
          topWatch = label;
        }
        final category = _safe(() => w.category);
        if (_isFieldPopulated(category)) {
          final cat = category!.trim();
          catCounts[cat] = (catCounts[cat] ?? 0) + c;
        }
      }

      if (mWears == 0) continue;

      final entry = <String, dynamic>{
        'm': formatPeriodKey(
          WristRecapEnums.monthly,
          month: tMonth,
          year: tYear,
        ),
        'wears': mWears,
        'unique': mUnique,
        if (topWatch != null) 'topWatch': topWatch,
        'topShare': ((topWatchCount / mWears) * 100).round(),
      };
      final topCat = _topKey(catCounts);
      if (topCat != null) entry['topCat'] = topCat;
      trend.add(entry);
    }

    return trend;
  }

  static Map<String, dynamic>? _buildYtdMilestones(
    List<Watches> nonArchived, {
    required int month,
    required int year,
    required int currentTotalWears,
    required int currentUniqueWatches,
    required String? currentTopWatch,
  }) {
    if (month <= 1 || currentTotalWears == 0) return null;

    int maxPriorWears = 0;
    int maxPriorUnique = 0;
    int priorActiveMonths = 0;
    int consecutiveMonthsAtOne = currentTopWatch != null ? 1 : 0;
    bool streakActive = currentTopWatch != null;

    for (int m = month - 1; m >= 1; m--) {
      int mWears = 0;
      int mUnique = 0;
      String? mTopWatch;
      int mTopCount = 0;

      for (final w in nonArchived) {
        final c = _wearsInPeriod(w, WristRecapEnums.monthly, m, year).length;
        if (c == 0) continue;
        mWears += c;
        mUnique++;
        final label = _watchLabel(w);
        if (c > mTopCount ||
            (c == mTopCount &&
                mTopWatch != null &&
                label.toLowerCase().compareTo(mTopWatch.toLowerCase()) < 0)) {
          mTopCount = c;
          mTopWatch = label;
        }
      }

      if (mWears == 0) {
        streakActive = false;
        continue;
      }

      priorActiveMonths++;
      if (mWears > maxPriorWears) maxPriorWears = mWears;
      if (mUnique > maxPriorUnique) maxPriorUnique = mUnique;

      if (streakActive && mTopWatch == currentTopWatch) {
        consecutiveMonthsAtOne++;
      } else {
        streakActive = false;
      }
    }

    if (priorActiveMonths == 0) return null;

    return {
      'consecutiveMonthsAtNumberOne': consecutiveMonthsAtOne,
      'isHighestUniqueWatchesYtd': currentUniqueWatches > maxPriorUnique,
      'isHighestTotalWearsYtd': currentTotalWears > maxPriorWears,
    };
  }

  static Map<String, dynamic>? _buildPreviousYearSummary(
    List<Watches> nonArchived, {
    required int previousYear,
    required int activeInCollectionSize,
  }) {
    int prevWears = 0;
    int activeWorn = 0;
    final List<MapEntry<String, int>> watchCounts = [];
    final Map<String, int> brandCounts = {};
    final Map<String, int> catCounts = {};

    for (final w in nonArchived) {
      final c =
          _wearsInPeriod(w, WristRecapEnums.annually, 1, previousYear).length;
      if (c == 0) continue;
      prevWears += c;
      watchCounts.add(MapEntry(_watchLabel(w), c));
      if (WatchStatusEnumExtension.fromDbString(_safe(() => w.status)) ==
          WatchStatusEnum.inCollection) {
        activeWorn++;
      }
      final brand = w.manufacturer.trim();
      if (brand.isNotEmpty) {
        brandCounts[brand] = (brandCounts[brand] ?? 0) + c;
      }
      final category = _safe(() => w.category);
      if (_isFieldPopulated(category)) {
        final cat = category!.trim();
        catCounts[cat] = (catCounts[cat] ?? 0) + c;
      }
    }

    if (prevWears == 0) return null;

    watchCounts.sort((a, b) {
      final cmp = b.value.compareTo(a.value);
      if (cmp != 0) return cmp;
      return a.key.toLowerCase().compareTo(b.key.toLowerCase());
    });

    return {
      'year': previousYear,
      'totalWears': prevWears,
      'uniqueWatches': watchCounts.length,
      if (activeInCollectionSize > 0)
        'collectionCoveragePercent':
            _round1((activeWorn / activeInCollectionSize) * 100),
      'topWatches': watchCounts
          .take(3)
          .map((e) => {'name': e.key, 'wears': e.value})
          .toList(),
      if (_topKey(brandCounts) != null) 'topBrand': _topKey(brandCounts),
      if (_topKey(catCounts) != null) 'topCategory': _topKey(catCounts),
    };
  }

  static List<Map<String, dynamic>> _buildAnnualSeasonality(
    List<Watches> nonArchived, {
    required int year,
  }) {
    final List<Map<String, dynamic>> months = [];
    for (int m = 1; m <= 12; m++) {
      String? topWatch;
      int topWatchWears = 0;
      final Map<String, int> brandCounts = {};
      final Map<String, int> catCounts = {};
      int mWears = 0;

      for (final w in nonArchived) {
        final c = _wearsInPeriod(w, WristRecapEnums.monthly, m, year).length;
        if (c == 0) continue;
        mWears += c;
        final label = _watchLabel(w);
        if (c > topWatchWears ||
            (c == topWatchWears &&
                topWatch != null &&
                label.toLowerCase().compareTo(topWatch.toLowerCase()) < 0)) {
          topWatchWears = c;
          topWatch = label;
        }
        final brand = w.manufacturer.trim();
        if (brand.isNotEmpty) {
          brandCounts[brand] = (brandCounts[brand] ?? 0) + c;
        }
        final category = _safe(() => w.category);
        if (_isFieldPopulated(category)) {
          final cat = category!.trim();
          catCounts[cat] = (catCounts[cat] ?? 0) + c;
        }
      }

      if (mWears == 0) continue;

      months.add({
        'month': m,
        'totalWears': mWears,
        if (topWatch != null) 'topWatch': topWatch,
        'topWatchWears': topWatchWears,
        if (_topKey(brandCounts) != null) 'topBrand': _topKey(brandCounts),
        if (_topKey(catCounts) != null) 'topCategory': _topKey(catCounts),
      });
    }
    return months;
  }
}

class _WornWatchEntry {
  const _WornWatchEntry({
    required this.watch,
    required this.wears,
    required this.longestStreakDays,
  });

  final Watches watch;
  final List<DateTime> wears;
  final int longestStreakDays;
}

class _UnwornWatchEntry {
  const _UnwornWatchEntry({
    required this.watch,
    required this.statusDb,
    required this.lastWorn,
    required this.daysSinceLastWorn,
  });

  final Watches watch;
  final String statusDb;
  final DateTime? lastWorn;
  final int? daysSinceLastWorn;
}
