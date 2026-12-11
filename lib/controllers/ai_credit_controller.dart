import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:wristcheck/config.dart';
import 'package:wristcheck/controllers/wristcheck_controller.dart';
import 'package:wristcheck/model/adunits.dart';
import 'package:wristcheck/model/enums/wrist_recap_enums.dart';
import 'package:wristcheck/services/ai_watch_lookup_service.dart';

class AiCreditController extends GetxController {
  WristCheckController get _wristCheckController =>
      Get.isRegistered<WristCheckController>()
          ? Get.find<WristCheckController>()
          : Get.put(WristCheckController());

  final balance = 0.obs;
  final isLoadingBalance = false.obs;
  final isVerifyingReward = false.obs;
  final isAdReady = false.obs;
  final isLoadingAd = false.obs;
  final lastError = RxnString();

  RewardedAd? _rewardedAd;
  bool _isShowingAd = false;
  Completer<bool>? _preloadCompleter;
  final isRewardPending = false.obs;

  bool get isPro => _wristCheckController.isAppPro.value;
  int get maxBank => _wristCheckController.aiMaxCreditBank.value;
  int get creditsPerAd => _wristCheckController.aiCreditsPerAd.value;
  bool get isBankFull => balance.value >= maxBank;
  bool get canWatchAd => !isPro && !isBankFull && !_isShowingAd;

  /// Returns the credit cost for a query based on Remote Config & Pro status.
  int getSearchCost({
    required bool hasImage,
    required bool hasReferenceNumber,
  }) {
    if (isPro) return 0;
    if (!hasImage || hasReferenceNumber) {
      return _wristCheckController.aiTextSearchCost.value;
    }
    return _wristCheckController.aiImageSearchCost.value;
  }

  /// Returns the credit cost for an AI WristRecap insight based on Remote Config & Pro status.
  int getRecapCost(WristRecapEnums period) {
    if (isPro) return 0;
    return _wristCheckController.aiRecapConfig.value.costForPeriod(period);
  }

  /// Selects the appropriate Rewarded Ad unit ID matching the active Supabase environment.
  /// Debug builds point to Supabase Dev, so they must use Dev SSV ad units.
  String getActiveAdUnitId() {
    final bool useProdUnits = kReleaseMode && WristCheckConfig.prodBuild;
    if (!useProdUnits) {
      return AdUnits.aiSearchDevRewardedAd;
    }
    return _wristCheckController.aiRewardTier.value == 'tier1'
        ? AdUnits.aiSearchTier1RewardedAd
        : AdUnits.aiSearchStandardRewardedAd;
  }

  /// Called lazily when the user opens AI Watch Search.
  Future<void> initializeForSearch() async {
    lastError.value = null;
    isRewardPending(false);
    if (isPro) return;
    await refreshBalance(createAnonymousIfMissing: true);
    if (!isBankFull && !isAdReady.value && !isLoadingAd.value) {
      unawaited(preloadRewardedAd());
    }
  }

  Future<void> refreshBalance({bool createAnonymousIfMissing = false}) async {
    if (isPro) return;
    isLoadingBalance(true);
    try {
      final serverBalance = await AiWatchLookupService.fetchCreditBalance(
        createAnonymousIfMissing: createAnonymousIfMissing,
      );
      balance(serverBalance.clamp(0, maxBank));
    } catch (e) {
      debugPrint('AiCreditController.refreshBalance error: $e');
    } finally {
      isLoadingBalance(false);
    }
  }

  void applyServerBalance(int? newBalance) {
    if (newBalance == null) return;
    balance(newBalance.clamp(0, maxBank));
  }

  Future<bool> preloadRewardedAd() async {
    if (isPro || isBankFull) return false;
    if (isAdReady.value && _rewardedAd != null) return true;
    if (_preloadCompleter != null && !_preloadCompleter!.isCompleted) {
      return _preloadCompleter!.future;
    }

    final adUnitId = getActiveAdUnitId();
    if (adUnitId.startsWith('TODO_')) {
      debugPrint('AiCreditController: Skipping preload for unconfigured ad unit ($adUnitId).');
      lastError.value = 'Rewarded ad unit is not configured yet.';
      return false;
    }

    final completer = Completer<bool>();
    _preloadCompleter = completer;
    isLoadingAd(true);
    lastError.value = null;

    await RewardedAd.load(
      adUnitId: adUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewardedAd?.dispose();
          _rewardedAd = ad;
          isAdReady(true);
          isLoadingAd(false);
          lastError.value = null;
          if (!completer.isCompleted) {
            completer.complete(true);
          }
        },
        onAdFailedToLoad: (error) {
          debugPrint('AiCreditController RewardedAd failed to load: $error');
          _rewardedAd = null;
          isAdReady(false);
          isLoadingAd(false);
          lastError.value =
              'Ad unavailable right now (AdMob code ${error.code}). New ad units can take up to a few hours to serve, or register this device as an AdMob Test Device.';
          if (!completer.isCompleted) {
            completer.complete(false);
          }
        },
      ),
    );

    return completer.future;
  }

  /// Shows the preloaded RewardedAd with AdMob SSV options bound to the user's Supabase ID.
  /// Returns `true` if a reward increase was observed from SSV.
  Future<bool> showRewardedAdForCredits() async {
    lastError.value = null;
    isRewardPending(false);
    if (isPro || isBankFull || _isShowingAd) return false;

    if (_rewardedAd == null) {
      final loaded = await preloadRewardedAd().timeout(
        const Duration(seconds: 8),
        onTimeout: () => false,
      );
      if (!loaded || _rewardedAd == null) {
        lastError.value ??= 'Ad is still loading. Please try again in a moment.';
        return false;
      }
    }

    final ad = _rewardedAd!;
    try {
      final user = await AiWatchLookupService.ensureAiAuthSession();
      final int previousBalance = balance.value;
      final completer = Completer<bool>();
      bool userEarnedReward = false;

      _isShowingAd = true;
      _rewardedAd = null;
      isAdReady(false);

      await ad.setServerSideOptions(
        ServerSideVerificationOptions(userId: user.id),
      );

      ad.fullScreenContentCallback = FullScreenContentCallback(
        onAdDismissedFullScreenContent: (dismissedAd) async {
          dismissedAd.dispose();
          _isShowingAd = false;

          if (userEarnedReward) {
            final updated = await _pollForSsvCreditUpdate(previousBalance);
            if (!updated) {
              isRewardPending(true);
            }
            if (!isBankFull) {
              unawaited(preloadRewardedAd());
            }
            if (!completer.isCompleted) {
              completer.complete(updated);
            }
          } else {
            if (!isBankFull) {
              unawaited(preloadRewardedAd());
            }
            if (!completer.isCompleted) {
              completer.complete(false);
            }
          }
        },
        onAdFailedToShowFullScreenContent: (failedAd, error) {
          debugPrint('AiCreditController RewardedAd failed to show: $error');
          failedAd.dispose();
          _isShowingAd = false;
          unawaited(preloadRewardedAd());
          lastError.value = 'Unable to display ad right now.';
          if (!completer.isCompleted) {
            completer.complete(false);
          }
        },
      );

      ad.show(
        onUserEarnedReward: (adView, reward) {
          userEarnedReward = true;
        },
      );

      return await completer.future;
    } catch (e) {
      debugPrint('AiCreditController.showRewardedAdForCredits error: $e');
      _isShowingAd = false;
      lastError.value = 'Could not start rewarded ad.';
      return false;
    }
  }

  Future<bool> _pollForSsvCreditUpdate(int previousBalance) async {
    isVerifyingReward(true);
    try {
      for (int attempt = 0; attempt < 6; attempt++) {
        await Future.delayed(const Duration(seconds: 1));
        final latest = await AiWatchLookupService.fetchCreditBalance();
        balance(latest.clamp(0, maxBank));
        if (latest > previousBalance) {
          return true;
        }
      }
      return false;
    } catch (e) {
      debugPrint('AiCreditController._pollForSsvCreditUpdate error: $e');
      return false;
    } finally {
      isVerifyingReward(false);
    }
  }

  @override
  void onClose() {
    _rewardedAd?.dispose();
    _rewardedAd = null;
    super.onClose();
  }
}
