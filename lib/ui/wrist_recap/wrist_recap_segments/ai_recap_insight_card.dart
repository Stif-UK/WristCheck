import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:wristcheck/controllers/ai_credit_controller.dart';
import 'package:wristcheck/controllers/ai_recap_insight_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/ai_recap_insight.dart';
import 'package:wristcheck/model/enums/wrist_recap_enums.dart';
import 'package:wristcheck/services/ai_recap_insight_service.dart';
import 'package:wristcheck/ui/remove_ads.dart';
import 'package:wristcheck/ui/search/ai_watch_search_sheet.dart';
import 'package:wristcheck/ui/widgets/wrist_reason_title.dart';
import 'package:wristcheck/util/wristcheck_formatter.dart';

export 'package:wristcheck/ui/widgets/wrist_reason_title.dart';

typedef AiRecapAnalyticsLogger = Future<void> Function(
  String name,
  Map<String, Object>? parameters,
);

/// Full-width AI WristRecap insight banner displayed in [WristRecapHome] for
/// Monthly and Annual views. Renders teaser, ready-to-generate, loading,
/// cached/generated, and data-changed refresh states reactively.
class AiRecapInsightCard extends StatefulWidget {
  const AiRecapInsightCard({
    super.key,
    required this.periodType,
    required this.month,
    required this.year,
    required this.periodHeaderText,
    this.controller,
    this.creditController,
    this.onUpgradeToPro,
    this.onSharePressed,
    this.onAnalyticsEvent,
    this.watchAdHandler,
    this.skipCreditRefresh = false,
  });

  final WristRecapEnums periodType;
  final int month;
  final int year;
  final String periodHeaderText;
  final AiRecapInsightController? controller;
  final AiCreditController? creditController;
  final VoidCallback? onUpgradeToPro;
  final void Function(AiRecapInsight insight)? onSharePressed;
  final AiRecapAnalyticsLogger? onAnalyticsEvent;
  final Future<bool> Function()? watchAdHandler;
  final bool skipCreditRefresh;

  @override
  State<AiRecapInsightCard> createState() => _AiRecapInsightCardState();
}

class _AiRecapInsightCardState extends State<AiRecapInsightCard> {
  late final AiRecapInsightController _controller;
  late final AiCreditController _creditController;
  ScaffoldMessengerState? _scaffoldMessenger;
  bool _isActive = true;
  String? _lastLoggedTeaserKey;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ??
        (Get.isRegistered<AiRecapInsightController>()
            ? Get.find<AiRecapInsightController>()
            : Get.put(AiRecapInsightController()));
    _creditController = widget.creditController ??
        (Get.isRegistered<AiCreditController>()
            ? Get.find<AiCreditController>()
            : Get.put(AiCreditController()));

    if (!widget.skipCreditRefresh && !_creditController.isPro) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_isActive || _creditController.isPro) return;
        _creditController.refreshBalance(createAnonymousIfMissing: false);
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scaffoldMessenger = ScaffoldMessenger.maybeOf(context);
  }

  @override
  void deactivate() {
    _isActive = false;
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _isActive = true;
  }

  @override
  void dispose() {
    _isActive = false;
    super.dispose();
  }

  String get _periodTypeAnalyticsValue =>
      widget.periodType == WristRecapEnums.annually ? 'annually' : 'monthly';

  Future<void> _logEvent(String name, [Map<String, Object>? params]) async {
    if (widget.onAnalyticsEvent != null) {
      await widget.onAnalyticsEvent!(name, params);
      return;
    }
    try {
      await FirebaseAnalytics.instance.logEvent(
        name: name,
        parameters: params,
      );
    } catch (_) {}
  }

  void _logTeaserShownIfNeeded(String reason) {
    final key =
        '${widget.periodType.name}:${widget.year}-${widget.month}:$reason';
    if (_lastLoggedTeaserKey == key) return;
    _lastLoggedTeaserKey = key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _logEvent('ai_recap_teaser_shown', {
        'period_type': _periodTypeAnalyticsValue,
        'reason': reason,
      });
    });
  }

  void _openUpgradeToPro() {
    if (widget.onUpgradeToPro != null) {
      widget.onUpgradeToPro!();
      return;
    }
    Get.to(() => RemoveAds());
  }

  Future<void> _watchAdForCredits() async {
    final l10n = AppLocalizations.of(context)!;
    final granted = widget.watchAdHandler != null
        ? await widget.watchAdHandler!()
        : await _creditController.showRewardedAdForCredits();

    if (!mounted || !_isActive) return;
    if (granted) {
      _showSnackBar(l10n.aiRecapRewardGrantedMessage);
    } else if (_creditController.lastError.value != null) {
      _showSnackBar(_creditController.lastError.value!);
    } else if (_creditController.isRewardPending.value) {
      _showSnackBar(l10n.aiRewardPendingMessage);
    }
  }

  Future<void> _showCreditsInfoDialog() async {
    await AiWatchSearchSheet.showCreditsInfoDialog(
      context,
      maxBank: _creditController.maxBank,
      onUpgradeToPro: _openUpgradeToPro,
    );
  }

  Future<void> _showInsufficientCreditsDialog({
    required int requiredCredits,
    required int balance,
  }) async {
    await AiWatchSearchSheet.showInsufficientCreditsDialog(
      context,
      requiredCredits: requiredCredits,
      balance: balance,
      maxBank: _creditController.maxBank,
      creditsPerAd: _creditController.creditsPerAd,
      isBankFull: _creditController.isBankFull,
      onUpgradeToPro: _openUpgradeToPro,
      onWatchAd: _watchAdForCredits,
    );
  }

  Future<void> _handleGenerateTap() async {
    final bool isPro = _creditController.isPro;
    final int cost = _creditController.getRecapCost(widget.periodType);

    await _logEvent('ai_recap_generate_tapped', {
      'period_type': _periodTypeAnalyticsValue,
      'is_pro': isPro.toString(),
    });

    if (!mounted) return;
    if (!isPro &&
        !_creditController.isLoadingBalance.value &&
        _creditController.balance.value < cost) {
      await _showInsufficientCreditsDialog(
        requiredCredits: cost,
        balance: _creditController.balance.value,
      );
      return;
    }

    await _runGenerate(forceRefresh: false);
  }

  Future<void> _handleRefreshTap(AiRecapInsight insight) async {
    final l10n = AppLocalizations.of(context)!;
    final bool isPro = _creditController.isPro;
    final int cost = _creditController.getRecapCost(widget.periodType);
    final int maxRegens = _controller.recapConfig.maxRegensPerPeriod;

    await _logEvent('ai_recap_refresh_tapped', {
      'period_type': _periodTypeAnalyticsValue,
      'is_pro': isPro.toString(),
    });

    if (!mounted) return;
    if (insight.regenCount >= maxRegens) {
      _showSnackBar(l10n.aiRecapRegenLimitMessage(maxRegens));
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.aiRecapRefreshDialogTitle),
        content: Text(
          isPro
              ? l10n.aiRecapRefreshDialogBodyPro
              : l10n.aiRecapRefreshDialogBodyCredits(cost),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.aiRecapRefreshConfirmButton),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    if (!isPro &&
        !_creditController.isLoadingBalance.value &&
        _creditController.balance.value < cost) {
      await _showInsufficientCreditsDialog(
        requiredCredits: cost,
        balance: _creditController.balance.value,
      );
      return;
    }

    await _runGenerate(forceRefresh: true);
  }

  Future<void> _runGenerate({required bool forceRefresh}) async {
    final l10n = AppLocalizations.of(context)!;
    final bool isPro = _creditController.isPro;
    try {
      final response = await _controller.generate(forceRefresh: forceRefresh);
      if (response == null) return;
      await _logEvent('ai_recap_generated', {
        'period_type': _periodTypeAnalyticsValue,
        'cache_hit': response.cacheHit.toString(),
        'is_pro': isPro.toString(),
        'is_refresh': forceRefresh.toString(),
      });
    } on AiRecapInsufficientCreditsException catch (e) {
      _creditController.applyServerBalance(e.balance);
      if (!mounted) return;
      await _showInsufficientCreditsDialog(
        requiredCredits: e.requiredCredits,
        balance: e.balance,
      );
    } on AiRecapRegenCooldownException catch (e) {
      if (!mounted) return;
      if (e.retryAfterSeconds >= 3600) {
        final hours = (e.retryAfterSeconds / 3600).ceil();
        _showSnackBar(l10n.aiRecapRegenCooldownMessage(hours));
      } else {
        final minutes = (e.retryAfterSeconds / 60).ceil().clamp(1, 59);
        _showSnackBar(l10n.aiRecapRegenCooldownMinutesMessage(minutes));
      }
    } on AiRecapRegenLimitException catch (e) {
      if (!mounted) return;
      _showSnackBar(l10n.aiRecapRegenLimitMessage(e.maxRegens));
    } on AiRecapRateLimitException {
      if (!mounted) return;
      _showSnackBar(l10n.aiRecapDailyLimitMessage);
    } on AiRecapOfflineException {
      if (!mounted) return;
      _showSnackBar(l10n.aiRecapOfflineHint);
    } on AiRecapException {
      if (!mounted) return;
      _showSnackBar(l10n.aiRecapGenericErrorMessage);
    } catch (_) {
      if (!mounted) return;
      _showSnackBar(l10n.aiRecapGenericErrorMessage);
    }
  }

  Future<void> _copyInsight(AiRecapInsight insight) async {
    final l10n = AppLocalizations.of(context)!;
    final plainText = insight.toPlainText(widget.periodHeaderText);
    await Clipboard.setData(ClipboardData(text: plainText));
    await _logEvent('ai_recap_copied', {
      'period_type': _periodTypeAnalyticsValue,
    });
    if (!mounted) return;
    _showSnackBar(l10n.aiRecapCopiedMessage);
  }

  void _showSnackBar(String message) {
    if (!mounted || !_isActive) return;
    final messenger = _scaffoldMessenger ?? ScaffoldMessenger.maybeOf(context);
    if (messenger == null || !messenger.mounted) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = _controller.bannerState.value;
      switch (state) {
        case AiRecapBannerState.hidden:
          return const SizedBox.shrink();
        case AiRecapBannerState.teaserNotComplete:
          _logTeaserShownIfNeeded('not_complete');
          return _buildTeaserNotComplete(context);
        case AiRecapBannerState.teaserInsufficientWears:
          _logTeaserShownIfNeeded('min_wears');
          return _buildTeaserInsufficientWears(context);
        case AiRecapBannerState.readyToGenerate:
          return _buildReadyToGenerate(context);
        case AiRecapBannerState.loading:
          return _buildLoading(context);
        case AiRecapBannerState.ready:
        case AiRecapBannerState.readyDataChanged:
          final insight = _controller.currentInsight.value;
          if (insight == null) {
            return _buildReadyToGenerate(context);
          }
          return _buildInsightReady(
            context,
            insight: insight,
            showDataChangedStrip: state == AiRecapBannerState.readyDataChanged,
          );
      }
    });
  }

  Widget _buildCardShell(
    BuildContext context, {
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(14),
  }) {
    final theme = Theme.of(context);
    final accentBorder = theme.colorScheme.primary.withValues(alpha: 0.25);
    return Card(
      elevation: 4,
      margin: const EdgeInsets.all(8.0),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(color: accentBorder, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: padding,
        child: child,
      ),
    );
  }

  Widget _buildIconBadge(BuildContext context, IconData icon) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: colorScheme.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        icon,
        size: 20,
        color: colorScheme.primary,
      ),
    );
  }

  Widget _buildTeaserNotComplete(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final eval = _controller.eligibility.value;
    final unlockDate = eval?.unlockDate ??
        (widget.periodType == WristRecapEnums.annually
            ? DateTime(widget.year, 12, 31)
            : DateTime(widget.year, widget.month + 1, 0));

    final periodLabel = widget.periodType == WristRecapEnums.annually
        ? widget.year.toString()
        : WristCheckFormatter.getMonthFullName(widget.month);
    final formattedDate =
        WristCheckFormatter.getFormattedShortMonthDay(unlockDate);

    return _buildCardShell(
      context,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          _buildIconBadge(context, Icons.auto_awesome),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WristReasonTitle(
                  brandTitle: l10n.aiRecapBannerTitle,
                  suffix: l10n.aiRecapBannerTitleSuffix,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.primary,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.aiRecapTeaserUnlocksOn(periodLabel, formattedDate),
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTeaserInsufficientWears(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final eval = _controller.eligibility.value;
    final currentWears = eval?.totalWears ?? 0;
    final minWears = eval?.minWearsRequired ??
        _controller.recapConfig.minWearsForPeriod(widget.periodType);
    final double progress =
        minWears > 0 ? (currentWears / minWears).clamp(0.0, 1.0) : 0.0;

    return _buildCardShell(
      context,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildIconBadge(context, Icons.auto_awesome),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WristReasonTitle(
                  brandTitle: l10n.aiRecapBannerTitle,
                  suffix: l10n.aiRecapBannerTitleSuffix,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.primary,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.aiRecapTeaserMinWears(minWears, currentWears),
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReadyToGenerate(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bool isPro = _creditController.isPro;
    final int cost = _creditController.getRecapCost(widget.periodType);
    final int balance = _creditController.balance.value;
    final int maxBank = _creditController.maxBank;
    final bool isOffline = _controller.isOffline.value;

    final String headline = widget.periodType == WristRecapEnums.annually
        ? l10n.aiRecapReadyHeadlineAnnual
        : l10n.aiRecapReadyHeadlineMonthly;

    return _buildCardShell(
      context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildIconBadge(context, Icons.auto_awesome),
                  const SizedBox(width: 10),
                  WristReasonTitle(
                    brandTitle: l10n.aiRecapBannerTitle,
                    suffix: l10n.aiRecapBannerTitleSuffix,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontSize: 17,
                    ),
                  ),
                ],
              ),
              if (isPro)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star, size: 14, color: Colors.amber),
                      const SizedBox(width: 4),
                      Text(
                        l10n.aiRecapProBadge,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Wrap(
                  spacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.primary.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.toll,
                            size: 14,
                            color: colorScheme.primary,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            l10n.aiRecapCreditBalanceChip(balance, maxBank),
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _showCreditsInfoDialog,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        visualDensity: VisualDensity.compact,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.help_outline, size: 15),
                      label: Text(l10n.aiCreditsInfoButtonLabel),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            headline,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.aiRecapReadySubtitle,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.textTheme.bodySmall?.color,
            ),
          ),
          const SizedBox(height: 12),
          if (isOffline)
            Row(
              children: [
                Icon(
                  Icons.wifi_off,
                  size: 16,
                  color: theme.textTheme.bodySmall?.color,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.aiRecapOfflineHint,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            )
          else
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _handleGenerateTap,
                icon: const Icon(Icons.auto_awesome, size: 18),
                label: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    isPro
                        ? l10n.aiRecapGenerateButton
                        : l10n.aiRecapGenerateCostButton(cost),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLoading(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final barColor = theme.colorScheme.onSurface.withValues(alpha: 0.08);

    return _buildCardShell(
      context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.aiRecapLoadingTitle,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.aiRecapLoadingSubtitle,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            height: 12,
            width: double.infinity,
            decoration: BoxDecoration(
              color: barColor,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          const SizedBox(height: 8),
          FractionallySizedBox(
            widthFactor: 0.82,
            child: Container(
              height: 12,
              decoration: BoxDecoration(
                color: barColor,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ),
          const SizedBox(height: 8),
          FractionallySizedBox(
            widthFactor: 0.60,
            child: Container(
              height: 12,
              decoration: BoxDecoration(
                color: barColor,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInsightReady(
    BuildContext context, {
    required AiRecapInsight insight,
    required bool showDataChangedStrip,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bool isRefreshing = _controller.isRefreshing.value;
    final bool hasUnwornSpotlight = insight.unwornSpotlight != null &&
        insight.unwornSpotlight!.trim().isNotEmpty;
    final bool hasRotationTip =
        insight.rotationTip != null && insight.rotationTip!.trim().isNotEmpty;
    final generatedDateText =
        WristCheckFormatter.getFormattedDate(insight.generatedAt.toLocal());

    return _buildCardShell(
      context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _buildIconBadge(context, Icons.auto_awesome),
              const SizedBox(width: 10),
              Expanded(
                child: WristReasonTitle(
                  brandTitle: l10n.aiRecapBannerTitle,
                  suffix: l10n.aiRecapBannerTitleSuffix,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colorScheme.primary,
                    fontSize: 16,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.copy_outlined, size: 20),
                tooltip: l10n.aiRecapCopyTooltip,
                visualDensity: VisualDensity.compact,
                onPressed: () => _copyInsight(insight),
              ),
              if (widget.onSharePressed != null)
                IconButton(
                  icon: const Icon(Icons.share_outlined, size: 20),
                  tooltip: l10n.aiRecapShareTooltip,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => widget.onSharePressed!(insight),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            insight.headline,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            insight.summary,
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
          ),
          if (insight.highlights.isNotEmpty) ...[
            const SizedBox(height: 12),
            ...insight.highlights.map(
              (highlight) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: colorScheme.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        highlight,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (hasUnwornSpotlight) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colorScheme.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.watch_later_outlined,
                    size: 18,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.aiRecapUnwornSpotlightTitle,
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          insight.unwornSpotlight!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (hasRotationTip) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.tips_and_updates_outlined,
                  size: 18,
                  color: colorScheme.secondary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      style: theme.textTheme.bodySmall?.copyWith(height: 1.35),
                      children: [
                        TextSpan(
                          text: '${l10n.aiRecapRotationTipTitle}: ',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(text: insight.rotationTip!),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Text(
            l10n.aiRecapMetadataGenerated(generatedDateText),
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.textTheme.bodySmall?.color,
            ),
          ),
          if (showDataChangedStrip) ...[
            const SizedBox(height: 10),
            const Divider(height: 1),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.info_outline,
                  size: 16,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.aiRecapDataChangedNotice,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed:
                      isRefreshing ? null : () => _handleRefreshTap(insight),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  icon: isRefreshing
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh, size: 16),
                  label: Text(
                    isRefreshing
                        ? l10n.aiRecapRefreshingLabel
                        : l10n.aiRecapRefreshButton,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

