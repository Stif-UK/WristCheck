import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:wristcheck/api/keys.dart';
import 'package:wristcheck/controllers/wristcheck_controller.dart';
import 'package:wristcheck/errors/error_handling.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';

class PurchaseApi{
  static final _apiKey = WristCheckKeys.getRevenueCatKey();
  final wristCheckController = Get.put(WristCheckController());

  static Future init() async {
    await Purchases.setLogLevel(LogLevel.debug);
    PurchasesConfiguration configuration = PurchasesConfiguration(_apiKey);
    //App will fail to load if no API key is present in the keys file!!
    await Purchases.configure(configuration);
  }

  static Future<List<Offering>> fetchOffers() async{
    try{
      final offerings = await Purchases.getOfferings().timeout(const Duration(seconds: 5));
      final current = offerings.current;
      return current == null? [] : [current];
    } on PlatformException catch (_) {
      return [];
    } catch (_) {
      return [];
    }
  }

  static Future<bool> purchasePackage(Package package) async {
    try {
      await Purchases.purchase(PurchaseParams.package(package));
      showSuccessDialog();
      return true;
    } catch (e) {
      if(e is PlatformException) {
        WristCheckErrorHandling.handlePurchaseError(e);
      }
      return false;
    }
  }

  static String resolveAppPurchaseDate(CustomerInfo customerInfo, {required bool first}) {
    final parsedDates = <({DateTime date, String raw})>[];

    void addCandidate(String? rawDate) {
      if (rawDate == null || rawDate.isEmpty) return;
      final parsed = DateTime.tryParse(rawDate);
      if (parsed != null) {
        parsedDates.add((date: parsed.toUtc(), raw: rawDate));
      }
    }

    for (final transaction in customerInfo.nonSubscriptionTransactions) {
      addCandidate(transaction.purchaseDate);
    }
    for (final dateStr in customerInfo.allPurchaseDates.values) {
      addCandidate(dateStr);
    }

    if (parsedDates.isEmpty) {
      return "Not Found";
    }

    parsedDates.sort((a, b) => a.date.compareTo(b.date));
    return first ? parsedDates.first.raw : parsedDates.last.raw;
  }

  static Future<String> getAppPurchaseDate(bool first) async {
    String returnString = "Not Found";
    if (WristCheckPreferences.getAppPurchasedStatus() ?? false) {
      try {
        CustomerInfo customerInfo = await Purchases.getCustomerInfo().timeout(const Duration(seconds: 5));
        returnString = resolveAppPurchaseDate(customerInfo, first: first);
      } on PlatformException catch (e) {
        WristCheckErrorHandling.surfacePlatformError(e);
      } catch (_) {}
    }
    return returnString;
  }

  static Future<bool> restorePurchases() async {
    bool? restoreSuccess = false;
    try {
      CustomerInfo customerInfo = await Purchases.restorePurchases().timeout(const Duration(seconds: 5));
      restoreSuccess = customerInfo.entitlements.all["WristCheck Pro"]?.isActive ;
    } on PlatformException catch (e) {
      WristCheckErrorHandling.handlePurchaseError(e);
    } catch (_) {}
    return restoreSuccess ?? false;
  }

  //checkEntitlements should only be called for a user that holds a pro app - its purpose is to validate that the pro sub is still valid
  static checkEntitlements() async {
    bool? entitlementValid = true;

    try {
      print("Getting customer info");
      CustomerInfo customerInfo = await Purchases.getCustomerInfo().timeout(const Duration(seconds: 5));
      print("Checking entitlement is valid");
      entitlementValid = customerInfo.entitlements.all["WristCheck Pro"]?.isActive ;
      print("Status: $entitlementValid");
      WristCheckPreferences.setLastEntitlementCheckDate(DateTime.now());
    } on PlatformException catch (_) {
      //WristCheckErrorHandling.handlePurchaseError(e);
    }
    //If the entitlement check shows the entitlement is not valid, remove pro status
    if(!(entitlementValid ?? true)){
      final wristCheckController = Get.put(WristCheckController());
      wristCheckController.revertPurchaseStatus();

    }
  }

  static Future<String> getAppUserID() async {
    String returnString = "N/A";
    try {
      returnString = await Purchases.appUserID;
    } on PlatformException catch (_) {
      //WristCheckErrorHandling.handlePurchaseError(e);
    }
    return returnString;
  }

  static Future<void> logIn(String appUserID) async {
    try {
      LogInResult logInResult = await Purchases.logIn(appUserID);
      bool isPro = logInResult.customerInfo.entitlements.all["WristCheck Pro"]?.isActive ?? false;

      final wristCheckController = Get.isRegistered<WristCheckController>()
          ? Get.find<WristCheckController>()
          : Get.put(WristCheckController());

      wristCheckController.isAppPro(isPro);
      await WristCheckPreferences.setAppPurchasedStatus(isPro);
    } on PlatformException catch (e) {
      WristCheckErrorHandling.surfacePlatformError(e);
    } catch (e) {
      print('Error logging in to RevenueCat: $e');
    }
  }

  static Future<void> logOut() async {
    try {
      CustomerInfo customerInfo = await Purchases.logOut();
      bool isPro = customerInfo.entitlements.all["WristCheck Pro"]?.isActive ?? false;

      final wristCheckController = Get.isRegistered<WristCheckController>()
          ? Get.find<WristCheckController>()
          : Get.put(WristCheckController());

      wristCheckController.isAppPro(isPro);
      await WristCheckPreferences.setAppPurchasedStatus(isPro);
    } on PlatformException catch (e) {
      if (e.code == '30081' || (e.message?.contains('anonymous') ?? false)) {
        return;
      }
      try {
        var errorCode = PurchasesErrorHelper.getErrorCode(e);
        if (errorCode.name == 'logOutWithAnonymousUserError') {
          return;
        }
      } catch (_) {}
      WristCheckErrorHandling.surfacePlatformError(e);
    } catch (e) {
      print('Error logging out of RevenueCat: $e');
    }
  }

  static showSuccessDialog(){
    Get.defaultDialog(
        title: "Payment Successful",
        middleText: "Thank you for supporting WristCheck!\n"
            "Your contribution helps me to keep the app going and is really appreciated.\n\n"
            "Got any feedback or ideas for improvement? Please leave an app review or drop me an email!"

    );
  }
}