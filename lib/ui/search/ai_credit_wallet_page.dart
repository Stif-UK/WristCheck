import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:wristcheck/controllers/ai_credit_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/services/ai_watch_lookup_service.dart';
import 'package:wristcheck/ui/remove_ads.dart';
import 'package:wristcheck/ui/search/ai_watch_search_sheet.dart';
import 'package:wristcheck/ui/user/auth_gate.dart';

class AiCreditWalletPage extends StatefulWidget {
  const AiCreditWalletPage({
    super.key,
    this.skipBackendInit = false,
    this.isSignedInOverride,
    this.onUpgradeToPro,
    this.onOpenSignIn,
    this.onWatchAd,
  });

  final bool skipBackendInit;
  final bool? isSignedInOverride;
  final VoidCallback? onUpgradeToPro;
  final Future<void> Function()? onOpenSignIn;
  final Future<bool> Function()? onWatchAd;

  @override
  State<AiCreditWalletPage> createState() => _AiCreditWalletPageState();
}

class _AiCreditWalletPageState extends State<AiCreditWalletPage> {
  late final AiCreditController _creditController;

  bool get _isSignedIn =>
      widget.isSignedInOverride ?? AiWatchLookupService.isSignedInAccount;

  @override
  void initState() {
    super.initState();
    _creditController = Get.isRegistered<AiCreditController>()
        ? Get.find<AiCreditController>()
        : Get.put(AiCreditController());

    if (!widget.skipBackendInit) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _creditController.initializeForSearch();
      });
    }

    _logEvent('ai_credit_wallet_opened');
  }

  Future<void> _logEvent(String name, [Map<String, Object>? params]) async {
    try {
      await FirebaseAnalytics.instance.logEvent(
        name: name,
        parameters: params,
      );
    } catch (_) {}
  }

  Future<void> _refreshBalance() async {
    if (widget.skipBackendInit) return;
    await _creditController.refreshBalance(createAnonymousIfMissing: true);
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _watchAdForCredits() async {
    final l10n = AppLocalizations.of(context)!;
    final granted = widget.onWatchAd != null
        ? await widget.onWatchAd!()
        : await _creditController.showRewardedAdForCredits();
    await _logEvent('ai_wallet_ad_watched', {
      'reward_granted': granted.toString(),
    });
    if (!mounted) return;

    if (granted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.aiRewardGrantedMessage)),
      );
    } else if (_creditController.lastError.value != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_creditController.lastError.value!)),
      );
    } else if (_creditController.isRewardPending.value) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.aiRewardPendingMessage)),
      );
    }
  }

  void _openUpgradeToPro() {
    if (widget.onUpgradeToPro != null) {
      widget.onUpgradeToPro!();
      return;
    }
    Get.to(() => RemoveAds());
  }

  Future<void> _openSignIn() async {
    if (widget.onOpenSignIn != null) {
      await widget.onOpenSignIn!();
      return;
    }
    await Get.to(() => const AuthGate());
    if (!mounted) return;
    await _refreshBalance();
  }

  Future<void> _showCreditsInfoDialog() async {
    await AiWatchSearchSheet.showCreditsInfoDialog(
      context,
      maxBank: _creditController.maxBank,
      onUpgradeToPro: _openUpgradeToPro,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.aiCreditWalletTitle),
        actions: [
          Obx(() {
            if (_creditController.isPro) {
              return const SizedBox.shrink();
            }
            final isBusy = _creditController.isLoadingBalance.value ||
                _creditController.isVerifyingReward.value;
            return IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: l10n.aiCreditWalletRefreshTooltip,
              onPressed: isBusy ? null : _refreshBalance,
            );
          }),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshBalance,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
          child: Center(
            widthFactor: 1.0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildWalletBalanceCard(context),
                  const SizedBox(height: 12),
                  _buildWalletDetailsCard(context),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWalletBalanceCard(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Obx(() {
      if (_creditController.isPro) {
        return Card(
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          child: ListTile(
            leading: const Icon(Icons.star, color: Colors.amber),
            title: Text(
              l10n.aiProUnlimitedLabel,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            subtitle: Text(l10n.aiSearchCostFreePro),
          ),
        );
      }

      final balance = _creditController.balance.value;
      final maxBank = _creditController.maxBank;
      final isBankFull = _creditController.isBankFull;
      final isVerifying = _creditController.isVerifyingReward.value;
      final isLoadingBalance = _creditController.isLoadingBalance.value;
      final isLoadingAd = _creditController.isLoadingAd.value;
      final isAdReady = _creditController.isAdReady.value;
      final progress =
          maxBank > 0 ? (balance / maxBank).clamp(0.0, 1.0) : 0.0;

      return Card(
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const FaIcon(
                    FontAwesomeIcons.coins,
                    size: 26,
                    color: Colors.amber,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.aiCreditBalanceLabel(balance, maxBank),
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        if (isVerifying)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              l10n.aiVerifyingRewardLabel,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        const SizedBox(height: 2),
                        TextButton.icon(
                          onPressed: _showCreditsInfoDialog,
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            alignment: Alignment.centerLeft,
                          ),
                          icon: const Icon(Icons.help_outline, size: 16),
                          label: Text(l10n.aiCreditsInfoButtonLabel),
                        ),
                      ],
                    ),
                  ),
                  if (isLoadingBalance || isVerifying)
                    const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else if (isBankFull)
                    Chip(label: Text(l10n.aiBankFullLabel)),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 8,
                ),
              ),
              const SizedBox(height: 14),
              if (isBankFull)
                Text(
                  l10n.aiCreditWalletBankFullNotice(maxBank),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).hintColor,
                      ),
                )
              else
                ElevatedButton.icon(
                  onPressed: (isLoadingBalance ||
                          isVerifying ||
                          (isLoadingAd && !isAdReady))
                      ? null
                      : _watchAdForCredits,
                  icon: const Icon(Icons.play_circle_outline),
                  label: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      isLoadingAd && !isAdReady
                          ? l10n.aiLoadingAdLabel
                          : l10n.aiWatchAdButton(_creditController.creditsPerAd),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.aiOrUpgradeToProText,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).hintColor,
                          ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    onPressed: _openUpgradeToPro,
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    icon: const Icon(Icons.star, size: 16, color: Colors.amber),
                    label: Text(l10n.aiUpgradeToProButton),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildWalletDetailsCard(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final bool isSignedIn = _isSignedIn;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Obx(
            () => ListTile(
              leading: const Icon(Icons.play_circle_outline),
              title: Text(l10n.aiCreditWalletEarnAnytimeTitle),
              subtitle: Text(
                l10n.aiCreditWalletEarnAnytimeBody(_creditController.maxBank),
              ),
            ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: Icon(
              isSignedIn ? Icons.cloud_done_outlined : Icons.devices_outlined,
            ),
            title: Text(l10n.aiCreditWalletSyncTitle),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isSignedIn
                      ? l10n.aiCreditWalletSyncSignedInBody
                      : l10n.aiCreditWalletSyncGuestBody,
                ),
                if (!isSignedIn) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _openSignIn,
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(Icons.login, size: 16),
                    label: Text(l10n.aiCreditWalletSignInButton),
                  ),
                ],
              ],
            ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.auto_awesome),
            title: Text(l10n.aiCreditWalletFeaturesTitle),
            subtitle: Text(l10n.aiCreditWalletFeaturesBody),
          ),
        ],
      ),
    );
  }
}
