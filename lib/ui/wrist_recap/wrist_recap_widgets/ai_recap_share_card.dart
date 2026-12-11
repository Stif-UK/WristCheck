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

/// Immutable presentation data required to render [AiRecapShareCard].
@immutable
class AiRecapShareData {
  const AiRecapShareData({
    required this.insight,
    required this.periodHeaderText,
    required this.totalWears,
    required this.uniqueWatchesWorn,
    required this.topWatchSharePercent,
    required this.longestStreakDays,
    required this.topWatches,
  });

  final AiRecapInsight insight;
  final String periodHeaderText;
  final int totalWears;
  final int uniqueWatchesWorn;
  final double topWatchSharePercent;
  final int longestStreakDays;
  final List<AiRecapShareWatchItem> topWatches;

  /// Builds [AiRecapShareData] from live WristRecap data and optional
  /// [RecapConsolidatedPayload] (used for accurate streak & summary numbers).
  factory AiRecapShareData.fromRecap({
    required AiRecapInsight insight,
    required String periodHeaderText,
    required List<WornWatchesClass> watchesWorn,
    RecapConsolidatedPayload? payload,
    Map<Watches, File?> resolvedImages = const {},
    int? month,
    int? year,
  }) {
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
    for (final entry in sorted.take(5)) {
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
        for (final item in rawWorn.take(5)) {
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
        periodType: insight.periodType,
        month: month,
        year: year,
      );
    }

    return AiRecapShareData(
      insight: insight,
      periodHeaderText: periodHeaderText,
      totalWears: totalWears,
      uniqueWatchesWorn: uniqueWatches,
      topWatchSharePercent: topShare,
      longestStreakDays: longestStreak,
      topWatches: topItems,
    );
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
  }) {
    int maxStreak = 0;
    for (final entry in worn) {
      final wears = entry.watch.wearList.where((d) {
        if (year != null && d.year != year) return false;
        if (periodType == WristRecapEnums.monthly &&
            month != null &&
            d.month != month) {
          return false;
        }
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
/// worn watches, mini stats, wear-share bar, and AI Recap insight.
///
/// Designed for crisp PNG capture at [AiRecapShareFormat.logicalSize] with
/// strict overflow protection across both Portrait (4:5) and Story (9:16).
class AiRecapShareCard extends StatelessWidget {
  const AiRecapShareCard({
    super.key,
    required this.data,
    this.format = AiRecapShareFormat.portrait4x5,
    this.showUnwornSpotlight = true,
    this.showRotationTip = false,
    this.lightTheme = false,
  });

  final AiRecapShareData data;
  final AiRecapShareFormat format;
  final bool showUnwornSpotlight;
  final bool showRotationTip;
  final bool lightTheme;

  static const List<Color> _segmentPalette = [
    Color(0xFF39A5C0), // WristTrack teal
    Color(0xFFE0A458), // Warm horology gold
    Color(0xFF6C8EAD), // Steel slate blue
    Color(0xFFD97757), // Copper terracotta
    Color(0xFF5FA896), // Sage patina
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final size = format.logicalSize;
    final bool isStory = format == AiRecapShareFormat.story9x16;
    final palette = _ShareCardPalette.fromBrightness(lightTheme: lightTheme);
    final insight = data.insight;

    final bool displaySpotlight = showUnwornSpotlight &&
        insight.unwornSpotlight != null &&
        insight.unwornSpotlight!.trim().isNotEmpty;
    final bool displayTip = showRotationTip &&
        insight.rotationTip != null &&
        insight.rotationTip!.trim().isNotEmpty;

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
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isStory ? 18 : 18,
              vertical: isStory ? 18 : 16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(l10n, palette),
                SizedBox(height: isStory ? 14 : 10),
                if (data.topWatches.isNotEmpty) ...[
                  _buildHeroWatches(palette, isStory: isStory),
                  SizedBox(height: isStory ? 14 : 10),
                ],
                _buildStatsAndBar(l10n, palette, isStory: isStory),
                SizedBox(height: isStory ? 14 : 10),
                Expanded(
                  child: _buildInsightBlock(
                    l10n,
                    palette,
                    isStory: isStory,
                    displaySpotlight: displaySpotlight,
                    displayTip: displayTip,
                  ),
                ),
                SizedBox(height: isStory ? 10 : 8),
                _buildFooter(l10n, palette),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(AppLocalizations l10n, _ShareCardPalette palette) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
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
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: palette.surfaceBorder),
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
    required bool isStory,
    required bool displaySpotlight,
    required bool displayTip,
  }) {
    final insight = data.insight;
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

  Widget _buildFooter(AppLocalizations l10n, _ShareCardPalette palette) {
    return Row(
      children: [
        Icon(Icons.auto_awesome, size: 12, color: palette.accent),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            l10n.aiRecapShareTrackedWith,
            style: TextStyle(
              color: palette.textMuted,
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Text(
          data.insight.periodKey,
          style: TextStyle(
            color: palette.textMuted,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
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
    required this.placeholderBg,
    required this.chipBackground,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.goldAccent,
    required this.otherBarColor,
  });

  final Color bgTop;
  final Color bgBottom;
  final Color outerBorder;
  final Color surface;
  final Color surfaceBorder;
  final Color placeholderBg;
  final Color chipBackground;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color goldAccent;
  final Color otherBarColor;

  factory _ShareCardPalette.fromBrightness({required bool lightTheme}) {
    final accent = WristCheckConfig.getWCColour();
    if (lightTheme) {
      return _ShareCardPalette(
        bgTop: const Color(0xFFF7FAFC),
        bgBottom: const Color(0xFFE9F2F5),
        outerBorder: const Color(0xFFCBDEE5),
        surface: Colors.white,
        surfaceBorder: const Color(0xFFDCE8ED),
        placeholderBg: const Color(0xFFF0F5F8),
        chipBackground: const Color(0xFFE4EEF2),
        textPrimary: const Color(0xFF142129),
        textSecondary: const Color(0xFF3E525E),
        textMuted: const Color(0xFF6B7F8C),
        accent: accent,
        goldAccent: const Color(0xFFC2832E),
        otherBarColor: const Color(0xFFCBD5DC),
      );
    }
    return _ShareCardPalette(
      bgTop: const Color(0xFF131D24),
      bgBottom: const Color(0xFF0A1015),
      outerBorder: const Color(0xFF243844),
      surface: const Color(0xFF192630),
      surfaceBorder: const Color(0xFF283C49),
      placeholderBg: const Color(0xFF101920),
      chipBackground: const Color(0xFF253744),
      textPrimary: const Color(0xFFF3F8FA),
      textSecondary: const Color(0xFFC2D3DC),
      textMuted: const Color(0xFF839BA8),
      accent: accent,
      goldAccent: const Color(0xFFE0A458),
      otherBarColor: const Color(0xFF475B67),
    );
  }
}
