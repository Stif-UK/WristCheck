import 'dart:io';

import 'package:flutter/material.dart';
import 'package:wristcheck/config.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/ai_recap_insight.dart';
import 'package:wristcheck/model/enums/wrist_recap_enums.dart';
import 'package:wristcheck/model/watches.dart';
import 'package:wristcheck/ui/widgets/wrist_reason_title.dart';
import 'package:wristcheck/util/helper_classes.dart';
import 'package:wristcheck/util/recap_insight_payload_builder.dart';

/// Export format / aspect ratio for [AiRecapShareCard].
enum AiRecapShareFormat {
  portrait4x5,
  story9x16,
}

extension AiRecapShareFormatMeta on AiRecapShareFormat {
  Size get logicalSize {
    switch (this) {
      case AiRecapShareFormat.portrait4x5:
        return const Size(400, 500);
      case AiRecapShareFormat.story9x16:
        return const Size(360, 640);
    }
  }

  /// Export pixel ratio targeting crisp 1080px-wide social cards:
  /// - 4:5  => 400x500 * 2.7 = 1080x1350
  /// - 9:16 => 360x640 * 3.0 = 1080x1920
  double get exportPixelRatio {
    switch (this) {
      case AiRecapShareFormat.portrait4x5:
        return 2.7;
      case AiRecapShareFormat.story9x16:
        return 3.0;
    }
  }

  String get analyticsName {
    switch (this) {
      case AiRecapShareFormat.portrait4x5:
        return 'portrait_4_5';
      case AiRecapShareFormat.story9x16:
        return 'story_9_16';
    }
  }

  double get cropRatioX {
    switch (this) {
      case AiRecapShareFormat.portrait4x5:
        return 4;
      case AiRecapShareFormat.story9x16:
        return 9;
    }
  }

  double get cropRatioY {
    switch (this) {
      case AiRecapShareFormat.portrait4x5:
        return 5;
      case AiRecapShareFormat.story9x16:
        return 16;
    }
  }

  int get exportMaxWidth => (logicalSize.width * exportPixelRatio).round();

  int get exportMaxHeight => (logicalSize.height * exportPixelRatio).round();
}

/// Visual representation of a single watch included on the share card.
@immutable
class AiRecapShareWatchItem {
  const AiRecapShareWatchItem({
    required this.label,
    required this.wearCount,
    required this.sharePercent,
    this.imageFile,
    this.imageProvider,
  });

  final String label;
  final int wearCount;
  final double sharePercent;
  final File? imageFile;
  final ImageProvider? imageProvider;

  ImageProvider? resolveImageProvider() {
    if (imageProvider != null) return imageProvider;
    final file = imageFile;
    if (file != null && file.existsSync()) {
      return FileImage(file);
    }
    return null;
  }
}

/// Immutable presentation data required to render [AiRecapShareCard], supporting
/// both AI-enhanced recaps ([insight] != null) and stats-only recaps across
/// every [WristRecapEnums] period.
@immutable
class AiRecapShareData {
  const AiRecapShareData({
    this.insight,
    this.periodType = WristRecapEnums.monthly,
    String? periodKey,
    required this.periodHeaderText,
    required this.totalWears,
    required this.uniqueWatchesWorn,
    required this.topWatchSharePercent,
    required this.longestStreakDays,
    required this.topWatches,
    this.topBrand,
    this.topCategory,
    this.wearsPerDay,
    this.boughtCount = 0,
    this.soldCount = 0,
  }) : _explicitPeriodKey = periodKey;

  final AiRecapInsight? insight;
  final WristRecapEnums periodType;
  final String? _explicitPeriodKey;
  final String periodHeaderText;
  final int totalWears;
  final int uniqueWatchesWorn;
  final double topWatchSharePercent;
  final int longestStreakDays;
  final List<AiRecapShareWatchItem> topWatches;
  final String? topBrand;
  final String? topCategory;
  final double? wearsPerDay;
  final int boughtCount;
  final int soldCount;

  String get periodKey => _explicitPeriodKey ?? insight?.periodKey ?? '';

  /// Formats a clean plain-text recap suitable for Copy / forum pasting.
  ///
  /// When [includeAiInsights] is true and [insight] is present, delegates to
  /// [AiRecapInsight.toPlainText]. Otherwise formats a clean stats-only summary.
  String toPlainText({bool includeAiInsights = true}) {
    if (includeAiInsights && insight != null) {
      return insight!.toPlainText(periodHeaderText);
    }

    final buffer = StringBuffer();
    buffer.writeln('$periodHeaderText — Wrist Recap');
    buffer.writeln();

    final summaryParts = <String>[
      '$totalWears ${totalWears == 1 ? 'wear' : 'wears'}',
      '$uniqueWatchesWorn ${uniqueWatchesWorn == 1 ? 'watch' : 'watches'}',
      if (longestStreakDays > 0) '${longestStreakDays}d best streak',
    ];
    buffer.writeln(summaryParts.join(' · '));

    if (topWatches.isNotEmpty) {
      buffer.writeln();
      for (int i = 0; i < topWatches.take(5).length; i++) {
        final w = topWatches[i];
        buffer.writeln(
          '${i + 1}. ${w.label} — ${w.wearCount}× (${w.sharePercent.round()}%)',
        );
      }
    }

    final extras = <String>[
      if (topBrand != null && topBrand!.trim().isNotEmpty)
        'Top Brand: ${topBrand!.trim()}',
      if (topCategory != null && topCategory!.trim().isNotEmpty)
        'Top Style: ${topCategory!.trim()}',
      if (boughtCount > 0) '+$boughtCount bought',
      if (soldCount > 0) '-$soldCount sold',
    ];
    if (extras.isNotEmpty) {
      buffer.writeln();
      buffer.writeln(extras.join(' · '));
    }

    return buffer.toString().trim();
  }

  /// Builds [AiRecapShareData] from live WristRecap data and optional
  /// [AiRecapInsight] / [RecapConsolidatedPayload].
  factory AiRecapShareData.fromRecap({
    AiRecapInsight? insight,
    WristRecapEnums? periodType,
    required String periodHeaderText,
    required List<WornWatchesClass> watchesWorn,
    RecapConsolidatedPayload? payload,
    Map<Watches, File?> resolvedImages = const {},
    int? month,
    int? year,
    DateTime? startDate,
    DateTime? endDate,
    String? topBrand,
    String? topCategory,
    double? wearsPerDay,
    int boughtCount = 0,
    int soldCount = 0,
  }) {
    final effectivePeriodType =
        periodType ?? insight?.periodType ?? WristRecapEnums.monthly;

    final sorted = List<WornWatchesClass>.from(watchesWorn)
      ..sort((a, b) => b.count.compareTo(a.count));

    final int computedTotalWears =
        sorted.fold<int>(0, (sum, item) => sum + item.count);
    final int totalWears =
        computedTotalWears > 0 ? computedTotalWears : (payload?.totalWears ?? 0);

    final int uniqueWatches = sorted.isNotEmpty
        ? sorted.length
        : ((payload?.summaryData['period'] is Map
                ? (payload!.summaryData['period']['uniqueWatchesWorn'] as num?)
                    ?.toInt()
                : null) ??
            0);

    final topItems = <AiRecapShareWatchItem>[];
    for (final entry in sorted.take(6)) {
      final share = totalWears > 0 ? (entry.count / totalWears) * 100.0 : 0.0;
      final label = '${entry.watch.manufacturer} ${entry.watch.model}'.trim();
      topItems.add(
        AiRecapShareWatchItem(
          label: label.isNotEmpty ? label : entry.watch.toString().trim(),
          wearCount: entry.count,
          sharePercent: share,
          imageFile: resolvedImages[entry.watch],
        ),
      );
    }

    // Fallback to payload wornWatches if watchesWorn list wasn't populated
    if (topItems.isEmpty && payload != null) {
      final rawWorn = payload.summaryData['wornWatches'];
      if (rawWorn is List) {
        for (final item in rawWorn.take(6)) {
          if (item is Map) {
            final label =
                '${item['manufacturer'] ?? ''} ${item['model'] ?? ''}'.trim();
            final count = (item['wearCount'] as num?)?.toInt() ?? 0;
            final share = (item['sharePercent'] as num?)?.toDouble() ?? 0.0;
            if (label.isNotEmpty) {
              topItems.add(
                AiRecapShareWatchItem(
                  label: label,
                  wearCount: count,
                  sharePercent: share,
                ),
              );
            }
          }
        }
      }
    }

    final double topShare = topItems.isNotEmpty
        ? topItems.first.sharePercent
        : ((payload?.summaryData['rotation'] is Map
                ? (payload!.summaryData['rotation']['topWatchSharePercent']
                        as num?)
                    ?.toDouble()
                : null) ??
            0.0);

    int longestStreak = _extractLongestStreakFromPayload(payload);
    if (longestStreak == 0 && sorted.isNotEmpty) {
      longestStreak = _computeLongestStreakFromWorn(
        sorted,
        periodType: effectivePeriodType,
        month: month,
        year: year,
        startDate: startDate,
        endDate: endDate,
      );
    }

    final resolvedKey = _resolvePeriodKey(
      insight: insight,
      periodType: effectivePeriodType,
      month: month,
      year: year,
    );

    final resolvedTopBrand = _cleanOptional(topBrand) ??
        (sorted.isNotEmpty ? _cleanOptional(sorted.first.watch.manufacturer) : null);

    return AiRecapShareData(
      insight: insight,
      periodType: effectivePeriodType,
      periodKey: resolvedKey,
      periodHeaderText: periodHeaderText,
      totalWears: totalWears,
      uniqueWatchesWorn: uniqueWatches,
      topWatchSharePercent: topShare,
      longestStreakDays: longestStreak,
      topWatches: topItems,
      topBrand: resolvedTopBrand,
      topCategory: _cleanOptional(topCategory),
      wearsPerDay: wearsPerDay,
      boughtCount: boughtCount,
      soldCount: soldCount,
    );
  }

  static String? _cleanOptional(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static String _resolvePeriodKey({
    required AiRecapInsight? insight,
    required WristRecapEnums periodType,
    int? month,
    int? year,
  }) {
    if (insight != null && insight.periodKey.isNotEmpty) {
      return insight.periodKey;
    }
    switch (periodType) {
      case WristRecapEnums.monthly:
        if (year != null && month != null) {
          return RecapInsightPayloadBuilder.formatPeriodKey(
            periodType,
            month: month,
            year: year,
          );
        }
        return 'monthly';
      case WristRecapEnums.annually:
        if (year != null) {
          return RecapInsightPayloadBuilder.formatPeriodKey(
            periodType,
            month: 1,
            year: year,
          );
        }
        return 'annually';
      case WristRecapEnums.last30days:
        return '30d';
      case WristRecapEnums.last90days:
        return '90d';
      case WristRecapEnums.last365days:
        return '365d';
      case WristRecapEnums.allData:
        return 'all_time';
      case WristRecapEnums.sinceLastPurchase:
        return 'since_purchase';
      case WristRecapEnums.betweenDates:
        return 'custom';
    }
  }

  static int _extractLongestStreakFromPayload(
    RecapConsolidatedPayload? payload,
  ) {
    if (payload == null) return 0;
    final rawWorn = payload.summaryData['wornWatches'];
    if (rawWorn is! List) return 0;
    int maxStreak = 0;
    for (final entry in rawWorn) {
      if (entry is Map) {
        final streak = (entry['longestStreakDays'] as num?)?.toInt() ?? 0;
        if (streak > maxStreak) maxStreak = streak;
      }
    }
    return maxStreak;
  }

  static int _computeLongestStreakFromWorn(
    List<WornWatchesClass> worn, {
    required WristRecapEnums periodType,
    int? month,
    int? year,
    DateTime? startDate,
    DateTime? endDate,
  }) {
    final now = WristCheckConfig.getNow();
    final today = DateTime(now.year, now.month, now.day, 23, 59, 59);
    DateTime? rangeStart;
    DateTime? rangeEnd;

    switch (periodType) {
      case WristRecapEnums.last30days:
        rangeStart = DateTime(now.year, now.month, now.day)
            .subtract(const Duration(days: 30));
        rangeEnd = today;
      case WristRecapEnums.last90days:
        rangeStart = DateTime(now.year, now.month, now.day)
            .subtract(const Duration(days: 90));
        rangeEnd = today;
      case WristRecapEnums.last365days:
        rangeStart = DateTime(now.year, now.month, now.day)
            .subtract(const Duration(days: 365));
        rangeEnd = today;
      case WristRecapEnums.betweenDates:
        if (startDate != null && endDate != null) {
          rangeStart = DateTime(startDate.year, startDate.month, startDate.day);
          rangeEnd =
              DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59);
        }
      case WristRecapEnums.monthly:
      case WristRecapEnums.annually:
      case WristRecapEnums.allData:
      case WristRecapEnums.sinceLastPurchase:
        break;
    }

    int maxStreak = 0;
    for (final entry in worn) {
      final wears = entry.watch.wearList.where((d) {
        if (periodType == WristRecapEnums.monthly) {
          if (year != null && d.year != year) return false;
          if (month != null && d.month != month) return false;
          return true;
        }
        if (periodType == WristRecapEnums.annually) {
          if (year != null && d.year != year) return false;
          return true;
        }
        if (rangeStart != null && d.isBefore(rangeStart)) return false;
        if (rangeEnd != null && d.isAfter(rangeEnd)) return false;
        return true;
      }).toList();
      if (wears.isEmpty) continue;
      final streak =
          RecapInsightPayloadBuilder.computeLongestStreakInPeriod(wears);
      if (streak > maxStreak) maxStreak = streak;
    }
    return maxStreak == 0 && worn.isNotEmpty ? 1 : maxStreak;
  }
}

/// Self-contained, fixed-size shareable graphic card displaying the user's top
/// worn watches, mini stats, wear-share bar, and either an AI Recap insight or
/// a ranked rotation & collection stats breakdown.
///
/// Designed for crisp PNG capture at [AiRecapShareFormat.logicalSize] with
/// strict overflow protection across both Portrait (4:5) and Story (9:16).
class AiRecapShareCard extends StatelessWidget {
  const AiRecapShareCard({
    super.key,
    required this.data,
    this.format = AiRecapShareFormat.portrait4x5,
    this.showAiInsights = true,
    this.showUnwornSpotlight = true,
    this.showRotationTip = false,
    this.lightTheme = false,
    this.backgroundImageFile,
    this.backgroundImageProvider,
  });

  final AiRecapShareData data;
  final AiRecapShareFormat format;
  final bool showAiInsights;
  final bool showUnwornSpotlight;
  final bool showRotationTip;
  final bool lightTheme;
  final File? backgroundImageFile;
  final ImageProvider? backgroundImageProvider;

  static const List<Color> _segmentPalette = [
    Color(0xFF39A5C0), // WristTrack teal
    Color(0xFFE0A458), // Warm horology gold
    Color(0xFF6C8EAD), // Steel slate blue
    Color(0xFFD97757), // Copper terracotta
    Color(0xFF5FA896), // Sage patina
    Color(0xFF9B8AC4), // Muted horology violet
  ];

  ImageProvider? _resolveBackgroundProvider() {
    if (backgroundImageProvider != null) return backgroundImageProvider;
    final file = backgroundImageFile;
    if (file != null && file.existsSync()) {
      return FileImage(file);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final size = format.logicalSize;
    final bool isStory = format == AiRecapShareFormat.story9x16;
    final bgProvider = _resolveBackgroundProvider();
    final bool hasBackgroundImage = bgProvider != null;
    final palette = _ShareCardPalette.fromBrightness(
      lightTheme: lightTheme,
      hasBackgroundImage: hasBackgroundImage,
    );
    final insight = data.insight;
    final bool hasActiveAiInsight = showAiInsights && insight != null;

    final bool displaySpotlight = hasActiveAiInsight &&
        showUnwornSpotlight &&
        insight.unwornSpotlight != null &&
        insight.unwornSpotlight!.trim().isNotEmpty;
    final bool displayTip = hasActiveAiInsight &&
        showRotationTip &&
        insight.rotationTip != null &&
        insight.rotationTip!.trim().isNotEmpty;

    final double sectionGap = isStory
        ? (hasBackgroundImage ? 12 : 14)
        : (hasBackgroundImage ? 8 : 10);
    final double verticalPadding = isStory
        ? (hasBackgroundImage ? 16 : 18)
        : (hasBackgroundImage ? 13 : 16);

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: SizedBox(
        width: size.width,
        height: size.height,
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [palette.bgTop, palette.bgBottom],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: palette.outerBorder, width: 1.2),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (hasBackgroundImage) ...[
                Positioned.fill(
                  child: Image(
                    key: const Key('share_card_background_image'),
                    image: bgProvider,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [palette.scrimTop, palette.scrimBottom],
                      ),
                    ),
                  ),
                ),
              ],
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: verticalPadding,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(
                      l10n,
                      palette,
                      hasActiveAiInsight: hasActiveAiInsight,
                      hasBackgroundImage: hasBackgroundImage,
                    ),
                    SizedBox(height: sectionGap),
                    if (data.topWatches.isNotEmpty) ...[
                      _buildHeroWatches(palette, isStory: isStory),
                      SizedBox(height: sectionGap),
                    ],
                    _buildStatsAndBar(l10n, palette, isStory: isStory),
                    SizedBox(height: sectionGap),
                    Expanded(
                      child: hasActiveAiInsight
                          ? _buildInsightBlock(
                              l10n,
                              palette,
                              insight: insight,
                              isStory: isStory,
                              displaySpotlight: displaySpotlight,
                              displayTip: displayTip,
                            )
                          : _buildStatsBreakdownBlock(
                              l10n,
                              palette,
                              isStory: isStory,
                            ),
                    ),
                    SizedBox(height: isStory ? 9 : 7),
                    _buildFooter(
                      l10n,
                      palette,
                      hasActiveAiInsight: hasActiveAiInsight,
                      hasBackgroundImage: hasBackgroundImage,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(
    AppLocalizations l10n,
    _ShareCardPalette palette, {
    required bool hasActiveAiInsight,
    required bool hasBackgroundImage,
  }) {
    final Widget titleColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasActiveAiInsight) ...[
          WristReasonTitle(
            brandTitle: l10n.aiRecapBannerTitle,
            suffix: l10n.aiRecapBannerTitleSuffix,
            style: TextStyle(
              color: palette.accent,
              fontSize: 16,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            l10n.aiRecapShareCardHeaderSubtitle(data.periodHeaderText),
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ] else ...[
          Text(
            l10n.aiRecapShareCardTitleGeneric,
            style: TextStyle(
              fontFamily: WristReasonTitle.brandFontFamily,
              color: palette.accent,
              fontSize: 16,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
              height: 1.15,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            data.periodHeaderText,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ],
    );

    final Widget titleSection = hasBackgroundImage
        ? Align(
            alignment: Alignment.centerLeft,
            child: Container(
              key: const Key('share_card_header_pill'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: palette.pillSurface,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: palette.pillBorder),
                boxShadow: palette.panelShadows,
              ),
              child: titleColumn,
            ),
          )
        : titleColumn;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: titleSection),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: hasBackgroundImage ? palette.pillSurface : palette.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: hasBackgroundImage
                  ? palette.pillBorder
                  : palette.surfaceBorder,
            ),
            boxShadow: palette.panelShadows,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipOval(
                child: Image.asset(
                  'assets/icon/drawerheader.png',
                  width: 18,
                  height: 18,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Icon(
                    Icons.watch_outlined,
                    size: 16,
                    color: palette.accent,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Text(
                'WristTrack',
                style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHeroWatches(
    _ShareCardPalette palette, {
    required bool isStory,
  }) {
    final heroes = data.topWatches.take(3).toList();
    if (heroes.length == 1) {
      return _buildSingleHeroWatch(heroes.first, palette, isStory: isStory);
    }
    return Row(
      children: [
        for (int i = 0; i < heroes.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: _buildMultiHeroTile(
              heroes[i],
              rank: i + 1,
              palette: palette,
              isStory: isStory,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSingleHeroWatch(
    AiRecapShareWatchItem item,
    _ShareCardPalette palette, {
    required bool isStory,
  }) {
    final double thumbSize = isStory ? 74 : 66;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.accent.withValues(alpha: 0.45)),
        boxShadow: palette.panelShadows,
      ),
      child: Row(
        children: [
          _buildWatchThumbnail(
            item,
            dimension: thumbSize,
            palette: palette,
            isTopRank: true,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildRankBadge(1, palette),
                const SizedBox(height: 5),
                Text(
                  item.label,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  '${item.wearCount}× · ${item.sharePercent.round()}%',
                  style: TextStyle(
                    color: palette.accent,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMultiHeroTile(
    AiRecapShareWatchItem item, {
    required int rank,
    required _ShareCardPalette palette,
    required bool isStory,
  }) {
    final bool isFirst = rank == 1;
    final double thumbSize = isStory ? 64 : 58;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: isFirst
              ? palette.accent.withValues(alpha: 0.55)
              : palette.surfaceBorder,
          width: isFirst ? 1.2 : 1.0,
        ),
        boxShadow: palette.panelShadows,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              _buildWatchThumbnail(
                item,
                dimension: thumbSize,
                palette: palette,
                isTopRank: isFirst,
              ),
              Positioned(
                top: -4,
                right: -4,
                child: _buildRankBadge(rank, palette),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            item.label,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              height: 1.15,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            '${item.wearCount}× · ${item.sharePercent.round()}%',
            style: TextStyle(
              color: isFirst ? palette.accent : palette.textSecondary,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildRankBadge(int rank, _ShareCardPalette palette) {
    final bool isFirst = rank == 1;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: isFirst ? palette.accent : palette.chipBackground,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '#$rank',
        style: TextStyle(
          color: isFirst ? Colors.white : palette.textSecondary,
          fontSize: 9,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _buildWatchThumbnail(
    AiRecapShareWatchItem item, {
    required double dimension,
    required _ShareCardPalette palette,
    required bool isTopRank,
  }) {
    final provider = item.resolveImageProvider();
    return Container(
      width: dimension,
      height: dimension,
      decoration: BoxDecoration(
        color: palette.placeholderBg,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: isTopRank
              ? palette.accent.withValues(alpha: 0.7)
              : palette.surfaceBorder,
          width: isTopRank ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: provider != null
          ? Image(
              image: provider,
              width: dimension,
              height: dimension,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _buildPlaceholderIcon(
                dimension: dimension,
                palette: palette,
              ),
            )
          : _buildPlaceholderIcon(dimension: dimension, palette: palette),
    );
  }

  Widget _buildPlaceholderIcon({
    required double dimension,
    required _ShareCardPalette palette,
  }) {
    return Center(
      child: Icon(
        Icons.watch_outlined,
        size: dimension * 0.48,
        color: palette.textMuted,
      ),
    );
  }

  Widget _buildStatsAndBar(
    AppLocalizations l10n,
    _ShareCardPalette palette, {
    required bool isStory,
  }) {
    final streakText = data.longestStreakDays > 0
        ? l10n.aiRecapShareStatStreakDays(data.longestStreakDays)
        : '—';

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: 10,
        vertical: isStory ? 10 : 8,
      ),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: palette.surfaceBorder),
        boxShadow: palette.panelShadows,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _buildStatCell(
                value: data.totalWears.toString(),
                label: l10n.aiRecapShareStatWears,
                palette: palette,
              ),
              _buildStatDivider(palette),
              _buildStatCell(
                value: data.uniqueWatchesWorn.toString(),
                label: l10n.aiRecapShareStatWatches,
                palette: palette,
              ),
              _buildStatDivider(palette),
              _buildStatCell(
                value: '${data.topWatchSharePercent.round()}%',
                label: l10n.aiRecapShareStatTopShare,
                palette: palette,
              ),
              _buildStatDivider(palette),
              _buildStatCell(
                value: streakText,
                label: l10n.aiRecapShareStatStreak,
                palette: palette,
              ),
            ],
          ),
          if (data.topWatches.isNotEmpty) ...[
            const SizedBox(height: 8),
            _buildStackedShareBar(l10n, palette),
          ],
        ],
      ),
    );
  }

  Widget _buildStatCell({
    required String value,
    required String label,
    required _ShareCardPalette palette,
  }) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w800,
              height: 1.1,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: palette.textMuted,
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildStatDivider(_ShareCardPalette palette) {
    return Container(
      width: 1,
      height: 24,
      color: palette.surfaceBorder,
    );
  }

  Widget _buildStackedShareBar(
    AppLocalizations l10n,
    _ShareCardPalette palette,
  ) {
    final segments = data.topWatches.take(5).toList();
    final double accountedPercent = segments.fold<double>(
      0.0,
      (sum, item) => sum + item.sharePercent,
    );
    final double remainingPercent = (100.0 - accountedPercent).clamp(0.0, 100.0);
    final bool hasOther = remainingPercent >= 1.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: SizedBox(
            height: 7,
            child: Row(
              children: [
                for (int i = 0; i < segments.length; i++)
                  if (segments[i].sharePercent > 0)
                    Expanded(
                      flex: (segments[i].sharePercent * 10).round().clamp(1, 1000),
                      child: Container(
                        color: _segmentPalette[i % _segmentPalette.length],
                      ),
                    ),
                if (hasOther)
                  Expanded(
                    flex: (remainingPercent * 10).round().clamp(1, 1000),
                    child: Container(color: palette.otherBarColor),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (int i = 0; i < segments.take(3).length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: _segmentPalette[i % _segmentPalette.length],
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        segments[i].label,
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (hasOther && segments.length <= 2) ...[
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: palette.otherBarColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    l10n.aiRecapShareOtherWatches,
                    style: TextStyle(
                      color: palette.textMuted,
                      fontSize: 9.5,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildInsightBlock(
    AppLocalizations l10n,
    _ShareCardPalette palette, {
    required AiRecapInsight insight,
    required bool isStory,
    required bool displaySpotlight,
    required bool displayTip,
  }) {
    final int optionalSectionsCount =
        (displaySpotlight ? 1 : 0) + (displayTip ? 1 : 0);

    // Carefully budget line counts by format and active optional sections so
    // nothing can ever overflow the fixed export frame.
    final int summaryMaxLines = isStory
        ? (optionalSectionsCount == 2 ? 3 : 4)
        : (optionalSectionsCount == 2
            ? 2
            : optionalSectionsCount == 1
                ? 3
                : 4);

    final int highlightsToShow = isStory
        ? (optionalSectionsCount == 2 ? 1 : 2)
        : (optionalSectionsCount == 0 ? 1 : 0);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isStory ? 13 : 11),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.surfaceBorder),
        boxShadow: palette.panelShadows,
      ),
      clipBehavior: Clip.hardEdge,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            insight.headline,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: isStory ? 15 : 14,
              fontWeight: FontWeight.w800,
              height: 1.2,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          SizedBox(height: isStory ? 7 : 5),
          Text(
            insight.summary,
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: isStory ? 12 : 11.5,
              height: 1.35,
            ),
            maxLines: summaryMaxLines,
            overflow: TextOverflow.ellipsis,
          ),
          if (highlightsToShow > 0 && insight.highlights.isNotEmpty) ...[
            SizedBox(height: isStory ? 8 : 6),
            for (final item in insight.highlights.take(highlightsToShow))
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: palette.accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        item,
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 11,
                          height: 1.3,
                        ),
                        maxLines: isStory ? 2 : 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (displaySpotlight || displayTip) const Spacer(),
          if (displaySpotlight) ...[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                color: palette.accent.withValues(alpha: lightTheme ? 0.10 : 0.14),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.watch_later_outlined,
                    size: 13,
                    color: palette.accent,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      insight.unwornSpotlight!.trim(),
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 10.5,
                        height: 1.28,
                      ),
                      maxLines: isStory ? 2 : (displayTip ? 1 : 2),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (displayTip) ...[
            const SizedBox(height: 5),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.tips_and_updates_outlined,
                  size: 13,
                  color: palette.goldAccent,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    insight.rotationTip!.trim(),
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 10.5,
                      height: 1.25,
                    ),
                    maxLines: isStory ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatsBreakdownBlock(
    AppLocalizations l10n,
    _ShareCardPalette palette, {
    required bool isStory,
  }) {
    final highlightPills = _buildHighlightPills(
      l10n,
      palette,
      maxPills: isStory ? 4 : 3,
    );
    final bool hasPills = highlightPills.isNotEmpty;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: isStory ? 12 : 11,
        vertical: isStory ? 11 : 9,
      ),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.surfaceBorder),
        boxShadow: palette.panelShadows,
      ),
      clipBehavior: Clip.hardEdge,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double titleBudget = data.topWatches.isNotEmpty ? 20.0 : 0.0;
          final double pillsBudget = hasPills ? (isStory ? 52.0 : 48.0) : 0.0;
          final double rowBudget = isStory ? 30.0 : 28.0;
          final double availableForRows =
              (constraints.maxHeight - titleBudget - pillsBudget).clamp(0, 400);
          final int maxRows = (availableForRows / rowBudget)
              .floor()
              .clamp(0, isStory ? 6 : 4);
          final rows = data.topWatches.take(maxRows).toList();
          final double maxShare = rows.isNotEmpty
              ? rows.first.sharePercent.clamp(1.0, 100.0)
              : 100.0;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (rows.isNotEmpty) ...[
                Text(
                  l10n.aiRecapShareBreakdownTitle,
                  style: TextStyle(
                    color: palette.textMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                    height: 1.1,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                SizedBox(height: isStory ? 6 : 5),
                for (int i = 0; i < rows.length; i++)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: i == rows.length - 1 ? 0 : (isStory ? 6 : 4),
                    ),
                    child: _buildRankedWatchRow(
                      rows[i],
                      rank: i + 1,
                      color: _segmentPalette[i % _segmentPalette.length],
                      fillRatio:
                          (rows[i].sharePercent / maxShare).clamp(0.06, 1.0),
                      palette: palette,
                      isStory: isStory,
                    ),
                  ),
              ],
              if (hasPills) ...[
                const Spacer(),
                Container(
                  height: 1,
                  margin: EdgeInsets.only(bottom: isStory ? 7 : 5),
                  color: palette.surfaceBorder,
                ),
                Row(
                  children: [
                    for (int i = 0; i < highlightPills.length; i++) ...[
                      if (i > 0) const SizedBox(width: 6),
                      Expanded(child: highlightPills[i]),
                    ],
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildRankedWatchRow(
    AiRecapShareWatchItem item, {
    required int rank,
    required Color color,
    required double fillRatio,
    required _ShareCardPalette palette,
    required bool isStory,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            SizedBox(
              width: 18,
              child: Text(
                '#$rank',
                style: TextStyle(
                  color: rank == 1 ? palette.accent : palette.textMuted,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
            ),
            Expanded(
              child: Text(
                item.label,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: isStory ? 11 : 10.5,
                  fontWeight: FontWeight.w600,
                  height: 1.1,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '${item.wearCount}× · ${item.sharePercent.round()}%',
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 10,
                fontWeight: FontWeight.w600,
                height: 1.1,
              ),
              maxLines: 1,
            ),
          ],
        ),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: Container(
            height: 4,
            width: double.infinity,
            color: palette.chipBackground,
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: fillRatio,
              child: Container(color: color),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildHighlightPills(
    AppLocalizations l10n,
    _ShareCardPalette palette, {
    required int maxPills,
  }) {
    final pills = <Widget>[];

    if (data.topBrand != null && data.topBrand!.isNotEmpty) {
      pills.add(
        _buildHighlightPill(
          label: l10n.aiRecapShareStatTopBrand,
          value: data.topBrand!,
          palette: palette,
        ),
      );
    }
    if (data.topCategory != null && data.topCategory!.isNotEmpty) {
      pills.add(
        _buildHighlightPill(
          label: l10n.aiRecapShareStatTopCategory,
          value: data.topCategory!,
          palette: palette,
        ),
      );
    }
    if (data.boughtCount > 0 || data.soldCount > 0) {
      final parts = <String>[
        if (data.boughtCount > 0) l10n.aiRecapShareStatBought(data.boughtCount),
        if (data.soldCount > 0) l10n.aiRecapShareStatSold(data.soldCount),
      ];
      pills.add(
        _buildHighlightPill(
          label: l10n.collectionMovementTitle,
          value: parts.join(' · '),
          palette: palette,
          highlightAccent: true,
        ),
      );
    }
    if (data.wearsPerDay != null && data.wearsPerDay! > 0) {
      pills.add(
        _buildHighlightPill(
          label: l10n.aiRecapShareStatWearsPerDay,
          value: data.wearsPerDay!.toStringAsFixed(1),
          palette: palette,
        ),
      );
    }

    return pills.take(maxPills).toList();
  }

  Widget _buildHighlightPill({
    required String label,
    required String value,
    required _ShareCardPalette palette,
    bool highlightAccent = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
      decoration: BoxDecoration(
        color: highlightAccent
            ? palette.accent.withValues(alpha: lightTheme ? 0.10 : 0.14)
            : palette.chipBackground,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: palette.textMuted,
              fontSize: 8.5,
              fontWeight: FontWeight.w600,
              height: 1.1,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 1.5),
          Text(
            value,
            style: TextStyle(
              color: highlightAccent ? palette.accent : palette.textPrimary,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              height: 1.15,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildFooter(
    AppLocalizations l10n,
    _ShareCardPalette palette, {
    required bool hasActiveAiInsight,
    required bool hasBackgroundImage,
  }) {
    final footerBadge =
        data.periodType == WristRecapEnums.monthly ||
                data.periodType == WristRecapEnums.annually
            ? data.periodKey
            : '';

    final footerTextColor =
        hasBackgroundImage ? palette.textSecondary : palette.textMuted;

    final Widget footerRow = Row(
      mainAxisSize: hasBackgroundImage ? MainAxisSize.max : MainAxisSize.max,
      children: [
        Icon(
          hasActiveAiInsight ? Icons.auto_awesome : Icons.watch_outlined,
          size: 12,
          color: palette.accent,
        ),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            l10n.aiRecapShareTrackedWith,
            style: TextStyle(
              color: footerTextColor,
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (footerBadge.isNotEmpty)
          Text(
            footerBadge,
            style: TextStyle(
              color: footerTextColor,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
      ],
    );

    if (!hasBackgroundImage) {
      return footerRow;
    }

    return Container(
      key: const Key('share_card_footer_pill'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
      decoration: BoxDecoration(
        color: palette.pillSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.pillBorder),
        boxShadow: palette.panelShadows,
      ),
      child: footerRow,
    );
  }
}

class _ShareCardPalette {
  const _ShareCardPalette({
    required this.bgTop,
    required this.bgBottom,
    required this.outerBorder,
    required this.surface,
    required this.surfaceBorder,
    required this.pillSurface,
    required this.pillBorder,
    required this.placeholderBg,
    required this.chipBackground,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.goldAccent,
    required this.otherBarColor,
    required this.scrimTop,
    required this.scrimBottom,
    required this.panelShadows,
  });

  final Color bgTop;
  final Color bgBottom;
  final Color outerBorder;
  final Color surface;
  final Color surfaceBorder;
  final Color pillSurface;
  final Color pillBorder;
  final Color placeholderBg;
  final Color chipBackground;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color goldAccent;
  final Color otherBarColor;
  final Color scrimTop;
  final Color scrimBottom;
  final List<BoxShadow> panelShadows;

  factory _ShareCardPalette.fromBrightness({
    required bool lightTheme,
    required bool hasBackgroundImage,
  }) {
    final accent = WristCheckConfig.getWCColour();
    if (lightTheme) {
      return _ShareCardPalette(
        bgTop: const Color(0xFFF7FAFC),
        bgBottom: const Color(0xFFE9F2F5),
        outerBorder: hasBackgroundImage
            ? Colors.white.withValues(alpha: 0.45)
            : const Color(0xFFCBDEE5),
        surface: hasBackgroundImage
            ? Colors.white.withValues(alpha: 0.84)
            : Colors.white,
        surfaceBorder: hasBackgroundImage
            ? Colors.white.withValues(alpha: 0.65)
            : const Color(0xFFDCE8ED),
        pillSurface: Colors.white.withValues(alpha: 0.88),
        pillBorder: const Color(0xFF142129).withValues(alpha: 0.14),
        placeholderBg: hasBackgroundImage
            ? const Color(0xFFF0F5F8).withValues(alpha: 0.90)
            : const Color(0xFFF0F5F8),
        chipBackground: hasBackgroundImage
            ? const Color(0xFFE4EEF2).withValues(alpha: 0.88)
            : const Color(0xFFE4EEF2),
        textPrimary: const Color(0xFF142129),
        textSecondary: const Color(0xFF3E525E),
        textMuted: const Color(0xFF5D727F),
        accent: accent,
        goldAccent: const Color(0xFFC2832E),
        otherBarColor: const Color(0xFFCBD5DC),
        scrimTop: Colors.white.withValues(alpha: 0.10),
        scrimBottom: Colors.black.withValues(alpha: 0.14),
        panelShadows: hasBackgroundImage
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.14),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ]
            : const [],
      );
    }
    return _ShareCardPalette(
      bgTop: const Color(0xFF131D24),
      bgBottom: const Color(0xFF0A1015),
      outerBorder: hasBackgroundImage
          ? Colors.white.withValues(alpha: 0.22)
          : const Color(0xFF243844),
      surface: hasBackgroundImage
          ? const Color(0xFF0E171E).withValues(alpha: 0.78)
          : const Color(0xFF192630),
      surfaceBorder: hasBackgroundImage
          ? Colors.white.withValues(alpha: 0.16)
          : const Color(0xFF283C49),
      pillSurface: const Color(0xFF0E171E).withValues(alpha: 0.84),
      pillBorder: Colors.white.withValues(alpha: 0.20),
      placeholderBg: hasBackgroundImage
          ? const Color(0xFF101920).withValues(alpha: 0.85)
          : const Color(0xFF101920),
      chipBackground: hasBackgroundImage
          ? const Color(0xFF1F313D).withValues(alpha: 0.85)
          : const Color(0xFF253744),
      textPrimary: const Color(0xFFF3F8FA),
      textSecondary: const Color(0xFFC8D9E2),
      textMuted: const Color(0xFF93ABB8),
      accent: accent,
      goldAccent: const Color(0xFFE0A458),
      otherBarColor: const Color(0xFF475B67),
      scrimTop: Colors.black.withValues(alpha: 0.16),
      scrimBottom: Colors.black.withValues(alpha: 0.30),
      panelShadows: hasBackgroundImage
          ? [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.24),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ]
          : const [],
    );
  }
}
