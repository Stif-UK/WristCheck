import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:wristcheck/config.dart';
import 'package:wristcheck/controllers/ai_credit_controller.dart';
import 'package:wristcheck/controllers/wristcheck_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/ui/search/ai_credit_wallet_page.dart';
import 'package:wristcheck/ui/settings/SettingsPage.dart';
import 'package:wristcheck/ui/AboutApp.dart';
import 'package:wristcheck/ui/appdata/datalinks.dart';
import 'package:wristcheck/ui/privacy/privacy_landing.dart';
import 'package:wristcheck/ui/remove_ads.dart';
import 'package:wristcheck/ui/widgets/animations/wt_banner_icon.dart';
import 'package:wristcheck/util/general_helper.dart';

class WatchHomeDrawer extends StatelessWidget {
  WatchHomeDrawer({
    Key? key,
    this.skipWalletBackendInit = false,
  }) : super(key: key);

  final bool skipWalletBackendInit;
  final wristCheckController = Get.put(WristCheckController());

  void _logEvent(String name, [Map<String, Object>? params]) {
    try {
      FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(true);
      FirebaseAnalytics.instance.logEvent(name: name, parameters: params);
    } catch (_) {}
  }

  void _logScreenView() {
    try {
      FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(true);
      FirebaseAnalytics.instance.logScreenView(screenName: "watch_home_drawer");
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final InAppReview inAppReview = InAppReview.instance;
    final aiCreditController = Get.isRegistered<AiCreditController>()
        ? Get.find<AiCreditController>()
        : Get.put(AiCreditController());
    _logScreenView();

    return Drawer(
      child: ListView(
        children:  [
          DrawerHeader(child:
              WristCheckConfig.useAnimations? WTBannerIcon(fallbackIconDimensions: 130,) :
                Container(
                width: 130,
                  height: 130,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    image: DecorationImage(
                        image:  AssetImage('assets/icon/drawerheader.png'),
                        fit: BoxFit.contain
                    ),
                  ),
                )
                    ),

          const Divider(thickness: 2,),
          Obx(() {
            if (wristCheckController.isAppPro.value ||
                !wristCheckController.isAiWatchSearchAvailable) {
              return const SizedBox.shrink();
            }
            final balance = aiCreditController.balance.value;
            final maxBank = aiCreditController.maxBank;
            final isLoading = aiCreditController.isLoadingBalance.value;

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const FaIcon(
                    FontAwesomeIcons.coins,
                    color: Colors.amber,
                    size: 20,
                  ),
                  title: Text(AppLocalizations.of(context)!.aiCreditWalletTitle),
                  subtitle: Text(
                    AppLocalizations.of(context)!.aiCreditBalanceLabel(
                      balance,
                      maxBank,
                    ),
                  ),
                  trailing: isLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.of(context).pop();
                    Get.to(
                      () => AiCreditWalletPage(
                        skipBackendInit: skipWalletBackendInit,
                      ),
                    );
                  },
                ),
                const Divider(thickness: 2),
              ],
            );
          }),
          ListTile(
            trailing: const Icon(Icons.settings),
            title: Text(AppLocalizations.of(context)!.settings),
            onTap: (){
              Get.to(() => SettingsPage());

            },
          ),
          const Divider(thickness: 2,),
          ListTile(
            trailing: const Icon(Icons.data_array),
            title: Text(AppLocalizations.of(context)!.appData),
            onTap: (){
              Get.to(() => DataLinks());
            },
          ),
          const Divider(thickness: 2,),
          ListTile(
            trailing: const Icon(Icons.warning_amber_rounded),
            title: Text(AppLocalizations.of(context)!.privacy),
            onTap: (){
              Get.to(() => PrivacyLanding());
            },
          ),
          const Divider(thickness: 2,),
          ListTile(
              trailing: const Icon(Icons.ad_units_outlined),
            title: wristCheckController.isAppPro.value? Text(AppLocalizations.of(context)!.support):  Text(AppLocalizations.of(context)!.removeAds),
            onTap: (){
              Get.to(() => RemoveAds());
            }
          ),
          const Divider(thickness: 2,),
          ListTile(
            trailing: const Icon(Icons.rate_review_outlined),
              title: Text(AppLocalizations.of(context)!.review),
            onTap: () async {
              _logEvent("manual_app_review");
              inAppReview.openStoreListing(
                  appStoreId: "1642718252"
              );
            },
          ),
          const Divider(thickness: 2,),
          ListTile(
            trailing: const Icon(Icons.info),
            title: Text(AppLocalizations.of(context)!.about),
            onTap: (){
              Get.to(() => AboutApp());
            },
          ),

          const Divider(thickness: 2,),
          ListTile(
            trailing: const FaIcon(FontAwesomeIcons.instagram),
            title: Text(AppLocalizations.of(context)!.follow),
            onTap: () async {
              _logEvent("social_link_clicked", {
                "social_link": "instagram",
              });
              await GeneralHelper.launchInstagram();
            },
          ),
          const Divider(thickness: 2,),
          ListTile(
            trailing: const FaIcon(FontAwesomeIcons.envelope),
            title: Text(AppLocalizations.of(context)!.email),
            onTap: () async {
              _logEvent("email_link_clicked", {
                "feedback_link": "email",
              });
              await GeneralHelper.sendFeedbackEmail();
            },
          ),
          const Divider(thickness: 2,)

        ],

      ),);
  }
}
