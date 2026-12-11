import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive.dart';
import 'package:wristcheck/model/ai_recap_insight.dart';
import 'package:wristcheck/model/enums/wrist_recap_enums.dart';

/// Minimal key-value storage abstraction so [AiRecapCacheStore] can run over
/// Hive in production and an in-memory map in unit tests.
abstract class AiRecapKeyValueStorage {
  Future<String?> get(String key);
  Future<void> put(String key, String value);
  Future<void> delete(String key);
  Future<Iterable<String>> keys();
}

class HiveAiRecapStorage implements AiRecapKeyValueStorage {
  static const String boxName = 'AiRecapInsightsBox';

  Future<Box<String>?> _openBox() async {
    try {
      if (Hive.isBoxOpen(boxName)) {
        return Hive.box<String>(boxName);
      }
      return await Hive.openBox<String>(boxName);
    } catch (e) {
      debugPrint('HiveAiRecapStorage._openBox error: $e');
      return null;
    }
  }

  @override
  Future<String?> get(String key) async {
    final box = await _openBox();
    return box?.get(key);
  }

  @override
  Future<void> put(String key, String value) async {
    final box = await _openBox();
    await box?.put(key, value);
  }

  @override
  Future<void> delete(String key) async {
    final box = await _openBox();
    await box?.delete(key);
  }

  @override
  Future<Iterable<String>> keys() async {
    final box = await _openBox();
    if (box == null) return const [];
    return box.keys.map((k) => k.toString()).toList();
  }
}

class InMemoryAiRecapStorage implements AiRecapKeyValueStorage {
  final Map<String, String> _store = <String, String>{};

  @override
  Future<String?> get(String key) async => _store[key];

  @override
  Future<void> put(String key, String value) async {
    _store[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _store.remove(key);
  }

  @override
  Future<Iterable<String>> keys() async => _store.keys.toList();
}

/// Account-scoped local cache for AI WristRecap insights.
///
/// Keys are namespaced as `<userScope>::<periodType>::<periodKey>::<locale>`:
/// - Signed-in accounts use `user:<supabaseUid>`
/// - Anonymous Supabase sessions use `anon:<supabaseUid>`
/// - Pre-session offline contexts use `local_anon`
///
/// This prevents data collisions when a user uses multiple devices or transitions
/// between anonymous usage and a signed-in cloud account.
class AiRecapCacheStore {
  AiRecapCacheStore({AiRecapKeyValueStorage? storage})
      : _storage = storage ?? HiveAiRecapStorage();

  static final AiRecapCacheStore instance = AiRecapCacheStore();

  final AiRecapKeyValueStorage _storage;

  static const String signedInPrefix = 'user:';
  static const String anonPrefix = 'anon:';
  static const String localAnonScope = 'local_anon';

  static String scopeFor({required String? userId, required bool isAnonymous}) {
    final trimmed = userId?.trim() ?? '';
    if (trimmed.isEmpty) return localAnonScope;
    return isAnonymous ? '$anonPrefix$trimmed' : '$signedInPrefix$trimmed';
  }

  static String buildKey({
    required String scope,
    required WristRecapEnums periodType,
    required String periodKey,
    required String locale,
  }) {
    final periodTypeStr =
        periodType == WristRecapEnums.annually ? 'annually' : 'monthly';
    return '$scope::$periodTypeStr::$periodKey::$locale';
  }

  static String _periodSuffix({
    required WristRecapEnums periodType,
    required String periodKey,
    required String locale,
  }) {
    final periodTypeStr =
        periodType == WristRecapEnums.annually ? 'annually' : 'monthly';
    return '::$periodTypeStr::$periodKey::$locale';
  }

  /// Reads the cached insight for the active account scope.
  Future<AiRecapInsight?> read({
    required String? userId,
    required bool isAnonymous,
    required WristRecapEnums periodType,
    required String periodKey,
    required String locale,
  }) async {
    final primaryScope = scopeFor(userId: userId, isAnonymous: isAnonymous);
    final primaryKey = buildKey(
      scope: primaryScope,
      periodType: periodType,
      periodKey: periodKey,
      locale: locale,
    );

    final primary = await _decodeKey(primaryKey);
    if (primary != null) return primary;

    // If anonymous session has no entry yet, fall back to pre-session local_anon
    if ((isAnonymous || userId == null || userId.trim().isEmpty) &&
        primaryScope != localAnonScope) {
      final fallbackKey = buildKey(
        scope: localAnonScope,
        periodType: periodType,
        periodKey: periodKey,
        locale: locale,
      );
      return _decodeKey(fallbackKey);
    }

    return null;
  }

  /// Non-destructive continuity helper for signed-in accounts on the same device:
  /// If a user generated a recap anonymously before signing in and the server has
  /// no row for their signed-in account yet, returns the local anonymous entry
  /// ONLY when its `inputHash` matches current data (preventing stale collisions).
  Future<AiRecapInsight?> readAnonFallbackIfMatchingHash({
    required String expectedInputHash,
    required WristRecapEnums periodType,
    required String periodKey,
    required String locale,
  }) async {
    final suffix = _periodSuffix(
      periodType: periodType,
      periodKey: periodKey,
      locale: locale,
    );
    final normalizedExpected = expectedInputHash.trim().toLowerCase();
    final allKeys = await _storage.keys();

    for (final key in allKeys) {
      final isAnonKey =
          key.startsWith(anonPrefix) || key.startsWith('$localAnonScope::');
      if (!isAnonKey || !key.endsWith(suffix)) continue;

      final entry = await _decodeKey(key);
      if (entry != null &&
          entry.inputHash.toLowerCase() == normalizedExpected) {
        return entry;
      }
    }
    return null;
  }

  /// Saves an insight strictly under the active account scope.
  Future<void> write({
    required String? userId,
    required bool isAnonymous,
    required AiRecapInsight insight,
  }) async {
    final scope = scopeFor(userId: userId, isAnonymous: isAnonymous);
    final key = buildKey(
      scope: scope,
      periodType: insight.periodType,
      periodKey: insight.periodKey,
      locale: insight.locale,
    );
    await _storage.put(key, jsonEncode(insight.toJson()));
  }

  /// Clears all signed-in (`user:*`) cache entries on explicit sign-out while
  /// preserving any local anonymous entries (`anon:*`, `local_anon`).
  Future<void> clearSignedInEntries() async {
    final allKeys = await _storage.keys();
    for (final key in allKeys) {
      if (key.startsWith(signedInPrefix)) {
        await _storage.delete(key);
      }
    }
  }

  Future<AiRecapInsight?> _decodeKey(String key) async {
    final raw = await _storage.get(key);
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final insight = AiRecapInsight.fromJson(decoded);
      return insight.isValid ? insight : null;
    } catch (e) {
      debugPrint('AiRecapCacheStore._decodeKey error for $key: $e');
      return null;
    }
  }
}
