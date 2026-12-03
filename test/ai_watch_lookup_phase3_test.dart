import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wristcheck/config.dart';
import 'package:wristcheck/controllers/ai_credit_controller.dart';
import 'package:wristcheck/controllers/wristcheck_controller.dart';
import 'package:wristcheck/model/ai_watch_candidate.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';

void main() {
  setUp(() async {
    Get.reset();
    SharedPreferences.setMockInitialValues({
      'appPurchased': false,
      'locale': 'en_US',
    });
    await WristCheckPreferences.init();
    WristCheckConfig.enableAiWatchSearch = true;
    WristCheckConfig.acknowledgePurchase = true;
  });

  group('AiWatchCandidate parsing', () {
    test('parses a complete valid candidate with exact enum values', () {
      final candidate = AiWatchCandidate.fromJson({
        'confidence': 'high',
        'matchSummary': '42mm Black Dial, Calibre 3861',
        'manufacturer': 'Omega',
        'model': 'Speedmaster Professional',
        'referenceNumber': '310.30.42.50.01.001',
        'year': 2021,
        'category': 'Chronograph',
        'movement': 'Mechanical - Manual',
        'caseMaterial': 'Steel',
        'caseDiameter': 42.0,
        'caseThickness': 13.18,
        'lugWidth': 20,
        'lug2lug': 47.5,
        'waterResistance': 50,
        'weight': 138,
        'crystal': 'Sapphire',
        'crown': 'Push-pull',
        'dateComplication': 'No Date',
        'primaryColour': 'Black',
        'secondaryColour': 'Silver',
        'powerReserve': 50,
        'winderTPD': null,
        'winderTPDmax': null,
        'winderDirection': '',
      });

      expect(candidate, isNotNull);
      expect(candidate!.confidence, AiConfidence.high);
      expect(candidate.manufacturer, 'Omega');
      expect(candidate.model, 'Speedmaster Professional');
      expect(candidate.referenceNumber, '310.30.42.50.01.001');
      expect(candidate.category, 'Chronograph');
      expect(candidate.movement, 'Mechanical - Manual');
      expect(candidate.caseMaterial, 'Steel');
      expect(candidate.dateComplication, 'No Date');
      expect(candidate.caseDiameter, 42.0);
      expect(candidate.waterResistance, 50);
    });

    test('falls back safely for unknown enums and out-of-range numbers', () {
      final candidate = AiWatchCandidate.fromJson({
        'confidence': 'unknown_value',
        'manufacturer': 'Seiko',
        'model': 'Alpinist',
        'year': 1200,
        'category': 'MadeUpCategory',
        'movement': 'MagicCalibre',
        'caseMaterial': 'Unobtanium',
        'dateComplication': 'WeirdDate',
        'winderDirection': 'Sideways',
        'caseDiameter': 999.0,
        'waterResistance': -10,
        'primaryColour': 'Green123!',
      });

      expect(candidate, isNotNull);
      expect(candidate!.confidence, AiConfidence.medium);
      expect(candidate.year, isNull);
      expect(candidate.category, 'Not Selected');
      expect(candidate.movement, 'Not Entered');
      expect(candidate.caseMaterial, 'Not Entered');
      expect(candidate.dateComplication, 'Not Entered');
      expect(candidate.winderDirection, '');
      expect(candidate.caseDiameter, isNull);
      expect(candidate.waterResistance, isNull);
      expect(candidate.primaryColour, isNull);
    });

    test('returns null if manufacturer or model is missing/invalid', () {
      expect(
        AiWatchCandidate.fromJson({'manufacturer': '', 'model': 'Submariner'}),
        isNull,
      );
      expect(
        AiWatchCandidate.fromJson({'manufacturer': 'Rolex'}),
        isNull,
      );
    });
  });

  group('AiWatchLookupResponse parsing', () {
    test('parses response metadata and skips invalid candidates', () {
      final response = AiWatchLookupResponse.fromJson({
        'candidates': [
          {
            'confidence': 'high',
            'manufacturer': 'Tudor',
            'model': 'Black Bay 58',
            'category': 'Diver',
            'movement': 'Mechanical - Automatic',
            'caseMaterial': 'Steel',
            'dateComplication': 'No Date',
            'winderDirection': 'Both',
          },
          {
            'confidence': 'low',
            'manufacturer': '',
            'model': 'Invalid',
          },
        ],
        'remainingCredits': 7,
        'costCharged': 1,
        'cacheHit': true,
        'isPro': false,
      });

      expect(response.candidates.length, 1);
      expect(response.candidates.first.manufacturer, 'Tudor');
      expect(response.remainingCredits, 7);
      expect(response.costCharged, 1);
      expect(response.cacheHit, isTrue);
      expect(response.isPro, isFalse);
    });
  });

  group('WristCheckController & AiCreditController config/cost logic', () {
    test('applies AI Remote Config overrides and feature availability', () async {
      final controller = Get.put(WristCheckController());
      expect(controller.isAiWatchSearchAvailable, isFalse);

      await controller.refreshAiSearchConfig(
        enabledOverride: true,
        rewardTierOverride: 'tier1',
        creditsPerAdOverride: 2,
        maxCreditBankOverride: 10,
        textSearchCostOverride: 1,
        imageSearchCostOverride: 2,
      );

      expect(controller.isAiWatchSearchAvailable, isTrue);
      expect(controller.aiRewardTier.value, 'tier1');
      expect(controller.aiCreditsPerAd.value, 2);
      expect(controller.aiMaxCreditBank.value, 10);
      expect(controller.aiTextSearchCost.value, 1);
      expect(controller.aiImageSearchCost.value, 2);

      WristCheckConfig.enableAiWatchSearch = false;
      expect(controller.isAiWatchSearchAvailable, isFalse);
    });

    test('computes search costs, Pro bypass, and 10-credit bank cap', () async {
      final wcController = Get.put(WristCheckController());
      await wcController.refreshAiSearchConfig(
        enabledOverride: true,
        rewardTierOverride: 'standard',
        creditsPerAdOverride: 1,
        maxCreditBankOverride: 10,
        textSearchCostOverride: 1,
        imageSearchCostOverride: 2,
      );

      final creditController = Get.put(AiCreditController());

      // Text search = 1, image with ref = 1, image without ref = 2 (in Tier 3 override)
      expect(
        creditController.getSearchCost(hasImage: false, hasReferenceNumber: false),
        1,
      );
      expect(
        creditController.getSearchCost(hasImage: true, hasReferenceNumber: true),
        1,
      );
      expect(
        creditController.getSearchCost(hasImage: true, hasReferenceNumber: false),
        2,
      );

      // Bank cap at 10
      creditController.applyServerBalance(8);
      expect(creditController.isBankFull, isFalse);
      expect(creditController.canWatchAd, isTrue);

      creditController.applyServerBalance(12);
      expect(creditController.balance.value, 10);
      expect(creditController.isBankFull, isTrue);
      expect(creditController.canWatchAd, isFalse);

      // Pro bypasses ads & costs
      wcController.isAppPro(true);
      expect(creditController.canWatchAd, isFalse);
      expect(
        creditController.getSearchCost(hasImage: true, hasReferenceNumber: false),
        0,
      );
    });
  });
}
