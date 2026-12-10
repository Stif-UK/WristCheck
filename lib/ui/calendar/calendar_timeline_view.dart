import 'dart:io';
import 'dart:math' as math;

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:wristcheck/boxes.dart';
import 'package:wristcheck/config.dart';
import 'package:wristcheck/controllers/wristcheck_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/adunits.dart';
import 'package:wristcheck/model/watches.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';
import 'package:wristcheck/provider/adstate.dart';
import 'package:wristcheck/ui/watch/watchview.dart';
import 'package:wristcheck/ui/widgets/wrist_track_bottom_nav_bar.dart';
import 'package:wristcheck/util/ad_widget_helper.dart';
import 'package:wristcheck/util/images_util.dart';
import 'package:wristcheck/util/wristcheck_formatter.dart';

class CalendarTimelineDayEntry {
  const CalendarTimelineDayEntry({
    required this.date,
    required this.watches,
  });

  final DateTime date;
  final List<Watches> watches;
}

class CalendarTimelineData {
  const CalendarTimelineData({
    required this.availableYears,
    required this.selectedYear,
    required this.days,
  });

  final List<int> availableYears;
  final int selectedYear;
  final List<CalendarTimelineDayEntry> days;
}

class CalendarTimelineView extends StatefulWidget {
  const CalendarTimelineView({
    super.key,
    this.nowOverride,
  });

  final DateTime? nowOverride;

  static CalendarTimelineData buildTimelineData({
    required List<Watches> watches,
    required int selectedYear,
    DateTime? nowOverride,
  }) {
    final DateTime now = nowOverride ?? WristCheckConfig.getNow();
    final DateTime today = DateTime(now.year, now.month, now.day);

    DateTime? earliestWearDate;
    final Map<DateTime, List<_WatchWearStamp>> wearsByDay = {};

    for (final watch in watches) {
      for (final wearDate in watch.wearList) {
        final DateTime day = DateTime(wearDate.year, wearDate.month, wearDate.day);
        if (day.isAfter(today)) continue;

        if (earliestWearDate == null || day.isBefore(earliestWearDate)) {
          earliestWearDate = day;
        }

        final list = wearsByDay.putIfAbsent(day, () => <_WatchWearStamp>[]);
        final existingIndex = list.indexWhere((item) => identical(item.watch, watch));
        if (existingIndex == -1) {
          list.add(_WatchWearStamp(watch: watch, timestamp: wearDate));
        } else if (wearDate.isBefore(list[existingIndex].timestamp)) {
          list[existingIndex] = _WatchWearStamp(watch: watch, timestamp: wearDate);
        }
      }
    }

    final int minYear = earliestWearDate?.year ?? today.year;
    final List<int> availableYears = [
      for (int year = today.year; year >= minYear; year--) year,
    ];
    final int effectiveYear =
        availableYears.contains(selectedYear) ? selectedYear : availableYears.first;

    final bool hasWearsInSelectedYear =
        wearsByDay.keys.any((day) => day.year == effectiveYear);

    if (!hasWearsInSelectedYear || earliestWearDate == null) {
      return CalendarTimelineData(
        availableYears: availableYears,
        selectedYear: effectiveYear,
        days: const <CalendarTimelineDayEntry>[],
      );
    }

    final DateTime yearStart = DateTime(effectiveYear, 1, 1);
    final DateTime startDate =
        earliestWearDate.isAfter(yearStart) ? earliestWearDate : yearStart;
    final DateTime yearEnd = DateTime(effectiveYear, 12, 31);
    final DateTime endDate = yearEnd.isAfter(today) ? today : yearEnd;

    final List<CalendarTimelineDayEntry> days = [];
    for (DateTime cursor = startDate;
        !cursor.isAfter(endDate);
        cursor = DateTime(cursor.year, cursor.month, cursor.day + 1)) {
      final rawStamps = wearsByDay[cursor];
      if (rawStamps == null || rawStamps.isEmpty) {
        days.add(CalendarTimelineDayEntry(date: cursor, watches: const <Watches>[]));
      } else {
        final sorted = List<_WatchWearStamp>.from(rawStamps)
          ..sort((a, b) {
            final cmp = a.timestamp.compareTo(b.timestamp);
            if (cmp != 0) return cmp;
            return a.watch.toString().compareTo(b.watch.toString());
          });
        days.add(
          CalendarTimelineDayEntry(
            date: cursor,
            watches: sorted.map((e) => e.watch).toList(growable: false),
          ),
        );
      }
    }

    return CalendarTimelineData(
      availableYears: availableYears,
      selectedYear: effectiveYear,
      days: days,
    );
  }

  @override
  State<CalendarTimelineView> createState() => _CalendarTimelineViewState();
}

class _WatchWearStamp {
  const _WatchWearStamp({
    required this.watch,
    required this.timestamp,
  });

  final Watches watch;
  final DateTime timestamp;
}

class _CalendarTimelineViewState extends State<CalendarTimelineView> {
  final WristCheckController _wristCheckController = Get.put(WristCheckController());
  final Box<Watches> _watchBox = Boxes.getWatches();

  FirebaseAnalytics? get _analytics =>
      Firebase.apps.isNotEmpty ? FirebaseAnalytics.instance : null;

  BannerAd? _banner;
  final bool _purchaseStatus = WristCheckPreferences.getAppPurchasedStatus() ?? false;

  late int _selectedYear;
  PageController? _pageController;
  double _lastViewportFraction = 0.72;
  int _currentPageIndex = 0;
  bool _pendingJumpToLatest = true;
  bool _isScrubbing = false;
  double _scrubValue = 0.0;

  @override
  void initState() {
    super.initState();
    _analytics?.setAnalyticsCollectionEnabled(true);
    _analytics?.logScreenView(screenName: "calendar_timeline");
    final DateTime now = widget.nowOverride ?? WristCheckConfig.getNow();
    _selectedYear = now.year;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_purchaseStatus && _banner == null) {
      final adState = Provider.of<AdState>(context);
      adState.initialization.then((status) {
        if (!mounted || _banner != null) return;
        setState(() {
          _banner = BannerAd(
            adUnitId: WristCheckConfig.prodBuild == false
                ? adState.getTestAds
                : AdUnits.timelineAdUnitID,
            size: AdSize.banner,
            request: const AdRequest(),
            listener: adState.adListener,
          )..load();
        });
      });
    }
  }

  @override
  void dispose() {
    _pageController?.dispose();
    _banner?.dispose();
    super.dispose();
  }

  void _selectYear(int year) {
    if (_selectedYear == year) return;
    setState(() {
      _selectedYear = year;
      _pendingJumpToLatest = true;
      _isScrubbing = false;
    });
    _analytics?.logEvent(
      name: "calendar_timeline_year_changed",
      parameters: {"year": year},
    );
  }

  PageController _ensurePageController(int itemCount, double viewportFraction) {
    if (_pendingJumpToLatest) {
      _currentPageIndex = itemCount - 1;
    } else if (_currentPageIndex >= itemCount) {
      _currentPageIndex = itemCount - 1;
    } else if (_currentPageIndex < 0) {
      _currentPageIndex = 0;
    }

    if (_pageController == null || (_lastViewportFraction - viewportFraction).abs() > 0.01) {
      _pageController?.dispose();
      _lastViewportFraction = viewportFraction;
      _pageController = PageController(
        initialPage: _currentPageIndex,
        viewportFraction: viewportFraction,
      );
      _pendingJumpToLatest = false;
    } else if (_pendingJumpToLatest) {
      final int target = itemCount - 1;
      _pendingJumpToLatest = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_pageController?.hasClients == true) {
          _pageController!.jumpToPage(target);
        }
      });
    }

    return _pageController!;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;

    return Obx(
      () => Column(
        children: [
          _wristCheckController.isAppPro.value ||
                  _wristCheckController.isDrawerOpen.value
              ? const SizedBox(height: 0)
              : AdWidgetHelper.buildSmallAdSpace(_banner, context),
          Expanded(
            child: ValueListenableBuilder<Box<Watches>>(
              valueListenable: _watchBox.listenable(),
              builder: (context, box, _) {
                final data = CalendarTimelineView.buildTimelineData(
                  watches: Boxes.getValidToHaveWornWatches(),
                  selectedYear: _selectedYear,
                  nowOverride: widget.nowOverride,
                );
                _selectedYear = data.selectedYear;

                if (data.days.isEmpty) {
                  _pageController?.dispose();
                  _pageController = null;
                  _pendingJumpToLatest = true;
                  return Column(
                    children: [
                      _buildYearSelector(context, data),
                      Expanded(
                        child: _buildEmptyYearState(context, l, data.selectedYear),
                      ),
                    ],
                  );
                }

                final int safeIndex = _pendingJumpToLatest
                    ? data.days.length - 1
                    : _currentPageIndex.clamp(0, data.days.length - 1);
                final CalendarTimelineDayEntry highlightedDay = data.days[safeIndex];

                return Column(
                  children: [
                    _buildYearSelector(context, data),
                    const SizedBox(height: 8),
                    _buildDayHeader(context, highlightedDay.date),
                    const SizedBox(height: 8),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final bool showScrubber = data.days.length > 1;
                          final double scrubberHeight = showScrubber ? 64.0 : 0.0;
                          final double maxCardByHeight =
                              (constraints.maxHeight - scrubberHeight - 78.0)
                                  .clamp(64.0, 340.0);
                          final double maxCardByWidth =
                              math.min(constraints.maxWidth * 0.66, 340.0);
                          final double cardDimension =
                              math.min(maxCardByHeight, maxCardByWidth);
                          final double viewportFraction =
                              ((cardDimension + 28.0) / constraints.maxWidth)
                                  .clamp(0.55, 0.82);
                          final PageController controller =
                              _ensurePageController(data.days.length, viewportFraction);

                          return Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Column(
                                children: [
                                  Expanded(
                                    child: PageView.builder(
                                      controller: controller,
                                      pageSnapping: false,
                                      physics: const _LooseCarouselScrollPhysics(
                                        parent: BouncingScrollPhysics(),
                                      ),
                                      itemCount: data.days.length,
                                      onPageChanged: (index) {
                                        if (!mounted || _isScrubbing || _currentPageIndex == index) {
                                          return;
                                        }
                                        setState(() {
                                          _currentPageIndex = index;
                                        });
                                      },
                                      itemBuilder: (context, index) {
                                        final entry = data.days[index];
                                        final bool isHighlighted = index == safeIndex;
                                        return Center(
                                          child: AnimatedScale(
                                            scale: isHighlighted ? 1.0 : 0.90,
                                            duration: const Duration(milliseconds: 180),
                                            curve: Curves.easeOut,
                                            child: AnimatedOpacity(
                                              opacity: isHighlighted ? 1.0 : 0.65,
                                              duration: const Duration(milliseconds: 180),
                                              child: _TimelineDayCard(
                                                entry: entry,
                                                cardDimension: cardDimension,
                                                onOpenWatch: (watch) {
                                                  Get.to(() => WatchView(currentWatch: watch));
                                                },
                                                onShowMultipleWatches: () =>
                                                    _showMultiWatchSheet(context, entry),
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                  if (showScrubber)
                                    _buildTimelineScrubber(context, data, controller),
                                ],
                              ),
                              if (showScrubber && _isScrubbing)
                                _buildFloatingScrubberMonthLabel(context, data),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          SizedBox(height: _bottomNavbarClearance(context)),
        ],
      ),
    );
  }

  double _bottomNavbarClearance(BuildContext context) {
    final bool showRightRail =
        WristTrackBottomNavBar.isRightCutoutPortraitDevice(context);
    final double mediaPaddingBottom = MediaQuery.paddingOf(context).bottom;
    final double viewPaddingBottom = MediaQuery.viewPaddingOf(context).bottom;
    if (showRightRail) {
      return math.max(16.0, viewPaddingBottom + 12.0);
    }
    return math.max(
      mediaPaddingBottom + 16.0,
      viewPaddingBottom + 88.0,
    );
  }

  Widget _buildYearSelector(BuildContext context, CalendarTimelineData data) {
    final int currentYearIdx = data.availableYears.indexOf(data.selectedYear);
    // availableYears is descending: [2026, 2025, 2024]
    final bool canGoPrevious =
        currentYearIdx != -1 && currentYearIdx < data.availableYears.length - 1;
    final bool canGoNext = currentYearIdx > 0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            tooltip: canGoPrevious
                ? data.availableYears[currentYearIdx + 1].toString()
                : null,
            icon: const FaIcon(FontAwesomeIcons.chevronLeft, size: 18),
            onPressed: canGoPrevious
                ? () => _selectYear(data.availableYears[currentYearIdx + 1])
                : null,
          ),
          Card(
            elevation: 2,
            margin: const EdgeInsets.symmetric(horizontal: 8.0),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 2.0),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: data.selectedYear,
                  icon: const SizedBox.shrink(),
                  iconSize: 0,
                  borderRadius: BorderRadius.circular(14),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                  disabledHint: Text(
                    data.selectedYear.toString(),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  items: data.availableYears
                      .map(
                        (year) => DropdownMenuItem<int>(
                          value: year,
                          child: Text(year.toString()),
                        ),
                      )
                      .toList(),
                  onChanged: data.availableYears.length > 1
                      ? (year) {
                          if (year != null) {
                            _selectYear(year);
                          }
                        }
                      : null,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip:
                canGoNext ? data.availableYears[currentYearIdx - 1].toString() : null,
            icon: const FaIcon(FontAwesomeIcons.chevronRight, size: 18),
            onPressed: canGoNext
                ? () => _selectYear(data.availableYears[currentYearIdx - 1])
                : null,
          ),
        ],
      ),
    );
  }

  Widget _buildDayHeader(BuildContext context, DateTime date) {
    final String weekday = WristCheckFormatter.getDay(date.weekday, false);
    final String formattedDate = WristCheckFormatter.getFormattedDate(date);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          weekday,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 2),
        Text(
          formattedDate,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).textTheme.bodySmall?.color,
              ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildTimelineScrubber(
    BuildContext context,
    CalendarTimelineData data,
    PageController controller,
  ) {
    final double maxIndex = (data.days.length - 1).toDouble();

    return Padding(
      padding: const EdgeInsets.fromLTRB(20.0, 4.0, 20.0, 0.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 6.0,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10.0),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 18.0),
              activeTrackColor: Theme.of(context).colorScheme.primary,
              inactiveTrackColor:
                  Theme.of(context).disabledColor.withValues(alpha: 0.25),
              thumbColor: Theme.of(context).colorScheme.primary,
            ),
            child: SizedBox(
              height: 32,
              child: ListenableBuilder(
                listenable: controller,
                builder: (context, _) {
                  double currentValue;
                  if (_isScrubbing) {
                    currentValue = _scrubValue.clamp(0.0, maxIndex);
                  } else if (controller.hasClients) {
                    currentValue =
                        (controller.page ?? _currentPageIndex.toDouble())
                            .clamp(0.0, maxIndex);
                  } else {
                    currentValue = _currentPageIndex.toDouble().clamp(0.0, maxIndex);
                  }

                  return Slider(
                    min: 0.0,
                    max: maxIndex,
                    value: currentValue,
                    onChangeStart: (value) {
                      setState(() {
                        _isScrubbing = true;
                        _scrubValue = value;
                      });
                    },
                    onChanged: (value) {
                      final int rounded =
                          value.round().clamp(0, data.days.length - 1);
                      setState(() {
                        _scrubValue = value;
                        _currentPageIndex = rounded;
                      });
                      if (controller.hasClients) {
                        final position = controller.position;
                        final double pageExtent = position.viewportDimension *
                            controller.viewportFraction;
                        final double targetPixels =
                            (position.minScrollExtent + value * pageExtent)
                                .clamp(position.minScrollExtent, position.maxScrollExtent);
                        controller.jumpTo(targetPixels);
                      }
                    },
                    onChangeEnd: (value) {
                      final int targetPage =
                          value.round().clamp(0, data.days.length - 1);
                      setState(() {
                        _isScrubbing = false;
                        _currentPageIndex = targetPage;
                      });
                      if (controller.hasClients) {
                        controller.animateToPage(
                          targetPage,
                          duration: const Duration(milliseconds: 160),
                          curve: Curves.easeOut,
                        );
                      }
                    },
                  );
                },
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  WristCheckFormatter.getFormattedShortMonthDay(
                    data.days.first.date,
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Text(
                  WristCheckFormatter.getFormattedShortMonthDay(
                    data.days.last.date,
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingScrubberMonthLabel(
    BuildContext context,
    CalendarTimelineData data,
  ) {
    final double maxIndex = (data.days.length - 1).toDouble();
    final double clampedValue = _scrubValue.clamp(0.0, maxIndex);
    final int dayIndex = clampedValue.round().clamp(0, data.days.length - 1);
    final double fraction = maxIndex > 0 ? (clampedValue / maxIndex) : 0.0;
    final String monthLabel = WristCheckFormatter.getFormattedShortMonth(
      data.days[dayIndex].date,
    );
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return Positioned(
      left: 16.0,
      right: 16.0,
      bottom: 58.0,
      child: IgnorePointer(
        child: Align(
          alignment: Alignment((fraction * 2.0) - 1.0, 1.0),
          child: Material(
            key: const ValueKey('timeline_scrubber_month_label'),
            elevation: 4,
            borderRadius: BorderRadius.circular(16),
            color: colorScheme.inverseSurface,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
              child: Text(
                monthLabel,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: colorScheme.onInverseSurface,
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyYearState(
    BuildContext context,
    AppLocalizations l,
    int year,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.watch_off_outlined,
              size: 48,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              l.noWatchesWornInYear(year),
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  void _showMultiWatchSheet(BuildContext context, CalendarTimelineDayEntry entry) {
    final l = AppLocalizations.of(context)!;
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20.0),
                  child: Text(
                    WristCheckFormatter.getFormattedDateWithDay(entry.date),
                    style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20.0, 2.0, 20.0, 12.0),
                  child: Text(
                    '${l.watchesWornInsightTitle} (${entry.watches.length})',
                    style: Theme.of(sheetContext).textTheme.bodySmall,
                  ),
                ),
                const Divider(height: 1),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: entry.watches.length,
                    itemBuilder: (context, index) {
                      final watch = entry.watches[index];
                      int primaryIndex = 0;
                      try {
                        primaryIndex = watch.primaryImageIndex ?? 0;
                      } catch (_) {
                        primaryIndex = 0;
                      }
                      final File? thumbFile = ImagesUtil.getThumbnailSync(
                        watch,
                        primaryIndex,
                      );
                      return ListTile(
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: thumbFile != null
                              ? Image.file(
                                  thumbFile,
                                  width: 48,
                                  height: 48,
                                  cacheWidth: 120,
                                  fit: BoxFit.cover,
                                )
                              : Container(
                                  width: 48,
                                  height: 48,
                                  color: Theme.of(context)
                                      .disabledColor
                                      .withValues(alpha: 0.12),
                                  child: Icon(
                                    Icons.watch,
                                    color: Theme.of(context).disabledColor,
                                  ),
                                ),
                        ),
                        title: Text(
                          watch.toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          Get.to(() => WatchView(currentWatch: watch));
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TimelineDayCard extends StatelessWidget {
  const _TimelineDayCard({
    required this.entry,
    required this.cardDimension,
    required this.onOpenWatch,
    required this.onShowMultipleWatches,
  });

  final CalendarTimelineDayEntry entry;
  final double cardDimension;
  final ValueChanged<Watches> onOpenWatch;
  final VoidCallback onShowMultipleWatches;

  File? _resolveMainImage(Watches watch) {
    int primaryIndex = 0;
    try {
      primaryIndex = watch.primaryImageIndex ?? 0;
    } catch (_) {
      primaryIndex = 0;
    }
    return ImagesUtil.getImageSync(watch, primaryIndex) ??
        ImagesUtil.getThumbnailSync(watch, primaryIndex);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final watches = entry.watches;

    if (watches.isEmpty) {
      return SizedBox(
        width: cardDimension,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: cardDimension,
              height: cardDimension,
              decoration: BoxDecoration(
                color: Theme.of(context).disabledColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: Theme.of(context).disabledColor.withValues(alpha: 0.25),
                ),
              ),
              child: Icon(
                Icons.watch_off_outlined,
                size: 56,
                color: Theme.of(context).disabledColor,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              l.noWatchWornOnDay,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Theme.of(context).disabledColor,
                  ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      );
    }

    if (watches.length == 1) {
      final watch = watches.first;
      return SizedBox(
        width: cardDimension,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => onOpenWatch(watch),
              child: _buildWatchImageSurface(
                context,
                watch: watch,
                dimension: cardDimension,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              watch.toString(),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      );
    }

    // Multiple watches: Stacked / fanned card with count badge
    final double frontDimension = cardDimension - 16.0;
    return SizedBox(
      width: cardDimension,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onShowMultipleWatches,
            child: SizedBox(
              width: cardDimension,
              height: cardDimension,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  if (watches.length >= 3)
                    Transform.translate(
                      offset: const Offset(-10, 5),
                      child: Transform.rotate(
                        angle: -0.06,
                        child: _buildWatchImageSurface(
                          context,
                          watch: watches[2],
                          dimension: frontDimension,
                          elevation: 2,
                        ),
                      ),
                    ),
                  Transform.translate(
                    offset: const Offset(10, 4),
                    child: Transform.rotate(
                      angle: 0.06,
                      child: _buildWatchImageSurface(
                        context,
                        watch: watches[1],
                        dimension: frontDimension,
                        elevation: 3,
                      ),
                    ),
                  ),
                  Stack(
                    children: [
                      _buildWatchImageSurface(
                        context,
                        watch: watches.first,
                        dimension: frontDimension,
                        elevation: 5,
                      ),
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.primary,
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black26,
                                blurRadius: 4,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.layers_outlined,
                                size: 14,
                                color: Theme.of(context).colorScheme.onPrimary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                l.nWatches(watches.length),
                                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                      color: Theme.of(context).colorScheme.onPrimary,
                                      fontWeight: FontWeight.bold,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            watches.map((w) => w.toString()).join(' · '),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildWatchImageSurface(
    BuildContext context, {
    required Watches watch,
    required double dimension,
    double elevation = 4,
  }) {
    final File? imageFile = _resolveMainImage(watch);
    final double devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    final int targetCacheWidth = (dimension * devicePixelRatio).round().clamp(300, 1200);

    return Material(
      elevation: elevation,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      color: Theme.of(context).cardColor,
      child: Container(
        width: dimension,
        height: dimension,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.25),
          ),
        ),
        child: imageFile != null
            ? Image.file(
                imageFile,
                width: dimension,
                height: dimension,
                cacheWidth: targetCacheWidth,
                fit: BoxFit.cover,
              )
            : Container(
                color: Theme.of(context).disabledColor.withValues(alpha: 0.1),
                child: Center(
                  child: Icon(
                    Icons.watch,
                    size: dimension * 0.35,
                    color: Theme.of(context).disabledColor,
                  ),
                ),
              ),
      ),
    );
  }
}

class _LooseCarouselScrollPhysics extends ScrollPhysics {
  const _LooseCarouselScrollPhysics({super.parent});

  // Higher drag coefficient (closer to 1.0) produces lower fluid resistance so
  // brisk swipes coast through many days before decelerating smoothly onto a card.
  static const double _drag = 0.35;

  @override
  _LooseCarouselScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return _LooseCarouselScrollPhysics(parent: buildParent(ancestor));
  }

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    if ((velocity <= 0.0 && position.pixels <= position.minScrollExtent) ||
        (velocity >= 0.0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }

    if (position is! PageMetrics ||
        position.viewportDimension <= 0 ||
        position.maxScrollExtent <= position.minScrollExtent) {
      return super.createBallisticSimulation(position, velocity);
    }

    final Tolerance tolerance = toleranceFor(position);
    final double pageExtent = position.viewportDimension * position.viewportFraction;
    if (pageExtent <= 0) {
      return super.createBallisticSimulation(position, velocity);
    }

    final double minExtent = position.minScrollExtent;
    final double maxExtent = position.maxScrollExtent;
    final int maxPageIndex = ((maxExtent - minExtent) / pageExtent).round();

    final bool hasFlingVelocity = velocity.abs() > tolerance.velocity;
    final double naturalEndPixels = hasFlingVelocity
        ? FrictionSimulation(
            _drag,
            position.pixels,
            velocity,
            tolerance: tolerance,
          ).x(double.infinity)
        : position.pixels;

    final int settlingPage = ((naturalEndPixels - minExtent) / pageExtent)
        .round()
        .clamp(0, maxPageIndex);
    final double settlingPixels =
        (minExtent + settlingPage * pageExtent).clamp(minExtent, maxExtent);

    if (!hasFlingVelocity &&
        (settlingPixels - position.pixels).abs() < tolerance.distance) {
      return null;
    }

    final double delta = settlingPixels - position.pixels;
    if (!hasFlingVelocity ||
        delta.abs() <= tolerance.distance ||
        delta.sign != velocity.sign) {
      return ScrollSpringSimulation(
        spring,
        position.pixels,
        settlingPixels,
        velocity,
        tolerance: tolerance,
      );
    }

    return FrictionSimulation.through(
      position.pixels,
      settlingPixels,
      velocity,
      tolerance.velocity * velocity.sign,
    );
  }
}
