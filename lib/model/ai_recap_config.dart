import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:wristcheck/model/enums/wrist_recap_enums.dart';

/// Parsed representation of the Firebase Remote Config `ai_recap_config` JSON parameter.
@immutable
class AiRecapConfig {
  const AiRecapConfig({
    this.enabled = false,
    this.monthlyCost = 1,
    this.annualCost = 1,
    this.minWearsMonthly = 3,
    this.minWearsAnnual = 10,
    this.proRegenCooldownHours = 24,
    this.maxRegensPerPeriod = 3,
  });

  static const AiRecapConfig defaults = AiRecapConfig();

  static const String remoteConfigKey = 'ai_recap_config';

  static const String defaultJsonString =
      '{"enabled":false,"monthly_cost":1,"annual_cost":1,"min_wears_monthly":3,"min_wears_annual":10,"pro_regen_cooldown_hours":24,"max_regens_per_period":3}';

  final bool enabled;
  final int monthlyCost;
  final int annualCost;
  final int minWearsMonthly;
  final int minWearsAnnual;
  final int proRegenCooldownHours;
  final int maxRegensPerPeriod;

  int costForPeriod(WristRecapEnums period) {
    return period == WristRecapEnums.annually ? annualCost : monthlyCost;
  }

  int minWearsForPeriod(WristRecapEnums period) {
    return period == WristRecapEnums.annually ? minWearsAnnual : minWearsMonthly;
  }

  factory AiRecapConfig.fromJsonString(String? rawJson) {
    if (rawJson == null || rawJson.trim().isEmpty) {
      return defaults;
    }
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) {
        return defaults;
      }
      return AiRecapConfig.fromMap(decoded);
    } catch (e) {
      debugPrint('AiRecapConfig.fromJsonString parse error: $e');
      return defaults;
    }
  }

  factory AiRecapConfig.fromMap(Map<String, dynamic> map) {
    return AiRecapConfig(
      enabled: _parseBool(map['enabled'], defaults.enabled),
      monthlyCost: _parseInt(map['monthly_cost'], defaults.monthlyCost, min: 0),
      annualCost: _parseInt(map['annual_cost'], defaults.annualCost, min: 0),
      minWearsMonthly: _parseInt(
        map['min_wears_monthly'],
        defaults.minWearsMonthly,
        min: 1,
      ),
      minWearsAnnual: _parseInt(
        map['min_wears_annual'],
        defaults.minWearsAnnual,
        min: 1,
      ),
      proRegenCooldownHours: _parseInt(
        map['pro_regen_cooldown_hours'],
        defaults.proRegenCooldownHours,
        min: 0,
      ),
      maxRegensPerPeriod: _parseInt(
        map['max_regens_per_period'],
        defaults.maxRegensPerPeriod,
        min: 1,
      ),
    );
  }

  static bool _parseBool(dynamic value, bool fallback) {
    if (value is bool) return value;
    if (value is String) {
      final lower = value.trim().toLowerCase();
      if (lower == 'true') return true;
      if (lower == 'false') return false;
    }
    return fallback;
  }

  static int _parseInt(dynamic value, int fallback, {int min = 0}) {
    int? parsed;
    if (value is int) {
      parsed = value;
    } else if (value is num) {
      parsed = value.toInt();
    } else if (value is String) {
      parsed = int.tryParse(value.trim());
    }
    if (parsed == null || parsed < min) return fallback;
    return parsed;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is AiRecapConfig &&
            enabled == other.enabled &&
            monthlyCost == other.monthlyCost &&
            annualCost == other.annualCost &&
            minWearsMonthly == other.minWearsMonthly &&
            minWearsAnnual == other.minWearsAnnual &&
            proRegenCooldownHours == other.proRegenCooldownHours &&
            maxRegensPerPeriod == other.maxRegensPerPeriod;
  }

  @override
  int get hashCode => Object.hash(
        enabled,
        monthlyCost,
        annualCost,
        minWearsMonthly,
        minWearsAnnual,
        proRegenCooldownHours,
        maxRegensPerPeriod,
      );
}
