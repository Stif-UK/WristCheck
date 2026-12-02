import 'dart:io';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:screenshot/screenshot.dart';
import 'package:share_plus/share_plus.dart';
import 'package:wristcheck/boxes.dart';
import 'package:wristcheck/model/enums/category.dart';
import 'package:wristcheck/model/watches.dart';
import 'package:wristcheck/util/helper_classes.dart';
import 'package:wristcheck/util/wristcheck_formatter.dart';
import 'package:wristcheck/config.dart';
import 'package:wristcheck/ui/widgets/animations/wt_annual_recap_animation.dart';

class AnimatedRecapInputs {
  const AnimatedRecapInputs({
    required this.enoughData,
    required this.categoryTracked,
    required this.daysTracked,
    required this.totalWearsTracked,
    required this.watchesWorn,
    required this.totalBought,
    required this.totalSold,
    required this.topWatchStyle,
    required this.topStyleCount,
    this.topStyleICON,
    required this.top1Watch,
    required this.top1WatchWorn,
    required this.topWatch1ICON,
    required this.top2Watch,
    required this.top2WatchWorn,
    required this.topWatch2ICON,
    required this.top3Watch,
    required this.top3WatchWorn,
    required this.topWatch3ICON,
    required this.springWatchTEXT,
    required this.springWatch,
    required this.summerWatchTEXT,
    required this.summerWatch,
    required this.autumnWatchTEXT,
    required this.autumnWatch,
    required this.winterWatchTEXT,
    required this.winterWatch,
    required this.timeSec,
    required this.timeMin,
    required this.timeHour,
    required this.timeHourDIG,
    required this.timeDay,
    required this.timeDate,
  });

  final bool enoughData;
  final bool categoryTracked;
  final double daysTracked;
  final double totalWearsTracked;
  final double watchesWorn;
  final double totalBought;
  final double totalSold;
  final String topWatchStyle;
  final double topStyleCount;
  final String? topStyleICON;
  final String top1Watch;
  final double top1WatchWorn;
  final String topWatch1ICON;
  final String top2Watch;
  final double top2WatchWorn;
  final String topWatch2ICON;
  final String top3Watch;
  final double top3WatchWorn;
  final String topWatch3ICON;
  final String springWatchTEXT;
  final String springWatch;
  final String summerWatchTEXT;
  final String summerWatch;
  final String autumnWatchTEXT;
  final String autumnWatch;
  final String winterWatchTEXT;
  final String winterWatch;
  final double timeSec;
  final double timeMin;
  final double timeHour;
  final double timeHourDIG;
  final String timeDay;
  final double timeDate;
}

class AnimatedRecapPreviewPage extends StatefulWidget {
  const AnimatedRecapPreviewPage({
    super.key,
    this.customInputs,
  });

  final AnimatedRecapInputs? customInputs;

  static const int minWearsForRewind = 30;

  static bool hasEnoughDataForRewind(int totalWears2026) {
    return totalWears2026 >= minWearsForRewind;
  }

  /// Counts the total number of tracked wears in [year] across [watches],
  /// ignoring deleted watches.
  static int countTrackedWearsForYear(
    List<Watches> watches, {
    int year = 2026,
  }) {
    int totalWears = 0;
    for (final watch in watches) {
      if (watch.isDeleted == true) continue;
      for (final date in watch.wearList) {
        if (date.year == year) {
          totalWears++;
        }
      }
    }
    return totalWears;
  }

  /// Returns true if [watches] contains at least [minWearsForRewind] tracked wears in [year].
  static bool hasEnoughDataForRewindFromWatches(
    List<Watches> watches, {
    int year = 2026,
  }) {
    return hasEnoughDataForRewind(
      countTrackedWearsForYear(watches, year: year),
    );
  }

  /// Counts how many non-deleted watches have [purchaseDate] or [soldDate] in [year],
  /// regardless of whether they were worn during [year].
  @visibleForTesting
  static ({int bought, int sold}) computeBoughtAndSoldForYear(
    List<Watches> watches, {
    int year = 2026,
  }) {
    int bought = 0;
    int sold = 0;
    for (final watch in watches) {
      if (watch.isDeleted == true) continue;
      DateTime? purchaseDate;
      DateTime? soldDate;
      try {
        purchaseDate = watch.purchaseDate;
      } catch (_) {}
      try {
        soldDate = watch.soldDate;
      } catch (_) {}
      if (purchaseDate?.year == year) {
        bought++;
      }
      if (soldDate?.year == year) {
        sold++;
      }
    }
    return (bought: bought, sold: sold);
  }

  /// Returns the DB string of the watch category with the highest total wear count
  /// and the number of times that category was worn.
  /// Returns ('N/A', 0) if no watches were worn or no categories are tracked.
  @visibleForTesting
  static ({String style, int count}) computeTopWatchStyleAndCount(
    List<WornWatchesClass> wornWatches,
  ) {
    if (wornWatches.isEmpty) {
      return (style: 'N/A', count: 0);
    }

    final Map<CategoryEnum, int> categoryCounts = {};
    for (final worn in wornWatches) {
      final category = CategoryEnumLocalization.fromDbString(worn.watch.category);
      if (category == CategoryEnum.blank) continue;
      categoryCounts[category] = (categoryCounts[category] ?? 0) + worn.count;
    }

    if (categoryCounts.isEmpty) {
      return (style: 'N/A', count: 0);
    }

    final topEntry = categoryCounts.entries.reduce(
      (a, b) => a.value >= b.value ? a : b,
    );
    return (style: topEntry.key.toDbString(), count: topEntry.value);
  }

  /// Returns the DB string of the watch category with the highest total wear count,
  /// or 'N/A' if no categories are tracked.
  @visibleForTesting
  static String computeTopWatchStyle(List<WornWatchesClass> wornWatches) {
    return computeTopWatchStyleAndCount(wornWatches).style;
  }

  /// Returns true if any non-deleted watch has a non-blank category set.
  @visibleForTesting
  static bool hasCategoryTracked(List<Watches> watches) {
    for (final watch in watches) {
      if (watch.isDeleted == true) continue;
      if (CategoryEnumLocalization.fromDbString(watch.category) !=
          CategoryEnum.blank) {
        return true;
      }
    }
    return false;
  }

  /// Computes all 2026 rewind inputs from the user's current Hive watch database.
  static AnimatedRecapInputs compute2026Inputs() {
    const year = 2026;
    final allWatches = Boxes.getAllNonArchivedWatches();

    // 0. Time & date inputs for "WristTrack rewind" clock physics animation
    final now = DateTime.now();
    final double timeSec = now.second.toDouble();
    final double timeMin = now.minute.toDouble();
    final double timeHour = now.hour.toDouble();
    final double timeHourDIG = (now.hour * 60 + now.minute).toDouble();
    const days = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    final String timeDay = days[now.weekday - 1];
    final double timeDate = now.day.toDouble();

    // 1. Calculate daysTracked and totalWearsTracked for 2026
    int totalWears = 0;
    final Set<String> daysSet = {};

    for (final watch in allWatches) {
      if (watch.isDeleted == true) continue;
      for (final date in watch.wearList) {
        if (date.year == year) {
          totalWears++;
          daysSet.add("${date.year}-${date.month}-${date.day}");
        }
      }
    }

    final double daysTracked = daysSet.length.toDouble();
    final double totalWearsTracked = totalWears.toDouble();
    final bool enoughData = hasEnoughDataForRewind(totalWears);

    // Count all non-deleted watches bought or sold in 2026 (including archived/sold watches,
    // regardless of whether they have wears recorded in 2026).
    final nonDeletedWatches = Boxes.getAllWatches()
        .where((watch) => watch.isDeleted != true)
        .toList();
    final boughtAndSold = computeBoughtAndSoldForYear(
      nonDeletedWatches,
      year: year,
    );
    final double totalBought = boughtAndSold.bought.toDouble();
    final double totalSold = boughtAndSold.sold.toDouble();
    final bool categoryTracked = hasCategoryTracked(nonDeletedWatches);

    // 2. Fetch watches worn in 2026 from WatchBox database (strictly 2026 for topStyle/topStyleCount)
    List<WornWatchesClass> worn2026Only = [];
    List<WornWatchesClass> worn2026 = [];
    try {
      worn2026Only = Boxes.getWatchesWornFilter(allWatches, null, year);
      worn2026 = List<WornWatchesClass>.from(worn2026Only);
      if (worn2026.isEmpty) {
        worn2026 = Boxes.getWatchesWornFilter(allWatches, null, null);
      }
      worn2026.sort((a, b) => b.count.compareTo(a.count));
    } catch (_) {}

    final double watchesWorn = worn2026.length.toDouble();

    final topStyleResult = computeTopWatchStyleAndCount(worn2026Only);
    final String topWatchStyle = topStyleResult.style;
    final double topStyleCount = topStyleResult.count.toDouble();

    // Top 1 Watch
    final String top1Watch;
    final double top1WatchWorn;
    final String topWatch1ICON;
    if (worn2026.isNotEmpty) {
      top1Watch = worn2026[0].watch.toString();
      top1WatchWorn = worn2026[0].count.toDouble();
      topWatch1ICON = mapCategoryToAnimationStyle(worn2026[0].watch.category);
    } else {
      top1Watch = "N/A";
      top1WatchWorn = 0;
      topWatch1ICON = "DIVER";
    }

    // Top 2 Watch
    final String top2Watch;
    final double top2WatchWorn;
    final String topWatch2ICON;
    if (worn2026.length > 1) {
      top2Watch = worn2026[1].watch.toString();
      top2WatchWorn = worn2026[1].count.toDouble();
      topWatch2ICON = mapCategoryToAnimationStyle(worn2026[1].watch.category);
    } else {
      top2Watch = "N/A";
      top2WatchWorn = 0;
      topWatch2ICON = "DIVER";
    }

    // Top 3 Watch
    final String top3Watch;
    final double top3WatchWorn;
    final String topWatch3ICON;
    if (worn2026.length > 2) {
      top3Watch = worn2026[2].watch.toString();
      top3WatchWorn = worn2026[2].count.toDouble();
      topWatch3ICON = mapCategoryToAnimationStyle(worn2026[2].watch.category);
    } else {
      top3Watch = "N/A";
      top3WatchWorn = 0;
      topWatch3ICON = "DIVER";
    }

    // 3. Seasonal Top Watches for 2026
    final spring = _getSeasonalTop(allWatches, [3, 4, 5], year);
    final summer = _getSeasonalTop(allWatches, [6, 7, 8], year);
    final autumn = _getSeasonalTop(allWatches, [9, 10, 11], year);
    final winter = _getSeasonalTop(allWatches, [12, 1, 2], year);

    return AnimatedRecapInputs(
      enoughData: enoughData,
      categoryTracked: categoryTracked,
      daysTracked: daysTracked,
      totalWearsTracked: totalWearsTracked,
      watchesWorn: watchesWorn,
      totalBought: totalBought,
      totalSold: totalSold,
      topWatchStyle: topWatchStyle,
      topStyleCount: topStyleCount,
      top1Watch: top1Watch,
      top1WatchWorn: top1WatchWorn,
      topWatch1ICON: topWatch1ICON,
      top2Watch: top2Watch,
      top2WatchWorn: top2WatchWorn,
      topWatch2ICON: topWatch2ICON,
      top3Watch: top3Watch,
      top3WatchWorn: top3WatchWorn,
      topWatch3ICON: topWatch3ICON,
      springWatchTEXT: spring.$1,
      springWatch: spring.$2,
      summerWatchTEXT: summer.$1,
      summerWatch: summer.$2,
      autumnWatchTEXT: autumn.$1,
      autumnWatch: autumn.$2,
      winterWatchTEXT: winter.$1,
      winterWatch: winter.$2,
      timeSec: timeSec,
      timeMin: timeMin,
      timeHour: timeHour,
      timeHourDIG: timeHourDIG,
      timeDay: timeDay,
      timeDate: timeDate,
    );
  }

  static (String text, String icon) _getSeasonalTop(
    List<Watches> watches,
    List<int> months,
    int targetYear,
  ) {
    final Map<Watches, int> watchCounts = {};
    for (final watch in watches) {
      final c = watch.wearList.where((d) {
        if (months.contains(12) && d.month == 12) {
          return (d.year == targetYear - 1 || d.year == targetYear) &&
              months.contains(d.month);
        }
        return d.year == targetYear && months.contains(d.month);
      }).length;
      if (c > 0) {
        watchCounts[watch] = c;
      }
    }
    // If no seasonal wears in 2026, fallback to all-time seasonal wears
    if (watchCounts.isEmpty) {
      for (final watch in watches) {
        final c = watch.wearList.where((d) => months.contains(d.month)).length;
        if (c > 0) watchCounts[watch] = c;
      }
    }
    if (watchCounts.isEmpty) {
      return ("N/A", "DIVER");
    }
    Watches? topWatch;
    int maxC = -1;
    watchCounts.forEach((watch, count) {
      if (count > maxC) {
        maxC = count;
        topWatch = watch;
      }
    });
    return (topWatch!.toString(), mapCategoryToAnimationStyle(topWatch!.category));
  }

  static String mapCategoryToAnimationStyle(String? categoryStr) {
    final category = WristCheckFormatter.getCategoryEnum(categoryStr);
    switch (category) {
      case CategoryEnum.digital:
        return 'DIGITAL';
      case CategoryEnum.dive:
        return 'DIVER';
      case CategoryEnum.dress:
        return 'DRESS';
      case CategoryEnum.luxury:
        return 'DRESS';
      case CategoryEnum.field:
        return 'FIELD';
      case CategoryEnum.flight:
        return 'PILOT';
      case CategoryEnum.sports:
        return 'SPORTS';
      case CategoryEnum.chronograph:
        return 'PILOT';
      case CategoryEnum.smartWatch:
        return 'SMART';
      case CategoryEnum.casual:
        return 'DIGITAL';
      case CategoryEnum.tool:
        return 'FIELD';
      case CategoryEnum.travel:
        return 'PILOT';
      case CategoryEnum.general:
        return 'DIVER';
      case CategoryEnum.blank:
        return 'DIVER';
    }
  }

  @override
  State<AnimatedRecapPreviewPage> createState() => _AnimatedRecapPreviewPageState();
}

class _AnimatedRecapPreviewPageState extends State<AnimatedRecapPreviewPage> {
  final FirebaseAnalytics analytics = FirebaseAnalytics.instance;
  final ScreenshotController _screenshotController = ScreenshotController();
  final GlobalKey _screenshotKey = GlobalKey();
  bool _isSharing = false;
  bool _hasLoggedFinalSlide = false;

  late final AnimatedRecapInputs _inputs;

  @override
  void initState() {
    super.initState();
    analytics.setAnalyticsCollectionEnabled(true);
    analytics.logScreenView(screenName: 'animated_wrist_rewind');
    analytics.logEvent(name: 'animated_rewind_entered');
    _inputs = widget.customInputs ?? AnimatedRecapPreviewPage.compute2026Inputs();
  }

  void _onFinalSlide() {
    if (_hasLoggedFinalSlide) return;
    _hasLoggedFinalSlide = true;
    analytics.logEvent(name: 'animated_rewind_final_page');
  }

  Future<void> _shareRecap() async {
    if (_isSharing) return;
    _isSharing = true;
    analytics.logEvent(name: 'animated_rewind_share_pressed');
    try {
      final bytes = await _screenshotController.capture();
      if (bytes == null) return;
      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/wristtrack_rewind_2026.png');
      await file.writeAsBytes(bytes);

      Rect? sharePositionOrigin;
      final renderBox = _screenshotKey.currentContext?.findRenderObject() as RenderBox?;
      if (renderBox != null) {
        final origin = renderBox.localToGlobal(Offset.zero);
        sharePositionOrigin = Rect.fromCenter(
          center: origin + renderBox.size.center(Offset.zero),
          width: 1,
          height: 1,
        );
      }

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: 'My WristTrack Rewind 2026',
          sharePositionOrigin: sharePositionOrigin,
        ),
      );
    } catch (e) {
      debugPrint('Error sharing WristTrack Rewind: $e');
    } finally {
      _isSharing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: WristCheckConfig.getWCColour(),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        automaticallyImplyLeading: false,
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Center(
            child: Material(
              color: Colors.black.withValues(alpha: 0.35),
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
          ),
        ),
      ),
      body: SizedBox.expand(
        child: Screenshot(
          key: _screenshotKey,
          controller: _screenshotController,
          child: WTAnnualRecapAnimation(
            fallbackIconDimensions: 200,
            onScreenshotTrigger: _shareRecap,
            onFinalSlide: _onFinalSlide,
            enoughData: _inputs.enoughData,
            daysTracked: _inputs.daysTracked,
            totalWearsTracked: _inputs.totalWearsTracked,
            watchesWorn: _inputs.watchesWorn,
            totalBought: _inputs.totalBought,
            totalSold: _inputs.totalSold,
            topWatchStyle: _inputs.topWatchStyle,
            topStyleCount: _inputs.topStyleCount,
            topStyleICON: _inputs.topStyleICON,
            categoryTracked: _inputs.categoryTracked,
            top1Watch: _inputs.top1Watch,
            top1WatchWorn: _inputs.top1WatchWorn,
            topWatch1ICON: _inputs.topWatch1ICON,
            top2Watch: _inputs.top2Watch,
            top2WatchWorn: _inputs.top2WatchWorn,
            topWatch2ICON: _inputs.topWatch2ICON,
            top3Watch: _inputs.top3Watch,
            top3WatchWorn: _inputs.top3WatchWorn,
            topWatch3ICON: _inputs.topWatch3ICON,
            springWatchTEXT: _inputs.springWatchTEXT,
            springWatch: _inputs.springWatch,
            summerWatchTEXT: _inputs.summerWatchTEXT,
            summerWatch: _inputs.summerWatch,
            autumnWatchTEXT: _inputs.autumnWatchTEXT,
            autumnWatch: _inputs.autumnWatch,
            winterWatchTEXT: _inputs.winterWatchTEXT,
            winterWatch: _inputs.winterWatch,
            timeSec: _inputs.timeSec,
            timeMin: _inputs.timeMin,
            timeHour: _inputs.timeHour,
            timeHourDIG: _inputs.timeHourDIG,
            timeDay: _inputs.timeDay,
            timeDate: _inputs.timeDate,
          ),
        ),
      ),
    );
  }
}

