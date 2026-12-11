import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wristcheck/api/purchase_api.dart';
import 'package:wristcheck/controllers/ai_credit_controller.dart';
import 'package:wristcheck/model/ai_recap_insight.dart';
import 'package:wristcheck/model/enums/wrist_recap_enums.dart';
import 'package:wristcheck/services/ai_recap_cache_store.dart';
import 'package:wristcheck/services/ai_watch_lookup_service.dart';
import 'package:wristcheck/util/recap_insight_payload_builder.dart';

class AiRecapException implements Exception {
  const AiRecapException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => 'AiRecapException($code): $message';
}

class AiRecapOfflineException extends AiRecapException {
  const AiRecapOfflineException()
      : super(
          'An internet connection is required to generate your AI Recap.',
          code: 'offline',
        );
}

class AiRecapInsufficientCreditsException extends AiRecapException {
  const AiRecapInsufficientCreditsException({
    required this.requiredCredits,
    required this.balance,
  }) : super(
          'Insufficient AI credits ($balance available, $requiredCredits required).',
          code: 'insufficient_credits',
        );

  final int requiredCredits;
  final int balance;
}

class AiRecapRegenCooldownException extends AiRecapException {
  const AiRecapRegenCooldownException({required this.retryAfterSeconds})
      : super(
          'Please wait before refreshing this summary again.',
          code: 'regen_cooldown_active',
        );

  final int retryAfterSeconds;
}

class AiRecapRegenLimitException extends AiRecapException {
  const AiRecapRegenLimitException({
    required this.maxRegens,
    required this.regenCount,
  }) : super(
          'Maximum refreshes reached for this period.',
          code: 'regen_limit_reached',
        );

  final int maxRegens;
  final int regenCount;
}

class AiRecapRateLimitException extends AiRecapException {
  const AiRecapRateLimitException()
      : super(
          'Daily AI fair-use limit reached. Please try again tomorrow.',
          code: 'daily_limit_reached',
        );
}

class AiRecapPeriodNotEligibleException extends AiRecapException {
  const AiRecapPeriodNotEligibleException()
      : super(
          'This period is not yet eligible for an AI Recap.',
          code: 'period_not_eligible',
        );
}

@immutable
class AiRecapUserIdentity {
  const AiRecapUserIdentity({
    required this.userId,
    required this.isAnonymous,
  });

  final String? userId;
  final bool isAnonymous;

  bool get hasSession => userId != null && userId!.trim().isNotEmpty;
  bool get isSignedInAccount => hasSession && !isAnonymous;
}

@immutable
class AiRecapCacheLookupResult {
  const AiRecapCacheLookupResult({
    this.insight,
    this.isDataChanged = false,
    this.fromRemote = false,
  });

  final AiRecapInsight? insight;
  final bool isDataChanged;
  final bool fromRemote;

  bool get hasInsight => insight != null;
}

/// Handles local/server cache hydration and `watch-ai-recap-insight` Edge Function calls.
class AiRecapInsightService {
  AiRecapInsightService({
    AiRecapCacheStore? cacheStore,
    AiRecapUserIdentity Function()? currentUserProvider,
    Future<AiRecapUserIdentity> Function()? ensureAuthSession,
    Future<bool> Function()? connectivityChecker,
    Future<AiRecapInsight?> Function({
      required String userId,
      required WristRecapEnums periodType,
      required String periodKey,
      required String locale,
    })? remoteCacheFetcher,
    Future<Map<String, dynamic>> Function({
      required Map<String, dynamic> body,
    })? edgeInvoker,
    Future<String?> Function()? rcAppUserIdProvider,
  })  : _cacheStore = cacheStore ?? AiRecapCacheStore.instance,
        _currentUserProvider = currentUserProvider ?? _defaultCurrentUser,
        _ensureAuthSession = ensureAuthSession ?? _defaultEnsureAuthSession,
        _connectivityChecker =
            connectivityChecker ?? AiWatchLookupService.hasNetworkConnection,
        _remoteCacheFetcher = remoteCacheFetcher ?? _defaultRemoteCacheFetcher,
        _edgeInvoker = edgeInvoker ?? _defaultEdgeInvoker,
        _rcAppUserIdProvider = rcAppUserIdProvider ?? _defaultRcAppUserId;

  static final AiRecapInsightService instance = AiRecapInsightService();

  static const String _functionName = 'watch-ai-recap-insight';
  static const String _insightsTable = 'ai_recap_insights';
  static const Duration _requestTimeout = Duration(seconds: 35);

  final AiRecapCacheStore _cacheStore;
  final AiRecapUserIdentity Function() _currentUserProvider;
  final Future<AiRecapUserIdentity> Function() _ensureAuthSession;
  final Future<bool> Function() _connectivityChecker;
  final Future<AiRecapInsight?> Function({
    required String userId,
    required WristRecapEnums periodType,
    required String periodKey,
    required String locale,
  }) _remoteCacheFetcher;
  final Future<Map<String, dynamic>> Function({
    required Map<String, dynamic> body,
  }) _edgeInvoker;
  final Future<String?> Function() _rcAppUserIdProvider;

  static AiRecapUserIdentity _defaultCurrentUser() {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) {
        return const AiRecapUserIdentity(userId: null, isAnonymous: true);
      }
      return AiRecapUserIdentity(
        userId: user.id,
        isAnonymous: user.isAnonymous,
      );
    } catch (_) {
      return const AiRecapUserIdentity(userId: null, isAnonymous: true);
    }
  }

  static Future<AiRecapUserIdentity> _defaultEnsureAuthSession() async {
    final user = await AiWatchLookupService.ensureAiAuthSession();
    return AiRecapUserIdentity(
      userId: user.id,
      isAnonymous: user.isAnonymous,
    );
  }

  static Future<String?> _defaultRcAppUserId() async {
    try {
      final rcId = await PurchaseApi.getAppUserID();
      if (rcId.isNotEmpty && rcId != 'N/A') return rcId;
    } catch (_) {}
    return null;
  }

  static Future<AiRecapInsight?> _defaultRemoteCacheFetcher({
    required String userId,
    required WristRecapEnums periodType,
    required String periodKey,
    required String locale,
  }) async {
    final periodTypeStr =
        periodType == WristRecapEnums.annually ? 'annually' : 'monthly';
    final row = await Supabase.instance.client
        .from(_insightsTable)
        .select(
          'period_type, period_key, locale, input_hash, insight_json, model, regen_count, created_at, updated_at',
        )
        .eq('user_id', userId)
        .eq('period_type', periodTypeStr)
        .eq('period_key', periodKey)
        .eq('locale', locale)
        .maybeSingle();

    if (row == null) return null;
    final insight = AiRecapInsight.fromServerRow(row);
    return insight.isValid ? insight : null;
  }

  static Future<Map<String, dynamic>> _defaultEdgeInvoker({
    required Map<String, dynamic> body,
  }) async {
    final response = await Supabase.instance.client.functions
        .invoke(_functionName, body: body)
        .timeout(_requestTimeout);

    final data = response.data;
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    if (data is String) {
      final decoded = jsonDecode(data);
      if (decoded is Map<String, dynamic>) return decoded;
    }
    throw const AiRecapException(
      'Unexpected response format from AI recap service.',
      code: 'invalid_response',
    );
  }

  /// Exposes the configured connectivity check for UI offline hints.
  Future<bool> checkOnline() => _connectivityChecker();

  /// Checks local cache first; on miss, performs a read-through RLS SELECT on
  /// `public.ai_recap_insights` (zero Edge Function cost) and hydrates local cache.
  ///
  /// For signed-in accounts with no local or server entry yet, falls back to a
  /// matching-hash anonymous local entry on the same device without overwriting
  /// anything on the server.
  Future<AiRecapCacheLookupResult> loadCachedInsight({
    required RecapConsolidatedPayload payload,
    bool allowRemoteRead = true,
  }) async {
    final identity = _currentUserProvider();

    // 1. Check active user scope in local cache
    final localHit = await _cacheStore.read(
      userId: identity.userId,
      isAnonymous: identity.isAnonymous,
      periodType: payload.periodType,
      periodKey: payload.periodKey,
      locale: payload.locale,
    );
    if (localHit != null) {
      return AiRecapCacheLookupResult(
        insight: localHit,
        isDataChanged:
            localHit.inputHash.toLowerCase() != payload.inputHash.toLowerCase(),
        fromRemote: false,
      );
    }

    // 2. Read-through server hydration if a Supabase session exists and device is online
    if (allowRemoteRead && identity.hasSession) {
      try {
        final online = await _connectivityChecker();
        if (online) {
          final remoteInsight = await _remoteCacheFetcher(
            userId: identity.userId!,
            periodType: payload.periodType,
            periodKey: payload.periodKey,
            locale: payload.locale,
          );
          if (remoteInsight != null) {
            await _cacheStore.write(
              userId: identity.userId,
              isAnonymous: identity.isAnonymous,
              insight: remoteInsight,
            );
            return AiRecapCacheLookupResult(
              insight: remoteInsight,
              isDataChanged: remoteInsight.inputHash.toLowerCase() !=
                  payload.inputHash.toLowerCase(),
              fromRemote: true,
            );
          }
        }
      } catch (e) {
        debugPrint('AiRecapInsightService.loadCachedInsight remote read error: $e');
      }
    }

    // 3. Non-destructive anonymous continuity fallback for newly signed-in accounts
    if (identity.isSignedInAccount) {
      final anonHit = await _cacheStore.readAnonFallbackIfMatchingHash(
        expectedInputHash: payload.inputHash,
        periodType: payload.periodType,
        periodKey: payload.periodKey,
        locale: payload.locale,
      );
      if (anonHit != null) {
        return AiRecapCacheLookupResult(
          insight: anonHit,
          isDataChanged: false,
          fromRemote: false,
        );
      }
    }

    return const AiRecapCacheLookupResult();
  }

  /// Generates (or refreshes after data change) an AI WristRecap insight via
  /// the `watch-ai-recap-insight` Edge Function.
  Future<AiRecapInsightResponse> generateInsight({
    required RecapConsolidatedPayload payload,
    bool forceRefresh = false,
  }) async {
    final online = await _connectivityChecker();
    if (!online) {
      throw const AiRecapOfflineException();
    }

    final identity = await _ensureAuthSession();
    String? rcAppUserId;
    if (identity.isAnonymous) {
      rcAppUserId = await _rcAppUserIdProvider();
    }

    final requestBody = <String, dynamic>{
      'periodType': payload.periodTypeKey,
      'periodKey': payload.periodKey,
      'locale': payload.locale,
      'inputHash': payload.inputHash,
      'forceRefresh': forceRefresh,
      'summaryData': payload.summaryData,
      if (rcAppUserId != null) 'rcAppUserId': rcAppUserId,
    };

    try {
      final raw = await _edgeInvoker(body: requestBody);

      final insight = AiRecapInsight.fromEdgeResponse(
        raw,
        periodType: payload.periodType,
        periodKey: payload.periodKey,
        locale: payload.locale,
      );
      if (!insight.isValid) {
        throw const AiRecapException(
          'Received an empty AI recap summary.',
          code: 'invalid_output',
        );
      }

      await _cacheStore.write(
        userId: identity.userId,
        isAnonymous: identity.isAnonymous,
        insight: insight,
      );

      final remainingCredits = (raw['remainingCredits'] as num?)?.toInt();
      if (remainingCredits != null && Get.isRegistered<AiCreditController>()) {
        Get.find<AiCreditController>().applyServerBalance(remainingCredits);
      }

      return AiRecapInsightResponse(
        insight: insight,
        remainingCredits: remainingCredits,
        costCharged: (raw['costCharged'] as num?)?.toInt() ?? 0,
        cacheHit: raw['cacheHit'] == true,
        dataChanged: raw['dataChanged'] == true,
        isPro: raw['isPro'] == true,
      );
    } on FunctionException catch (e) {
      throw _mapFunctionException(e);
    } on TimeoutException {
      throw const AiRecapException(
        'AI Recap timed out. Please try again.',
        code: 'timeout',
      );
    } on AiRecapException {
      rethrow;
    } catch (e) {
      throw AiRecapException(
        'AI Recap request failed: $e',
        code: 'unknown',
      );
    }
  }

  static AiRecapException _mapFunctionException(FunctionException e) {
    final details = _extractErrorMap(e.details);
    final code = details['error']?.toString();

    if (e.status == 402 || code == 'insufficient_credits') {
      return AiRecapInsufficientCreditsException(
        requiredCredits: (details['requiredCredits'] as num?)?.toInt() ?? 1,
        balance: (details['balance'] as num?)?.toInt() ?? 0,
      );
    }
    if (code == 'regen_cooldown_active') {
      return AiRecapRegenCooldownException(
        retryAfterSeconds: (details['retryAfterSeconds'] as num?)?.toInt() ?? 0,
      );
    }
    if (code == 'regen_limit_reached') {
      return AiRecapRegenLimitException(
        maxRegens: (details['maxRegens'] as num?)?.toInt() ?? 3,
        regenCount: (details['regenCount'] as num?)?.toInt() ?? 3,
      );
    }
    if (e.status == 429 || code == 'daily_limit_reached') {
      return const AiRecapRateLimitException();
    }
    if (code == 'period_not_eligible') {
      return const AiRecapPeriodNotEligibleException();
    }

    final message = details['error']?.toString() ??
        e.reasonPhrase ??
        'AI Recap service unavailable.';
    return AiRecapException(message, code: code ?? 'http_${e.status}');
  }

  static Map<String, dynamic> _extractErrorMap(dynamic details) {
    if (details is Map<String, dynamic>) return details;
    if (details is Map) return Map<String, dynamic>.from(details);
    if (details is String && details.trim().startsWith('{')) {
      try {
        final decoded = jsonDecode(details);
        if (decoded is Map<String, dynamic>) return decoded;
      } catch (_) {}
    }
    return const {};
  }
}
