import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:wristcheck/config.dart';
import 'package:wristcheck/controllers/wristcheck_controller.dart';
import 'package:wristcheck/model/ai_recap_config.dart';
import 'package:wristcheck/model/ai_recap_insight.dart';
import 'package:wristcheck/model/enums/wrist_recap_enums.dart';
import 'package:wristcheck/model/watches.dart';
import 'package:wristcheck/services/ai_recap_insight_service.dart';
import 'package:wristcheck/util/recap_insight_payload_builder.dart';

enum AiRecapBannerState {
  hidden,
  teaserNotComplete,
  teaserInsufficientWears,
  readyToGenerate,
  loading,
  ready,
  readyDataChanged,
}

/// Manages reactive AI WristRecap banner state, cache hydration, and
/// race-safe generation/refresh calls when the user navigates between periods.
class AiRecapInsightController extends GetxController {
  AiRecapInsightController({
    AiRecapInsightService? service,
  }) : _service = service ?? AiRecapInsightService.instance;

  final AiRecapInsightService _service;

  WristCheckController get _wristCheckController =>
      Get.isRegistered<WristCheckController>()
          ? Get.find<WristCheckController>()
          : Get.put(WristCheckController());

  final bannerState = AiRecapBannerState.hidden.obs;
  final currentInsight = Rxn<AiRecapInsight>();
  final currentPayload = Rxn<RecapConsolidatedPayload>();
  final eligibility = Rxn<RecapEligibilityResult>();
  final isRefreshing = false.obs;
  final isOffline = false.obs;
  final lastError = Rxn<AiRecapException>();

  int _requestSequence = 0;

  AiRecapConfig get recapConfig => _wristCheckController.aiRecapConfig.value;

  /// Re-evaluates eligibility, builds the consolidated payload, and checks local/server cache
  /// for the active WristRecap period. Ignores stale responses if the period changes mid-flight.
  Future<void> syncForPeriod({
    required List<Watches> allWatches,
    required WristRecapEnums periodType,
    required int month,
    required int year,
    required String locale,
    DateTime? nowOverride,
    bool allowRemoteRead = true,
  }) async {
    final int seq = ++_requestSequence;
    lastError.value = null;
    isRefreshing(false);
    isOffline(false);

    if (!_wristCheckController.isAiRecapInsightsAvailable ||
        !RecapInsightPayloadBuilder.isSupportedPeriod(periodType)) {
      currentInsight.value = null;
      currentPayload.value = null;
      eligibility.value = null;
      bannerState(AiRecapBannerState.hidden);
      return;
    }

    final eval = RecapInsightPayloadBuilder.evaluateEligibility(
      allWatches: allWatches,
      periodType: periodType,
      month: month,
      year: year,
      config: recapConfig,
      now: nowOverride ?? WristCheckConfig.getNow(),
    );
    eligibility.value = eval;

    if (!eval.isPeriodCompletedOrFinalDay) {
      currentInsight.value = null;
      currentPayload.value = null;
      bannerState(AiRecapBannerState.teaserNotComplete);
      return;
    }

    if (!eval.meetsMinWears) {
      currentInsight.value = null;
      currentPayload.value = null;
      bannerState(AiRecapBannerState.teaserInsufficientWears);
      return;
    }

    final payload = RecapInsightPayloadBuilder.build(
      allWatches: allWatches,
      periodType: periodType,
      month: month,
      year: year,
      locale: locale,
    );
    currentPayload.value = payload;

    // Reset previous period's insight while checking cache for the new period
    currentInsight.value = null;
    bannerState(AiRecapBannerState.readyToGenerate);

    try {
      final cached = await _service.loadCachedInsight(
        payload: payload,
        allowRemoteRead: allowRemoteRead,
      );
      if (seq != _requestSequence) return;

      if (cached.hasInsight) {
        currentInsight.value = cached.insight;
        isOffline(false);
        bannerState(
          cached.isDataChanged
              ? AiRecapBannerState.readyDataChanged
              : AiRecapBannerState.ready,
        );
      } else {
        currentInsight.value = null;
        bannerState(AiRecapBannerState.readyToGenerate);
        if (allowRemoteRead) {
          final online = await _service.checkOnline();
          if (seq != _requestSequence) return;
          isOffline(!online);
        }
      }
    } catch (e) {
      debugPrint('AiRecapInsightController.syncForPeriod cache error: $e');
      if (seq != _requestSequence) return;
      currentInsight.value = null;
      bannerState(AiRecapBannerState.readyToGenerate);
    }
  }

  /// Generates a new insight or refreshes an existing one after data changes.
  /// Returns the resulting [AiRecapInsightResponse] on success, or throws a typed
  /// [AiRecapException] for the UI to present (e.g. insufficient credits dialog or snackbar).
  Future<AiRecapInsightResponse?> generate({bool forceRefresh = false}) async {
    final payload = currentPayload.value;
    if (payload == null) return null;

    final int seq = _requestSequence;
    lastError.value = null;

    final previousInsight = currentInsight.value;
    final previousState = bannerState.value;

    if (forceRefresh && previousInsight != null) {
      isRefreshing(true);
    } else {
      bannerState(AiRecapBannerState.loading);
    }

    try {
      final response = await _service.generateInsight(
        payload: payload,
        forceRefresh: forceRefresh,
      );
      if (seq != _requestSequence) return null;

      currentInsight.value = response.insight;
      isOffline(false);
      bannerState(
        response.dataChanged
            ? AiRecapBannerState.readyDataChanged
            : AiRecapBannerState.ready,
      );
      return response;
    } on AiRecapException catch (e) {
      if (seq != _requestSequence) return null;
      lastError.value = e;
      if (e is AiRecapOfflineException) {
        isOffline(true);
      }
      if (previousInsight != null) {
        currentInsight.value = previousInsight;
        bannerState(previousState);
      } else {
        bannerState(AiRecapBannerState.readyToGenerate);
      }
      rethrow;
    } finally {
      if (seq == _requestSequence) {
        isRefreshing(false);
      }
    }
  }
}
