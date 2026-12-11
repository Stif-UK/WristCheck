import 'dart:io';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:wristcheck/controllers/ai_credit_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/ai_watch_candidate.dart';
import 'package:wristcheck/services/ai_watch_lookup_service.dart';
import 'package:wristcheck/ui/remove_ads.dart';
import 'package:wristcheck/ui/search/ai_watch_results_sheet.dart';
import 'package:wristcheck/ui/watch/watchview.dart';
import 'package:wristcheck/ui/widgets/responsive_two_column_grid.dart';
import 'package:wristcheck/ui/widgets/watch_formfield.dart';
import 'package:wristcheck/ui/widgets/wrist_reason_title.dart';
import 'package:wristcheck/util/images_util.dart';

typedef AiWatchLookupHandler = Future<AiWatchLookupResponse> Function({
  String? make,
  String? model,
  String? referenceNumber,
  String? extraDetails,
  File? imageFile,
});

typedef AiPickImageHandler = Future<File?> Function(BuildContext context);

class AiWatchSearchSheet extends StatefulWidget {
  const AiWatchSearchSheet({
    super.key,
    this.initialImage,
    this.initialEntry = 'sheet',
    this.focusMakeField = false,
    this.skipBackendInit = false,
    this.lookupHandler,
    this.pickImageHandler,
    this.onCandidateSelected,
    this.onEnterManually,
    this.onUpgradeToPro,
  });

  final File? initialImage;
  final String initialEntry;
  final bool focusMakeField;
  final bool skipBackendInit;
  final AiWatchLookupHandler? lookupHandler;
  final AiPickImageHandler? pickImageHandler;
  final void Function(AiWatchCandidate candidate, File? frontImage)?
      onCandidateSelected;
  final VoidCallback? onEnterManually;
  final VoidCallback? onUpgradeToPro;

  static Future<void> showCreditsInfoDialog(
    BuildContext context, {
    required int maxBank,
    required VoidCallback onUpgradeToPro,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    try {
      await FirebaseAnalytics.instance.logEvent(name: 'ai_credits_info_opened');
    } catch (_) {}
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        titlePadding: const EdgeInsets.fromLTRB(24, 16, 12, 8),
        title: Row(
          children: [
            Expanded(
              child: Text(l10n.aiCreditsInfoTitle),
            ),
            IconButton(
              icon: const Icon(Icons.close),
              tooltip: l10n.cancel,
              visualDensity: VisualDensity.compact,
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Text(
            l10n.aiCreditsInfoBody(maxBank),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.aiCreditsInfoGotItButton),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              onUpgradeToPro();
            },
            icon: const Icon(Icons.star, color: Colors.amber),
            label: Text(l10n.aiUpgradeToProButton),
          ),
        ],
      ),
    );
  }

  /// Shared Insufficient Credits dialog used across AI Watch Search and AI WristRecap.
  /// Pass [onEnterManually] only when invoking from Watch Search; omit it for Recap.
  static Future<void> showInsufficientCreditsDialog(
    BuildContext context, {
    required int requiredCredits,
    required int balance,
    required int maxBank,
    required int creditsPerAd,
    required bool isBankFull,
    required VoidCallback onUpgradeToPro,
    required Future<void> Function() onWatchAd,
    VoidCallback? onEnterManually,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        titlePadding: const EdgeInsets.fromLTRB(24, 16, 12, 8),
        title: Row(
          children: [
            Expanded(
              child: Text(l10n.aiInsufficientCreditsTitle),
            ),
            IconButton(
              icon: const Icon(Icons.close),
              tooltip: l10n.cancel,
              visualDensity: VisualDensity.compact,
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.aiInsufficientCreditsBody(requiredCredits, balance)),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  showCreditsInfoDialog(
                    context,
                    maxBank: maxBank,
                    onUpgradeToPro: onUpgradeToPro,
                  );
                },
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.help_outline, size: 16),
                label: Text(l10n.aiCreditsInfoButtonLabel),
              ),
            ),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        actions: [
          SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (onEnterManually != null) ...[
                  TextButton(
                    onPressed: () {
                      Navigator.of(dialogContext).pop();
                      onEnterManually();
                    },
                    child: Text(l10n.addWatchManuallyTitle),
                  ),
                  const SizedBox(height: 6),
                ],
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                    onUpgradeToPro();
                  },
                  icon: const Icon(Icons.star, color: Colors.amber),
                  label: Text(l10n.aiUpgradeToProButton),
                ),
                if (!isBankFull) ...[
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: () async {
                      Navigator.of(dialogContext).pop();
                      await onWatchAd();
                    },
                    icon: const Icon(Icons.play_circle_outline),
                    label: Text(l10n.aiWatchAdButton(creditsPerAd)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  State<AiWatchSearchSheet> createState() => _AiWatchSearchSheetState();
}

class _AiWatchSearchSheetState extends State<AiWatchSearchSheet> {
  late final AiCreditController _creditController;
  final _makeController = TextEditingController();
  final _modelController = TextEditingController();
  final _refController = TextEditingController();
  final _extraController = TextEditingController();
  final _makeFocusNode = FocusNode();

  File? _attachedImage;
  bool _isSearching = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _attachedImage = widget.initialImage;
    _creditController = Get.isRegistered<AiCreditController>()
        ? Get.find<AiCreditController>()
        : Get.put(AiCreditController());

    _refController.addListener(_onInputChanged);
    _makeController.addListener(_onInputChanged);
    _modelController.addListener(_onInputChanged);

    if (!widget.skipBackendInit) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _creditController.initializeForSearch();
      });
    }

    if (widget.focusMakeField) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _makeFocusNode.requestFocus();
        }
      });
    }

    _logEvent('ai_search_opened', {'entry': widget.initialEntry});
  }

  void _onInputChanged() {
    if (!mounted) return;
    setState(() {
      if (_errorMessage != null) {
        _errorMessage = null;
      }
    });
  }

  @override
  void dispose() {
    _refController.removeListener(_onInputChanged);
    _makeController.removeListener(_onInputChanged);
    _modelController.removeListener(_onInputChanged);
    _makeController.dispose();
    _modelController.dispose();
    _refController.dispose();
    _extraController.dispose();
    _makeFocusNode.dispose();
    super.dispose();
  }

  Future<void> _logEvent(String name, [Map<String, Object>? params]) async {
    try {
      await FirebaseAnalytics.instance.logEvent(
        name: name,
        parameters: params,
      );
    } catch (_) {}
  }

  Future<void> _pickPhoto() async {
    File? picked;
    if (widget.pickImageHandler != null) {
      picked = await widget.pickImageHandler!(context);
    } else {
      final source = await ImagesUtil.imageSourcePopUp(context);
      if (source == null) return;
      picked = await ImagesUtil.pickImage(source: source);
    }
    if (picked != null && mounted) {
      setState(() {
        _attachedImage = picked;
        _errorMessage = null;
      });
    }
  }

  Future<void> _watchAdForCredits() async {
    final l10n = AppLocalizations.of(context)!;
    final granted = await _creditController.showRewardedAdForCredits();
    await _logEvent('ai_search_ad_watched', {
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

  void _openManualEntry() {
    Navigator.of(context).pop();
    if (widget.onEnterManually != null) {
      widget.onEnterManually!();
      return;
    }
    Get.to(() => WatchView());
  }

  Future<void> _submitSearch() async {
    final l10n = AppLocalizations.of(context)!;
    final cleanMake = _makeController.text.trim();
    final cleanModel = _modelController.text.trim();
    final cleanRef = _refController.text.trim();
    final cleanExtra = _extraController.text.trim();

    final bool hasImage = _attachedImage != null;
    final bool hasMakeModel = cleanMake.isNotEmpty && cleanModel.isNotEmpty;

    if (!hasImage && !hasMakeModel) {
      setState(() {
        _errorMessage = l10n.aiNeedPhotoOrMakeModelError;
      });
      return;
    }

    final cost = _creditController.getSearchCost(
      hasImage: hasImage,
      hasReferenceNumber: cleanRef.isNotEmpty,
    );

    if (!_creditController.isPro &&
        !_creditController.isLoadingBalance.value &&
        _creditController.balance.value < cost) {
      await _showInsufficientCreditsDialog(
        requiredCredits: cost,
        balance: _creditController.balance.value,
      );
      return;
    }

    setState(() {
      _isSearching = true;
      _errorMessage = null;
    });

    try {
      await _logEvent('ai_search_submitted', {
        'has_image': hasImage.toString(),
        'has_make_model': hasMakeModel.toString(),
        'has_ref': cleanRef.isNotEmpty.toString(),
        'is_pro': _creditController.isPro.toString(),
      });

      final lookup = widget.lookupHandler ?? AiWatchLookupService.lookupWatch;
      final response = await lookup(
        make: cleanMake.isEmpty ? null : cleanMake,
        model: cleanModel.isEmpty ? null : cleanModel,
        referenceNumber: cleanRef.isEmpty ? null : cleanRef,
        extraDetails: cleanExtra.isEmpty ? null : cleanExtra,
        imageFile: _attachedImage,
      );

      _creditController.applyServerBalance(response.remainingCredits);

      if (!mounted) return;
      setState(() {
        _isSearching = false;
      });

      final selection = await showModalBottomSheet<AiWatchResultSelection>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => AiWatchResultsSheet(
          candidates: response.candidates,
          attachedPhoto: _attachedImage,
        ),
      );

      if (!mounted || selection == null) return;

      if (selection.enterManually) {
        _openManualEntry();
        return;
      }

      final chosen = selection.candidate;
      if (chosen != null) {
        await _logEvent('ai_search_candidate_selected', {
          'confidence': chosen.confidence.name,
          'index': selection.candidateIndex,
        });
        if (!mounted) return;
        final frontPhoto = selection.useAttachedPhoto ? _attachedImage : null;
        Navigator.of(context).pop();
        if (widget.onCandidateSelected != null) {
          widget.onCandidateSelected!(chosen, frontPhoto);
        } else {
          Get.to(
            () => WatchView(
              prefillCandidate: chosen,
              prefillFrontImage: frontPhoto,
            ),
          );
        }
      }
    } on AiInsufficientCreditsException catch (e) {
      _creditController.applyServerBalance(e.balance);
      if (!mounted) return;
      setState(() {
        _isSearching = false;
      });
      await _showInsufficientCreditsDialog(
        requiredCredits: e.requiredCredits,
        balance: e.balance,
      );
    } on AiNoMatchException {
      if (!mounted) return;
      setState(() {
        _isSearching = false;
      });
      await _showNoMatchDialog();
    } on AiRateLimitException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _errorMessage = e.message;
      });
    } on AiLookupException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _errorMessage = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _errorMessage = e.toString();
      });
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
      onEnterManually: _openManualEntry,
    );
  }

  Future<void> _showNoMatchDialog() async {
    final l10n = AppLocalizations.of(context)!;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.aiNoMatchTitle),
        content: Text(l10n.aiNoMatchBody),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _openManualEntry();
            },
            child: Text(l10n.addWatchManuallyTitle),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.aiSearchAgainButton),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.92;

    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(15),
        topRight: Radius.circular(15),
      ),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: Padding(
            padding: EdgeInsets.only(bottom: bottomInset),
            child: Center(
              widthFactor: 1.0,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                      child: Row(
                        children: [
                          const Icon(Icons.auto_awesome),
                          const SizedBox(width: 10),
                          Expanded(
                            child: WristReasonTitle(
                              brandTitle: l10n.aiWatchSearchTitle,
                              suffix: l10n.aiWatchSearchTitleSuffix,
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: _isSearching
                                ? null
                                : () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                    ),
                    const Divider(thickness: 2),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildCreditBanner(context),
                            _buildSearchCostCaption(
                              context,
                              padding: const EdgeInsets.only(top: 6, bottom: 8),
                            ),
                            _buildPhotoCard(context),
                            const SizedBox(height: 8),
                            Card(
                              elevation: 1,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: ListTile(
                                dense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 2,
                                ),
                                leading: const FaIcon(
                                  FontAwesomeIcons.lightbulb,
                                  size: 18,
                                ),
                                title: Text(
                                  l10n.aiSearchAccuracyHint,
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            ResponsiveTwoColumnGrid(
                              children: [
                                WatchFormField(
                                  icon: const FaIcon(FontAwesomeIcons.building),
                                  enabled: !_isSearching,
                                  fieldTitle: l10n.manufacturerRowTitle,
                                  hintText: l10n.manufacturerRowHintText,
                                  maxLines: 1,
                                  controller: _makeController,
                                  focusNode: _makeFocusNode,
                                  textCapitalization: TextCapitalization.words,
                                ),
                                WatchFormField(
                                  icon: const Icon(Icons.watch),
                                  enabled: !_isSearching,
                                  fieldTitle: l10n.modelRowTitle,
                                  hintText: l10n.modelRowHintText,
                                  maxLines: 1,
                                  controller: _modelController,
                                  textCapitalization: TextCapitalization.words,
                                ),
                                WatchFormField(
                                  icon: const FaIcon(FontAwesomeIcons.hashtag),
                                  enabled: !_isSearching,
                                  fieldTitle: l10n.referenceNumberOptionalTitle,
                                  hintText: l10n.referenceNumberRowHelpText,
                                  maxLines: 1,
                                  controller: _refController,
                                  textCapitalization:
                                      TextCapitalization.characters,
                                ),
                                WatchFormField(
                                  icon: const FaIcon(FontAwesomeIcons.circleInfo),
                                  enabled: !_isSearching,
                                  fieldTitle: l10n.aiAdditionalDetailsLabel,
                                  hintText: l10n.aiAdditionalDetailsHint,
                                  minLines: 1,
                                  maxLines: 2,
                                  controller: _extraController,
                                  textCapitalization:
                                      TextCapitalization.sentences,
                                ),
                              ],
                            ),
                            if (_errorMessage != null) ...[
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                child: Text(
                                  _errorMessage!,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(color: Colors.red),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ],
                            _buildSearchCostCaption(
                              context,
                              padding: const EdgeInsets.only(top: 8, bottom: 12),
                            ),
                            Center(
                              child: ElevatedButton.icon(
                                onPressed: _isSearching ? null : _submitSearch,
                                icon: _isSearching
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.auto_awesome),
                                label: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                    horizontal: 6,
                                  ),
                                  child: Text(
                                    _isSearching
                                        ? l10n.aiSearchingLabel
                                        : l10n.aiSearchButton,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchCostCaption(
    BuildContext context, {
    required EdgeInsetsGeometry padding,
  }) {
    final l10n = AppLocalizations.of(context)!;
    return Obx(() {
      if (_creditController.isPro) {
        return const SizedBox(height: 10);
      }
      final cost = _creditController.getSearchCost(
        hasImage: _attachedImage != null,
        hasReferenceNumber: _refController.text.trim().isNotEmpty,
      );
      return Padding(
        padding: padding,
        child: Text(
          l10n.aiSearchCostLabel(cost),
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: Theme.of(context).hintColor),
        ),
      );
    });
  }

  Widget _buildCreditBanner(BuildContext context) {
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

      return Card(
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const FaIcon(
                    FontAwesomeIcons.coins,
                    size: 20,
                    color: Colors.amber,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                l10n.aiCreditBalanceLabel(balance, maxBank),
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              icon: const Icon(Icons.help_outline, size: 18),
                              tooltip: l10n.aiCreditsInfoTitle,
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 28,
                                minHeight: 28,
                              ),
                              onPressed: _showCreditsInfoDialog,
                            ),
                          ],
                        ),
                        if (isVerifying)
                          Text(
                            l10n.aiVerifyingRewardLabel,
                            style: Theme.of(context).textTheme.bodySmall,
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
                    Chip(label: Text(l10n.aiBankFullLabel))
                  else
                    OutlinedButton.icon(
                      onPressed: (_isSearching || (isLoadingAd && !isAdReady))
                          ? null
                          : _watchAdForCredits,
                      icon: const Icon(Icons.play_circle_outline, size: 18),
                      label: Text(
                        isLoadingAd && !isAdReady
                            ? l10n.aiLoadingAdLabel
                            : l10n.aiWatchAdButton(
                                _creditController.creditsPerAd,
                              ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              const Divider(height: 1),
              const SizedBox(height: 8),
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
                    onPressed: _isSearching ? null : _openUpgradeToPro,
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

  Widget _buildPhotoCard(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    if (_attachedImage == null) {
      return Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: _isSearching ? null : _pickPhoto,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.inversePrimary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.add_a_photo_outlined, size: 28),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.aiAttachPhotoLabel,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.aiPhotoOptionalLabel,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).hintColor,
                            ),
                      ),
                    ],
                  ),
                ),
                const FaIcon(FontAwesomeIcons.chevronRight, size: 16),
              ],
            ),
          ),
        ),
      );
    }

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.file(
                _attachedImage!,
                width: 72,
                height: 72,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  width: 72,
                  height: 72,
                  color: Theme.of(context).colorScheme.inversePrimary,
                  child: const Icon(Icons.watch, size: 32),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  OutlinedButton.icon(
                    onPressed: _isSearching ? null : _pickPhoto,
                    icon: const Icon(Icons.photo_camera_outlined, size: 18),
                    label: Text(l10n.aiChangePhotoLabel),
                  ),
                  TextButton.icon(
                    onPressed: _isSearching
                        ? null
                        : () {
                            setState(() {
                              _attachedImage = null;
                            });
                          },
                    icon: const Icon(Icons.close, size: 18),
                    label: Text(l10n.aiRemovePhotoLabel),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
