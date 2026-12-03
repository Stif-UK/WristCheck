import 'package:wristcheck/model/enums/category.dart';
import 'package:wristcheck/model/enums/complication_enums/date_complication_enum.dart';
import 'package:wristcheck/model/enums/movement_enum.dart';
import 'package:wristcheck/model/enums/stats_enums/case_material_enum.dart';
import 'package:wristcheck/model/enums/stats_enums/winder_direction_enum.dart';
import 'package:wristcheck/util/watch_data_validation_facade.dart';

enum AiConfidence { high, medium, low }

AiConfidence _parseConfidence(dynamic raw) {
  final str = raw?.toString().trim().toLowerCase();
  switch (str) {
    case 'high':
      return AiConfidence.high;
    case 'low':
      return AiConfidence.low;
    case 'medium':
    default:
      return AiConfidence.medium;
  }
}

class AiWatchCandidate {
  const AiWatchCandidate({
    required this.confidence,
    required this.matchSummary,
    required this.manufacturer,
    required this.model,
    this.referenceNumber,
    this.year,
    required this.category,
    required this.movement,
    required this.caseMaterial,
    this.caseDiameter,
    this.caseThickness,
    this.lugWidth,
    this.lug2lug,
    this.waterResistance,
    this.weight,
    this.crystal,
    this.crown,
    required this.dateComplication,
    this.primaryColour,
    this.secondaryColour,
    this.powerReserve,
    this.winderTPD,
    this.winderTPDmax,
    required this.winderDirection,
  });

  final AiConfidence confidence;
  final String matchSummary;
  final String manufacturer;
  final String model;
  final String? referenceNumber;
  final int? year;
  final String category;
  final String movement;
  final String caseMaterial;
  final double? caseDiameter;
  final double? caseThickness;
  final int? lugWidth;
  final double? lug2lug;
  final int? waterResistance; // Always in meters from backend
  final int? weight;
  final String? crystal;
  final String? crown;
  final String dateComplication;
  final String? primaryColour;
  final String? secondaryColour;
  final int? powerReserve;
  final int? winderTPD;
  final int? winderTPDmax;
  final String winderDirection;

  static String? _cleanString(dynamic value) {
    if (value == null) return null;
    final trimmed = value.toString().trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static int? _cleanPositiveInt(dynamic value, {int min = 0, int max = 100000}) {
    if (value == null) return null;
    final int? parsed = value is num
        ? value.round()
        : int.tryParse(value.toString().trim());
    if (parsed == null || parsed < min || parsed > max) return null;
    return parsed;
  }

  static double? _cleanPositiveDouble(
    dynamic value, {
    double min = 0,
    double max = 1000,
  }) {
    if (value == null) return null;
    final double? parsed = value is num
        ? value.toDouble()
        : double.tryParse(value.toString().trim());
    if (parsed == null || !parsed.isFinite || parsed <= min || parsed > max) {
      return null;
    }
    return (parsed * 100).round() / 100;
  }

  static String? _cleanValidatedColour(dynamic value) {
    final str = _cleanString(value);
    if (str == null) return null;
    return WatchDataValidationFacade.validatePrimaryColour(str) ? str : null;
  }

  static AiWatchCandidate? fromJson(Map<String, dynamic> json) {
    final manufacturer = _cleanString(json['manufacturer']);
    final model = _cleanString(json['model']);
    if (manufacturer == null ||
        model == null ||
        !WatchDataValidationFacade.validateManufacturer(manufacturer) ||
        !WatchDataValidationFacade.validateModel(model)) {
      return null;
    }

    final rawRef = _cleanString(json['referenceNumber']);
    final referenceNumber = rawRef != null &&
            WatchDataValidationFacade.validateReferenceNumber(rawRef)
        ? rawRef
        : null;

    final int maxYear = DateTime.now().year + 1;
    final year = _cleanPositiveInt(json['year'], min: 1850, max: maxYear);

    // Normalize enums through WristCheck's exact DB string converters
    final category = CategoryEnumLocalization.fromDbString(
      _cleanString(json['category']),
    ).toDbString();
    final movement = MovementEnumLocalization.fromDbString(
      _cleanString(json['movement']),
    ).toDbString();
    final caseMaterial = CaseMaterialEnumLocalization.fromDbString(
      _cleanString(json['caseMaterial']),
    ).toDbString();
    final dateComplication = DateComplicationEnumLocalization.fromDbString(
      _cleanString(json['dateComplication']),
    ).toDbString();
    final winderDirection = WinderDirectionEnumLocalization.fromDbString(
      _cleanString(json['winderDirection']),
    ).toDbString();

    final summary = _cleanString(json['matchSummary']) ?? '$manufacturer $model';

    return AiWatchCandidate(
      confidence: _parseConfidence(json['confidence']),
      matchSummary: summary,
      manufacturer: manufacturer,
      model: model,
      referenceNumber: referenceNumber,
      year: year,
      category: category,
      movement: movement,
      caseMaterial: caseMaterial,
      caseDiameter: _cleanPositiveDouble(json['caseDiameter'], min: 10, max: 80),
      caseThickness:
          _cleanPositiveDouble(json['caseThickness'], min: 1, max: 40),
      lugWidth: _cleanPositiveInt(json['lugWidth'], min: 4, max: 45),
      lug2lug: _cleanPositiveDouble(json['lug2lug'], min: 15, max: 90),
      waterResistance:
          _cleanPositiveInt(json['waterResistance'], min: 0, max: 12000),
      weight: _cleanPositiveInt(json['weight'], min: 5, max: 1000),
      crystal: _cleanString(json['crystal']),
      crown: _cleanString(json['crown']),
      dateComplication: dateComplication,
      primaryColour: _cleanValidatedColour(json['primaryColour']),
      secondaryColour: _cleanValidatedColour(json['secondaryColour']),
      powerReserve: _cleanPositiveInt(json['powerReserve'], min: 1, max: 1000),
      winderTPD: _cleanPositiveInt(json['winderTPD'], min: 100, max: 3000),
      winderTPDmax:
          _cleanPositiveInt(json['winderTPDmax'], min: 100, max: 3000),
      winderDirection: winderDirection,
    );
  }
}

class AiWatchLookupResponse {
  const AiWatchLookupResponse({
    required this.candidates,
    required this.remainingCredits,
    required this.costCharged,
    required this.cacheHit,
    required this.isPro,
  });

  final List<AiWatchCandidate> candidates;
  final int? remainingCredits;
  final int costCharged;
  final bool cacheHit;
  final bool isPro;

  factory AiWatchLookupResponse.fromJson(Map<String, dynamic> json) {
    final rawCandidates = json['candidates'];
    final candidates = <AiWatchCandidate>[];
    if (rawCandidates is List) {
      for (final item in rawCandidates) {
        if (item is Map<String, dynamic>) {
          final parsed = AiWatchCandidate.fromJson(item);
          if (parsed != null) {
            candidates.add(parsed);
          }
        } else if (item is Map) {
          final parsed = AiWatchCandidate.fromJson(
            Map<String, dynamic>.from(item),
          );
          if (parsed != null) {
            candidates.add(parsed);
          }
        }
      }
    }

    final remainingRaw = json['remainingCredits'];
    final int? remainingCredits = remainingRaw is num
        ? remainingRaw.toInt()
        : int.tryParse(remainingRaw?.toString() ?? '');

    final costRaw = json['costCharged'];
    final int costCharged = costRaw is num
        ? costRaw.toInt()
        : (int.tryParse(costRaw?.toString() ?? '') ?? 0);

    return AiWatchLookupResponse(
      candidates: candidates,
      remainingCredits: remainingCredits,
      costCharged: costCharged,
      cacheHit: json['cacheHit'] == true,
      isPro: json['isPro'] == true,
    );
  }
}
