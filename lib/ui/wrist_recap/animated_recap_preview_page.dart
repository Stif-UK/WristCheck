import 'dart:io';
import 'dart:math';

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

  static const String emptyWatchIcon = 'EMPTY';

  static const List<String> animationStyleIcons = [
    'DIGITAL',
    'DIVER',
    'DRESS',
    'FIELD',
    'PILOT',
    'SPORTS',
    'SMART',
  ];

  static const String springNoDataText = 'Nothing wound up on your wrist';
  static const String summerNoDataText = 'Nothing watched';
  static const String autumnNoDataText = 'No ticks, tocked';
  static const String winterNoDataText = 'Time to track?';

  static bool isCategoryTracked(String? categoryStr) {
    return CategoryEnumLocalization.fromDbString(categoryStr) !=
        CategoryEnum.blank;
  }

  /// Resolves animation icons for a section of slots (e.g., Top 1-3 watches or
  /// the 4 seasonal watches).
  ///
  /// Slots whose watch has a tracked category receive the mapped icon (repeats
  /// allowed when derived from `watch.category`). Any remaining slots without a
  /// tracked category or without watch data receive non-repeating random icons
  /// from [animationStyleIcons], avoiding icons already used in that section.
  static List<String> resolveSectionIcons(
    List<Watches?> watches, {
    Random? random,
  }) {
    final rng = random ?? Random();
    final resolved = List<String?>.filled(watches.length, null);
    final usedIcons = <String>{};

    // Pass 1: assign tracked category icons first so randomized slots avoid them.
    for (int i = 0; i < watches.length; i++) {
      final watch = watches[i];
      if (watch != null && isCategoryTracked(watch.category)) {
        final icon = mapCategoryToAnimationStyle(watch.category);
        resolved[i] = icon;
        usedIcons.add(icon);
      }
    }

    // Pass 2: assign non-repeating random icons for untracked/empty slots.
    for (int i = 0; i < watches.length; i++) {
      if (resolved[i] != null) continue;
      final available = animationStyleIcons
          .where((icon) => !usedIcons.contains(icon))
          .toList();
      final pool = available.isNotEmpty ? available : animationStyleIcons;
      final picked = pool[rng.nextInt(pool.length)];
      resolved[i] = picked;
      usedIcons.add(picked);
    }

    return resolved.cast<String>();
  }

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

  /// Resolves the Rive `EnumWatchStyle` icon for the computed [topWatchStyle],
  /// returning `'EMPTY'` when no category is tracked (e.g. `'N/A'`).
  @visibleForTesting
  static String resolveTopStyleIcon(String topWatchStyle) {
    if (!isCategoryTracked(topWatchStyle)) {
      return emptyWatchIcon;
    }
    return mapCategoryToAnimationStyle(topWatchStyle);
  }

  /// Returns true if any non-deleted watch worn in [year] has a non-blank
  /// category set.
  @visibleForTesting
  static bool hasCategoryTracked(
    List<Watches> watches, {
    int year = 2026,
  }) {
    for (final watch in watches) {
      if (watch.isDeleted == true) continue;
      if (!isCategoryTracked(watch.category)) continue;
      if (watch.wearList.any((date) => date.year == year)) {
        return true;
      }
    }
    return false;
  }

  static ({
    String top1Text,
    double top1Worn,
    String top1Icon,
    String top2Text,
    double top2Worn,
    String top2Icon,
    String top3Text,
    double top3Worn,
    String top3Icon,
  }) computeTopWatches(
    List<WornWatchesClass> wornWatches, {
    Random? random,
  }) {
    final watch1 = wornWatches.isNotEmpty ? wornWatches[0].watch : null;
    final watch2 = wornWatches.length > 1 ? wornWatches[1].watch : null;
    final watch3 = wornWatches.length > 2 ? wornWatches[2].watch : null;

    final icons = resolveSectionIcons(
      [watch1, watch2, watch3],
      random: random,
    );

    return (
      top1Text: watch1 != null ? watch1.toString() : 'N/A',
      top1Worn: wornWatches.isNotEmpty ? wornWatches[0].count.toDouble() : 0,
      top1Icon: icons[0],
      top2Text: watch2 != null ? watch2.toString() : 'N/A',
      top2Worn: wornWatches.length > 1 ? wornWatches[1].count.toDouble() : 0,
      top2Icon: icons[1],
      top3Text: watch3 != null ? watch3.toString() : 'N/A',
      top3Worn: wornWatches.length > 2 ? wornWatches[2].count.toDouble() : 0,
      top3Icon: icons[2],
    );
  }

  static ({
    String springText,
    String springIcon,
    String summerText,
    String summerIcon,
    String autumnText,
    String autumnIcon,
    String winterText,
    String winterIcon,
  }) computeSeasonalWatches(
    List<Watches> watches, {
    int targetYear = 2026,
  }) {
    final springWatch = _getSeasonalTopWatch(watches, [3, 4, 5], targetYear);
    final summerWatch = _getSeasonalTopWatch(watches, [6, 7, 8], targetYear);
    final autumnWatch = _getSeasonalTopWatch(watches, [9, 10, 11], targetYear);
    final winterWatch = _getSeasonalTopWatch(watches, [12, 1, 2], targetYear);

    String resolveSeasonalIcon(Watches? watch) {
      if (watch != null && isCategoryTracked(watch.category)) {
        return mapCategoryToAnimationStyle(watch.category);
      }
      return emptyWatchIcon;
    }

    return (
      springText: springWatch != null ? springWatch.toString() : springNoDataText,
      springIcon: resolveSeasonalIcon(springWatch),
      summerText: summerWatch != null ? summerWatch.toString() : summerNoDataText,
      summerIcon: resolveSeasonalIcon(summerWatch),
      autumnText: autumnWatch != null ? autumnWatch.toString() : autumnNoDataText,
      autumnIcon: resolveSeasonalIcon(autumnWatch),
      winterText: winterWatch != null ? winterWatch.toString() : winterNoDataText,
      winterIcon: resolveSeasonalIcon(winterWatch),
    );
  }

  /// Computes all 2026 rewind inputs from the user's current Hive watch database.
  static AnimatedRecapInputs compute2026Inputs({Random? random}) {
    const year = 2026;
    final rng = random ?? Random();
    final allWatches = Boxes.getAllNonArchivedWatches()
        .where((watch) => watch.isDeleted != true)
        .toList();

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
    final bool categoryTracked = hasCategoryTracked(allWatches, year: year);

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
    final String topStyleICON = resolveTopStyleIcon(topWatchStyle);

    final topWatches = computeTopWatches(worn2026, random: rng);

    // 3. Seasonal Top Watches for 2026
    final seasons = computeSeasonalWatches(
      allWatches,
      targetYear: year,
    );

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
      topStyleICON: topStyleICON,
      top1Watch: topWatches.top1Text,
      top1WatchWorn: topWatches.top1Worn,
      topWatch1ICON: topWatches.top1Icon,
      top2Watch: topWatches.top2Text,
      top2WatchWorn: topWatches.top2Worn,
      topWatch2ICON: topWatches.top2Icon,
      top3Watch: topWatches.top3Text,
      top3WatchWorn: topWatches.top3Worn,
      topWatch3ICON: topWatches.top3Icon,
      springWatchTEXT: seasons.springText,
      springWatch: seasons.springIcon,
      summerWatchTEXT: seasons.summerText,
      summerWatch: seasons.summerIcon,
      autumnWatchTEXT: seasons.autumnText,
      autumnWatch: seasons.autumnIcon,
      winterWatchTEXT: seasons.winterText,
      winterWatch: seasons.winterIcon,
      timeSec: timeSec,
      timeMin: timeMin,
      timeHour: timeHour,
      timeHourDIG: timeHourDIG,
      timeDay: timeDay,
      timeDate: timeDate,
    );
  }

  static Watches? _getSeasonalTopWatch(
    List<Watches> watches,
    List<int> months,
    int targetYear,
  ) {
    final Map<Watches, int> watchCounts = {};
    for (final watch in watches) {
      if (watch.isDeleted == true) continue;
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
        if (watch.isDeleted == true) continue;
        final c = watch.wearList.where((d) => months.contains(d.month)).length;
        if (c > 0) watchCounts[watch] = c;
      }
    }
    if (watchCounts.isEmpty) {
      return null;
    }
    Watches? topWatch;
    int maxC = -1;
    watchCounts.forEach((watch, count) {
      if (count > maxC) {
        maxC = count;
        topWatch = watch;
      }
    });
    return topWatch;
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

