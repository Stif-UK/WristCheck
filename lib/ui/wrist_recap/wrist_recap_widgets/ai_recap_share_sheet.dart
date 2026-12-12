import 'dart:io';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:screenshot/screenshot.dart';
import 'package:share_plus/share_plus.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/ai_recap_insight.dart';
import 'package:wristcheck/model/enums/wrist_recap_enums.dart';
import 'package:wristcheck/model/watches.dart';
import 'package:wristcheck/ui/wrist_recap/wrist_recap_widgets/ai_recap_share_card.dart';
import 'package:wristcheck/util/helper_classes.dart';
import 'package:wristcheck/util/images_util.dart';
import 'package:wristcheck/util/recap_insight_payload_builder.dart';

typedef AiRecapImageCaptureCallback = Future<Uint8List?> Function(
  AiRecapShareFormat format,
);

typedef AiRecapImageShareCallback = Future<void> Function({
  required Uint8List bytes,
  required AiRecapShareFormat format,
  required String caption,
  required Rect? sharePositionOrigin,
});

/// Modal bottom sheet that previews [AiRecapShareCard], lets the user customize
/// aspect ratio & optional sections (with or without an AI summary), and exports
/// a high-resolution PNG or plain summary text.
class AiRecapShareSheet extends StatefulWidget {
  const AiRecapShareSheet({
    super.key,
    this.insight,
    this.periodType,
    required this.periodHeaderText,
    required this.watchesWorn,
    this.payload,
    this.month,
    this.year,
    this.startDate,
    this.endDate,
    this.topBrand,
    this.topCategory,
    this.wearsPerDay,
    this.boughtCount = 0,
    this.soldCount = 0,
    this.initialIncludeAiInsights = true,
    this.initialResolvedImages,
    this.onCaptureImage,
    this.onShareImage,
  });

  final AiRecapInsight? insight;
  final WristRecapEnums? periodType;
  final String periodHeaderText;
  final List<WornWatchesClass> watchesWorn;
  final RecapConsolidatedPayload? payload;
  final int? month;
  final int? year;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? topBrand;
  final String? topCategory;
  final double? wearsPerDay;
  final int boughtCount;
  final int soldCount;
  final bool initialIncludeAiInsights;
  final Map<Watches, File?>? initialResolvedImages;
  final AiRecapImageCaptureCallback? onCaptureImage;
  final AiRecapImageShareCallback? onShareImage;

  static Future<void> show(
    BuildContext context, {
    AiRecapInsight? insight,
    WristRecapEnums? periodType,
    required String periodHeaderText,
    required List<WornWatchesClass> watchesWorn,
    RecapConsolidatedPayload? payload,
    int? month,
    int? year,
    DateTime? startDate,
    DateTime? endDate,
    String? topBrand,
    String? topCategory,
    double? wearsPerDay,
    int boughtCount = 0,
    int soldCount = 0,
    bool initialIncludeAiInsights = true,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => AiRecapShareSheet(
        insight: insight,
        periodType: periodType,
        periodHeaderText: periodHeaderText,
        watchesWorn: watchesWorn,
        payload: payload,
        month: month,
        year: year,
        startDate: startDate,
        endDate: endDate,
        topBrand: topBrand,
        topCategory: topCategory,
        wearsPerDay: wearsPerDay,
        boughtCount: boughtCount,
        soldCount: soldCount,
        initialIncludeAiInsights: initialIncludeAiInsights,
      ),
    );
  }

  @override
  State<AiRecapShareSheet> createState() => _AiRecapShareSheetState();
}

class _AiRecapShareSheetState extends State<AiRecapShareSheet> {
  final ScreenshotController _screenshotController = ScreenshotController();
  final GlobalKey _shareButtonKey = GlobalKey();

  AiRecapShareFormat _format = AiRecapShareFormat.portrait4x5;
  late bool _showAiInsights;
  late bool _showUnwornSpotlight;
  late bool _showRotationTip;
  bool _lightTheme = false;
  bool _isSharing = false;

  late Map<Watches, File?> _resolvedImages;
  ScaffoldMessengerState? _scaffoldMessenger;

  bool get _hasInsight => widget.insight != null;

  bool get _isAiActive => _hasInsight && _showAiInsights;

  bool get _hasUnwornSpotlight =>
      widget.insight?.unwornSpotlight != null &&
      widget.insight!.unwornSpotlight!.trim().isNotEmpty;

  bool get _hasRotationTip =>
      widget.insight?.rotationTip != null &&
      widget.insight!.rotationTip!.trim().isNotEmpty;

  WristRecapEnums get _effectivePeriodType =>
      widget.periodType ?? widget.insight?.periodType ?? WristRecapEnums.monthly;

  String get _periodTypeAnalyticsValue => _effectivePeriodType.name;

  @override
  void initState() {
    super.initState();
    _showAiInsights = _hasInsight && widget.initialIncludeAiInsights;
    _showUnwornSpotlight = _hasUnwornSpotlight;
    _showRotationTip = false;
    _resolvedImages = Map<Watches, File?>.from(
      widget.initialResolvedImages ?? const {},
    );

    _resolveSyncImages();
    _resolveAsyncImages();
    _logEvent('ai_recap_share_opened', {
      'period_type': _periodTypeAnalyticsValue,
      'has_ai_insight': _hasInsight ? 'true' : 'false',
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scaffoldMessenger = ScaffoldMessenger.maybeOf(context);
  }

  List<WornWatchesClass> get _topHeroes {
    final sorted = List<WornWatchesClass>.from(widget.watchesWorn)
      ..sort((a, b) => b.count.compareTo(a.count));
    return sorted.take(3).toList();
  }

  int _safePrimaryImageIndex(Watches watch) {
    try {
      return watch.primaryImageIndex ?? 0;
    } catch (_) {
      return 0;
    }
  }

  String _safeNamePath(Watches watch, int index) {
    try {
      return ImagesUtil.getNamePath(watch, index);
    } catch (_) {
      return '';
    }
  }

  void _resolveSyncImages() {
    if (ImagesUtil.appDocsPath == null) return;
    for (final entry in _topHeroes) {
      if (_resolvedImages.containsKey(entry.watch)) continue;
      final primaryIndex = _safePrimaryImageIndex(entry.watch);
      if (_safeNamePath(entry.watch, primaryIndex).isEmpty) continue;
      final file = ImagesUtil.getImageSync(entry.watch, primaryIndex);
      if (file != null) {
        _resolvedImages[entry.watch] = file;
      }
    }
  }

  Future<void> _resolveAsyncImages() async {
    bool changed = false;
    final updated = Map<Watches, File?>.from(_resolvedImages);

    for (final entry in _topHeroes) {
      if (updated.containsKey(entry.watch) && updated[entry.watch] != null) {
        continue;
      }
      final primaryIndex = _safePrimaryImageIndex(entry.watch);
      if (_safeNamePath(entry.watch, primaryIndex).isEmpty) continue;
      try {
        final file = await ImagesUtil.getImage(entry.watch, primaryIndex);
        if (file != null) {
          updated[entry.watch] = file;
          changed = true;
        }
      } catch (_) {}
    }

    if (!mounted) return;
    if (changed) {
      setState(() {
        _resolvedImages = updated;
      });
    }

    // Precache resolved local watch photos so Screenshot capture never renders blank.
    for (final file in _resolvedImages.values) {
      if (file != null && file.existsSync() && mounted) {
        try {
          await precacheImage(FileImage(file), context);
        } catch (_) {}
      }
    }
  }

  AiRecapShareData _buildShareData() {
    return AiRecapShareData.fromRecap(
      insight: widget.insight,
      periodType: _effectivePeriodType,
      periodHeaderText: widget.periodHeaderText,
      watchesWorn: widget.watchesWorn,
      payload: widget.payload,
      resolvedImages: _resolvedImages,
      month: widget.month,
      year: widget.year,
      startDate: widget.startDate,
      endDate: widget.endDate,
      topBrand: widget.topBrand,
      topCategory: widget.topCategory,
      wearsPerDay: widget.wearsPerDay,
      boughtCount: widget.boughtCount,
      soldCount: widget.soldCount,
    );
  }

  Future<void> _logEvent(String name, Map<String, Object> params) async {
    try {
      await FirebaseAnalytics.instance.logEvent(
        name: name,
        parameters: params,
      );
    } catch (_) {}
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    final messenger = _scaffoldMessenger ?? ScaffoldMessenger.maybeOf(context);
    if (messenger == null || !messenger.mounted) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Rect? _computeSharePositionOrigin() {
    final renderBox =
        _shareButtonKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return null;
    final origin = renderBox.localToGlobal(Offset.zero);
    return origin & renderBox.size;
  }

  Future<void> _handleShareImage(AiRecapShareData shareData) async {
    if (_isSharing) return;
    final l10n = AppLocalizations.of(context)!;
    final caption = l10n.aiRecapShareCaption(widget.periodHeaderText);
    final shareOrigin = _computeSharePositionOrigin();

    setState(() {
      _isSharing = true;
    });

    try {
      final Uint8List? bytes = widget.onCaptureImage != null
          ? await widget.onCaptureImage!(_format)
          : await _screenshotController.capture(
              pixelRatio: _format.exportPixelRatio,
              delay: const Duration(milliseconds: 20),
            );

      if (bytes == null || bytes.isEmpty) {
        if (mounted) {
          _showSnackBar(l10n.aiRecapShareErrorMessage);
        }
        return;
      }

      if (widget.onShareImage != null) {
        await widget.onShareImage!(
          bytes: bytes,
          format: _format,
          caption: caption,
          sharePositionOrigin: shareOrigin,
        );
      } else {
        final tempDir = await getTemporaryDirectory();
        final rawKey = shareData.periodKey.isNotEmpty
            ? shareData.periodKey
            : _periodTypeAnalyticsValue;
        final safePeriodKey =
            rawKey.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
        final filePath =
            '${tempDir.path}/wristtrack_recap_${safePeriodKey}_${_format.analyticsName}.png';
        final file = File(filePath);
        await file.writeAsBytes(bytes, flush: true);

        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(file.path)],
            text: caption,
            sharePositionOrigin: shareOrigin,
          ),
        );
      }

      await _logEvent('ai_recap_share_exported', {
        'format': _format.analyticsName,
        'period_type': _periodTypeAnalyticsValue,
        'include_ai_insight': _isAiActive ? 'true' : 'false',
      });
    } catch (e) {
      debugPrint('Error exporting Wrist Recap share card: $e');
      if (mounted) {
        _showSnackBar(l10n.aiRecapShareErrorMessage);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSharing = false;
        });
      }
    }
  }

  Future<void> _handleCopyText(AiRecapShareData shareData) async {
    final l10n = AppLocalizations.of(context)!;
    final plainText = shareData.toPlainText(includeAiInsights: _isAiActive);
    await Clipboard.setData(ClipboardData(text: plainText));
    await _logEvent('ai_recap_copied', {
      'period_type': _periodTypeAnalyticsValue,
      'include_ai_insight': _isAiActive ? 'true' : 'false',
    });
    if (!mounted) return;
    _showSnackBar(
      _isAiActive
          ? l10n.aiRecapCopiedMessage
          : l10n.aiRecapShareCopiedGenericMessage,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final screenHeight = MediaQuery.sizeOf(context).height;
    final double previewMaxHeight = (screenHeight * 0.44).clamp(220.0, 420.0);

    final shareData = _buildShareData();

    return Center(
      heightFactor: 1.0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.aiRecapShareSheetTitle,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: previewMaxHeight),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.22),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: Screenshot(
                        controller: _screenshotController,
                        child: AiRecapShareCard(
                          data: shareData,
                          format: _format,
                          showAiInsights: _isAiActive,
                          showUnwornSpotlight: _showUnwornSpotlight,
                          showRotationTip: _showRotationTip,
                          lightTheme: _lightTheme,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SegmentedButton<AiRecapShareFormat>(
                segments: [
                  ButtonSegment<AiRecapShareFormat>(
                    value: AiRecapShareFormat.portrait4x5,
                    icon: const Icon(Icons.crop_portrait, size: 18),
                    label: Text(l10n.aiRecapShareFormatPortrait),
                  ),
                  ButtonSegment<AiRecapShareFormat>(
                    value: AiRecapShareFormat.story9x16,
                    icon: const Icon(Icons.stay_current_portrait, size: 18),
                    label: Text(l10n.aiRecapShareFormatStory),
                  ),
                ],
                selected: {_format},
                onSelectionChanged: (selection) {
                  if (selection.isEmpty) return;
                  setState(() {
                    _format = selection.first;
                  });
                },
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  if (_hasInsight)
                    FilterChip(
                      label: Text(l10n.aiRecapShareToggleAiInsights),
                      selected: _showAiInsights,
                      onSelected: (selected) {
                        setState(() {
                          _showAiInsights = selected;
                        });
                      },
                    ),
                  if (_isAiActive && _hasUnwornSpotlight)
                    FilterChip(
                      label: Text(l10n.aiRecapShareToggleSpotlight),
                      selected: _showUnwornSpotlight,
                      onSelected: (selected) {
                        setState(() {
                          _showUnwornSpotlight = selected;
                        });
                      },
                    ),
                  if (_isAiActive && _hasRotationTip)
                    FilterChip(
                      label: Text(l10n.aiRecapShareToggleTip),
                      selected: _showRotationTip,
                      onSelected: (selected) {
                        setState(() {
                          _showRotationTip = selected;
                        });
                      },
                    ),
                  FilterChip(
                    label: Text(l10n.aiRecapShareToggleLightTheme),
                    selected: _lightTheme,
                    onSelected: (selected) {
                      setState(() {
                        _lightTheme = selected;
                      });
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: _shareButtonKey,
                onPressed: _isSharing ? null : () => _handleShareImage(shareData),
                icon: _isSharing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.share_outlined),
                label: Text(
                  _isSharing
                      ? l10n.aiRecapShareSharingLabel
                      : l10n.aiRecapShareImageButton,
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _handleCopyText(shareData),
                icon: const Icon(Icons.copy_outlined, size: 18),
                label: Text(l10n.aiRecapShareCopyTextButton),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
