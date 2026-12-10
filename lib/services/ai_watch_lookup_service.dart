import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wristcheck/api/keys.dart';
import 'package:wristcheck/api/purchase_api.dart';
import 'package:wristcheck/model/ai_watch_candidate.dart';
import 'package:wristcheck/util/images_util.dart';

class AiLookupException implements Exception {
  const AiLookupException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => 'AiLookupException($code): $message';
}

class AiInsufficientCreditsException extends AiLookupException {
  const AiInsufficientCreditsException({
    required this.requiredCredits,
    required this.balance,
  }) : super(
          'Insufficient AI credits ($balance available, $requiredCredits required).',
          code: 'insufficient_credits',
        );

  final int requiredCredits;
  final int balance;
}

class AiNoMatchException extends AiLookupException {
  const AiNoMatchException()
      : super(
          'No matching watch models were found for this query.',
          code: 'no_match_found',
        );
}

class AiRateLimitException extends AiLookupException {
  const AiRateLimitException()
      : super(
          'Daily AI search limit reached. Please try again tomorrow.',
          code: 'daily_limit_reached',
        );
}

class AiWatchLookupService {
  static const String _lookupFunctionName = 'watch-ai-lookup';
  static const String _walletsTable = 'ai_credit_wallets';
  static const Duration _lookupTimeout = Duration(seconds: 35);
  static const Duration _connectivityTimeout = Duration(milliseconds: 1200);

  static SupabaseClient get _supabase => Supabase.instance.client;

  /// Fast connectivity check against the Supabase AI host.
  /// Returns false quickly when offline or on a dead network.
  static Future<bool> hasNetworkConnection({
    Duration timeout = _connectivityTimeout,
  }) async {
    try {
      final host = Uri.parse(WristCheckKeys.getSupabaseUrl()).host;
      if (host.isEmpty) return false;
      final addresses = await InternetAddress.lookup(host).timeout(timeout);
      return addresses.any((addr) => addr.rawAddress.isNotEmpty);
    } catch (_) {
      return false;
    }
  }

  /// Returns true when the user has a full (non-anonymous) Supabase account session.
  static bool get isSignedInAccount {
    try {
      final user = _supabase.auth.currentUser;
      return user != null && !user.isAnonymous;
    } catch (_) {
      return false;
    }
  }

  /// Ensures a Supabase user session exists for AI lookup / SSV credit banking.
  /// If the user is not signed in to a cloud sync account, signs in anonymously.
  /// Existing sync guards ensure anonymous sessions never trigger cloud sync.
  static Future<User> ensureAiAuthSession() async {
    final existingUser = _supabase.auth.currentUser;
    if (existingUser != null) {
      return existingUser;
    }

    final response = await _supabase.auth.signInAnonymously();
    final user = response.user ?? _supabase.auth.currentUser;
    if (user == null) {
      throw const AiLookupException(
        'Could not establish a session for AI search.',
        code: 'auth_failed',
      );
    }
    return user;
  }

  /// Fetches the server-authoritative credit balance from `ai_credit_wallets`.
  /// If no user session exists yet and [createAnonymousIfMissing] is false, returns 0.
  static Future<int> fetchCreditBalance({
    bool createAnonymousIfMissing = false,
  }) async {
    User? user = _supabase.auth.currentUser;
    if (user == null) {
      if (!createAnonymousIfMissing) return 0;
      user = await ensureAiAuthSession();
    }

    final row = await _supabase
        .from(_walletsTable)
        .select('balance')
        .eq('user_id', user.id)
        .maybeSingle();

    final rawBalance = row?['balance'];
    if (rawBalance is num) return rawBalance.toInt();
    return int.tryParse(rawBalance?.toString() ?? '') ?? 0;
  }

  /// Invokes the `watch-ai-lookup` Supabase Edge Function using either
  /// an attached photo, make + model (+ optional SKU/ref & notes), or both.
  static Future<AiWatchLookupResponse> lookupWatch({
    String? make,
    String? model,
    String? referenceNumber,
    String? extraDetails,
    File? imageFile,
  }) async {
    final cleanMake = make?.trim() ?? '';
    final cleanModel = model?.trim() ?? '';
    final cleanRef = referenceNumber?.trim() ?? '';
    final cleanExtra = extraDetails?.trim() ?? '';

    final bool hasImage = imageFile != null;
    final bool hasMakeModel = cleanMake.isNotEmpty && cleanModel.isNotEmpty;

    if (!hasImage && !hasMakeModel) {
      throw const AiLookupException(
        'Please attach a photo or enter both manufacturer and model.',
        code: 'invalid_input',
      );
    }

    final user = await ensureAiAuthSession();

    String? imageBase64;
    String? mimeType;
    if (imageFile != null) {
      final encoded = await ImagesUtil.encodeImageForAiLookup(imageFile);
      if (encoded == null) {
        throw const AiLookupException(
          'Could not process the selected image for AI lookup.',
          code: 'image_encode_failed',
        );
      }
      imageBase64 = encoded.base64;
      mimeType = encoded.mimeType;
    }

    String? rcAppUserId;
    if (user.isAnonymous) {
      final rcId = await PurchaseApi.getAppUserID();
      if (rcId.isNotEmpty && rcId != 'N/A') {
        rcAppUserId = rcId;
      }
    }

    final payload = <String, dynamic>{
      if (cleanMake.isNotEmpty) 'make': cleanMake,
      if (cleanModel.isNotEmpty) 'model': cleanModel,
      if (cleanRef.isNotEmpty) 'referenceNumber': cleanRef,
      if (cleanExtra.isNotEmpty) 'extraDetails': cleanExtra,
      if (imageBase64 != null) 'imageBase64': imageBase64,
      if (mimeType != null) 'mimeType': mimeType,
      if (rcAppUserId != null) 'rcAppUserId': rcAppUserId,
    };

    try {
      final response = await _supabase.functions
          .invoke(_lookupFunctionName, body: payload)
          .timeout(_lookupTimeout);

      final Map<String, dynamic> data = _normalizeResponseMap(response.data);
      if (response.status >= 400) {
        throw _mapErrorResponse(response.status, data);
      }

      final parsed = AiWatchLookupResponse.fromJson(data);
      if (parsed.candidates.isEmpty) {
        throw const AiNoMatchException();
      }
      return parsed;
    } on AiLookupException {
      rethrow;
    } on FunctionException catch (e) {
      final Map<String, dynamic> details = _normalizeResponseMap(e.details);
      throw _mapErrorResponse(e.status, details, fallbackMessage: e.reasonPhrase);
    } on TimeoutException {
      throw const AiLookupException(
        'AI watch search timed out. Please try again.',
        code: 'timeout',
      );
    } catch (e) {
      debugPrint('AiWatchLookupService unexpected error: $e');
      throw const AiLookupException(
        'Unable to reach AI watch search. Please check your connection and try again.',
        code: 'network_error',
      );
    }
  }

  static Map<String, dynamic> _normalizeResponseMap(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) return decoded;
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    return const {};
  }

  static AiLookupException _mapErrorResponse(
    int status,
    Map<String, dynamic> data, {
    String? fallbackMessage,
  }) {
    final code = data['error']?.toString();
    if (status == 402 || code == 'insufficient_credits') {
      final requiredCredits = (data['requiredCredits'] as num?)?.toInt() ?? 1;
      final balance = (data['balance'] as num?)?.toInt() ?? 0;
      return AiInsufficientCreditsException(
        requiredCredits: requiredCredits,
        balance: balance,
      );
    }
    if (status == 422 || code == 'no_match_found') {
      return const AiNoMatchException();
    }
    if (status == 429 || code == 'daily_limit_reached') {
      return const AiRateLimitException();
    }
    return AiLookupException(
      fallbackMessage ?? code ?? 'AI watch lookup failed ($status).',
      code: code ?? 'http_$status',
    );
  }
}
