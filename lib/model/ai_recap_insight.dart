import 'package:flutter/foundation.dart';
import 'package:wristcheck/model/enums/wrist_recap_enums.dart';

/// Structured AI-generated WristRecap insight returned by `watch-ai-recap-insight`
/// and persisted in both local Hive cache and `public.ai_recap_insights`.
@immutable
class AiRecapInsight {
  const AiRecapInsight({
    required this.headline,
    required this.summary,
    required this.highlights,
    this.unwornSpotlight,
    this.rotationTip,
    required this.periodType,
    required this.periodKey,
    required this.locale,
    required this.inputHash,
    required this.generatedAt,
    this.regenCount = 0,
    this.model,
  });

  final String headline;
  final String summary;
  final List<String> highlights;
  final String? unwornSpotlight;
  final String? rotationTip;
  final WristRecapEnums periodType;
  final String periodKey;
  final String locale;
  final String inputHash;
  final DateTime generatedAt;
  final int regenCount;
  final String? model;

  String get periodTypeKey =>
      periodType == WristRecapEnums.annually ? 'annually' : 'monthly';

  static WristRecapEnums parsePeriodType(String? raw) {
    return raw == 'annually'
        ? WristRecapEnums.annually
        : WristRecapEnums.monthly;
  }

  /// Formats a clean plain-text version suitable for Copy / Share actions.
  String toPlainText(String periodTitle) {
    final buffer = StringBuffer();
    buffer.writeln('$periodTitle — $headline');
    buffer.writeln();
    buffer.writeln(summary);
    if (highlights.isNotEmpty) {
      buffer.writeln();
      for (final item in highlights) {
        buffer.writeln('• $item');
      }
    }
    if (unwornSpotlight != null && unwornSpotlight!.trim().isNotEmpty) {
      buffer.writeln();
      buffer.writeln(unwornSpotlight!.trim());
    }
    if (rotationTip != null && rotationTip!.trim().isNotEmpty) {
      buffer.writeln();
      buffer.writeln(rotationTip!.trim());
    }
    return buffer.toString().trim();
  }

  Map<String, dynamic> toJson() {
    return {
      'headline': headline,
      'summary': summary,
      'highlights': highlights,
      'unwornSpotlight': unwornSpotlight,
      'rotationTip': rotationTip,
      'periodType': periodTypeKey,
      'periodKey': periodKey,
      'locale': locale,
      'inputHash': inputHash,
      'generatedAt': generatedAt.toUtc().toIso8601String(),
      'regenCount': regenCount,
      'model': model,
    };
  }

  /// Deserializes from local Hive cache JSON map.
  factory AiRecapInsight.fromJson(Map<String, dynamic> json) {
    final rawHighlights = json['highlights'];
    final highlights = rawHighlights is List
        ? rawHighlights
            .map((e) => e?.toString().trim() ?? '')
            .where((e) => e.isNotEmpty)
            .toList()
        : <String>[];

    final parsedDate =
        DateTime.tryParse(json['generatedAt']?.toString() ?? '') ??
            DateTime.now().toUtc();

    return AiRecapInsight(
      headline: (json['headline']?.toString() ?? '').trim(),
      summary: (json['summary']?.toString() ?? '').trim(),
      highlights: highlights,
      unwornSpotlight: _cleanNullable(json['unwornSpotlight']),
      rotationTip: _cleanNullable(json['rotationTip']),
      periodType: parsePeriodType(json['periodType']?.toString()),
      periodKey: (json['periodKey']?.toString() ?? '').trim(),
      locale: (json['locale']?.toString() ?? 'en').trim(),
      inputHash: (json['inputHash']?.toString() ?? '').trim().toLowerCase(),
      generatedAt: parsedDate,
      regenCount: (json['regenCount'] as num?)?.toInt() ?? 0,
      model: _cleanNullable(json['model']),
    );
  }

  /// Deserializes a row queried directly from `public.ai_recap_insights`.
  factory AiRecapInsight.fromServerRow(Map<String, dynamic> row) {
    final rawInsight = row['insight_json'];
    final insightMap = rawInsight is Map
        ? Map<String, dynamic>.from(rawInsight)
        : <String, dynamic>{};

    return AiRecapInsight.fromJson({
      ...insightMap,
      'periodType': row['period_type'],
      'periodKey': row['period_key'],
      'locale': row['locale'],
      'inputHash': row['input_hash'],
      'generatedAt': row['updated_at'] ?? row['created_at'],
      'regenCount': row['regen_count'],
      'model': row['model'],
    });
  }

  /// Deserializes from `watch-ai-recap-insight` Edge Function JSON response.
  factory AiRecapInsight.fromEdgeResponse(
    Map<String, dynamic> response, {
    required WristRecapEnums periodType,
    required String periodKey,
    required String locale,
  }) {
    final rawInsight = response['insight'];
    final insightMap = rawInsight is Map
        ? Map<String, dynamic>.from(rawInsight)
        : <String, dynamic>{};

    return AiRecapInsight.fromJson({
      ...insightMap,
      'periodType':
          periodType == WristRecapEnums.annually ? 'annually' : 'monthly',
      'periodKey': periodKey,
      'locale': locale,
      'inputHash': response['inputHash'],
      'generatedAt': response['generatedAt'],
      'regenCount': response['regenCount'],
      'model': response['model'],
    });
  }

  bool get isValid => headline.isNotEmpty && summary.isNotEmpty;

  static String? _cleanNullable(dynamic value) {
    if (value == null) return null;
    final trimmed = value.toString().trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is AiRecapInsight &&
            headline == other.headline &&
            summary == other.summary &&
            listEquals(highlights, other.highlights) &&
            unwornSpotlight == other.unwornSpotlight &&
            rotationTip == other.rotationTip &&
            periodType == other.periodType &&
            periodKey == other.periodKey &&
            locale == other.locale &&
            inputHash == other.inputHash &&
            generatedAt == other.generatedAt &&
            regenCount == other.regenCount &&
            model == other.model;
  }

  @override
  int get hashCode => Object.hash(
        headline,
        summary,
        Object.hashAll(highlights),
        unwornSpotlight,
        rotationTip,
        periodType,
        periodKey,
        locale,
        inputHash,
        generatedAt,
        regenCount,
        model,
      );
}

class AiRecapInsightResponse {
  const AiRecapInsightResponse({
    required this.insight,
    this.remainingCredits,
    required this.costCharged,
    required this.cacheHit,
    required this.dataChanged,
    required this.isPro,
  });

  final AiRecapInsight insight;
  final int? remainingCredits;
  final int costCharged;
  final bool cacheHit;
  final bool dataChanged;
  final bool isPro;
}
