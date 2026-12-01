import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wristcheck/api/purchase_api.dart';
import 'package:wristcheck/controllers/wristcheck_controller.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';

CustomerInfo _buildCustomerInfo({
  Map<String, String?> allPurchaseDates = const {},
  List<StoreTransaction> nonSubscriptionTransactions = const [],
}) {
  return CustomerInfo(
    const EntitlementInfos({}, {}),
    allPurchaseDates,
    const [],
    allPurchaseDates.keys.toList(),
    nonSubscriptionTransactions,
    '2023-05-01T10:00:00Z',
    'test_user',
    const {},
    '2026-12-01T10:00:00Z',
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
  });

  setUp(() async {
    Get.reset();
    SharedPreferences.setMockInitialValues({
      'appPurchased': true,
      'locale': 'en_US',
    });
    await WristCheckPreferences.init();
  });

  group('PurchaseApi.resolveAppPurchaseDate', () {
    test('returns latest chronological date even when older SKU is first in allPurchaseDates', () {
      final info = _buildCustomerInfo(
        allPurchaseDates: {
          'donation_tier_1': '2023-06-15T12:00:00Z',
          'donation_tier_2': '2026-11-24T12:00:00Z',
        },
        nonSubscriptionTransactions: const [
          StoreTransaction('tx_1', 'donation_tier_1', '2023-06-15T12:00:00Z'),
          StoreTransaction('tx_2', 'donation_tier_2', '2026-11-24T12:00:00Z'),
        ],
      );

      expect(PurchaseApi.resolveAppPurchaseDate(info, first: false), '2026-11-24T12:00:00Z');
      expect(PurchaseApi.resolveAppPurchaseDate(info, first: true), '2023-06-15T12:00:00Z');
    });

    test('returns latest date when multiple donations use the same SKU', () {
      final info = _buildCustomerInfo(
        allPurchaseDates: {
          'donation_tier_1': '2023-06-15T12:00:00Z',
        },
        nonSubscriptionTransactions: const [
          StoreTransaction('tx_1', 'donation_tier_1', '2023-06-15T12:00:00Z'),
          StoreTransaction('tx_2', 'donation_tier_1', '2026-11-24T12:00:00Z'),
        ],
      );

      expect(PurchaseApi.resolveAppPurchaseDate(info, first: false), '2026-11-24T12:00:00Z');
      expect(PurchaseApi.resolveAppPurchaseDate(info, first: true), '2023-06-15T12:00:00Z');
    });

    test('handles unsorted transactions and null/invalid entries safely', () {
      final info = _buildCustomerInfo(
        allPurchaseDates: {
          'broken_sku': null,
          'newest_sku': '2026-11-24T12:00:00Z',
          'oldest_sku': '2023-01-10T08:00:00Z',
        },
        nonSubscriptionTransactions: const [
          StoreTransaction('tx_2', 'mid_sku', '2024-08-01T09:00:00Z'),
          StoreTransaction('tx_bad', 'bad_sku', 'not-a-date'),
        ],
      );

      expect(PurchaseApi.resolveAppPurchaseDate(info, first: false), '2026-11-24T12:00:00Z');
      expect(PurchaseApi.resolveAppPurchaseDate(info, first: true), '2023-01-10T08:00:00Z');
    });

    test('returns Not Found when no valid dates exist', () {
      final info = _buildCustomerInfo(
        allPurchaseDates: {'donation_tier_1': null},
      );

      expect(PurchaseApi.resolveAppPurchaseDate(info, first: false), 'Not Found');
      expect(PurchaseApi.resolveAppPurchaseDate(info, first: true), 'Not Found');
    });
  });

  group('WristCheckController.checkForDonationNotification', () {
    test('does not show donation prompt when latest donation was last week', () async {
      final controller = Get.put(WristCheckController());
      controller.isAppPro(true);

      await controller.checkForDonationNotification(
        nowOverride: DateTime.utc(2026, 12, 1, 10, 0),
        purchaseDateFetcher: () async => '2026-11-24T10:00:00Z',
      );

      expect(controller.daysSinceLastDonation.value, 7);
      expect(controller.showDonationPrompt.value, isFalse);
    });

    test('shows donation prompt when latest donation was over 365 days ago and not recently dismissed', () async {
      final controller = Get.put(WristCheckController());
      controller.isAppPro(true);

      await controller.checkForDonationNotification(
        nowOverride: DateTime.utc(2026, 12, 1, 10, 0),
        purchaseDateFetcher: () async => '2023-06-15T10:00:00Z',
      );

      expect(controller.daysSinceLastDonation.value, greaterThan(1000));
      expect(controller.showDonationPrompt.value, isTrue);
    });

    test('handles Not Found or invalid date strings without throwing', () async {
      final controller = Get.put(WristCheckController());
      controller.isAppPro(true);

      await controller.checkForDonationNotification(
        nowOverride: DateTime.utc(2026, 12, 1, 10, 0),
        purchaseDateFetcher: () async => 'Not Found',
      );
      expect(controller.showDonationPrompt.value, isFalse);

      await controller.checkForDonationNotification(
        nowOverride: DateTime.utc(2026, 12, 1, 10, 0),
        purchaseDateFetcher: () async => 'null',
      );
      expect(controller.showDonationPrompt.value, isFalse);
    });
  });
}
