import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:wristcheck/boxes.dart';
import 'package:wristcheck/config.dart';
import 'package:wristcheck/controllers/wristcheck_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/adunits.dart';
import 'package:wristcheck/model/watches.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';
import 'package:wristcheck/provider/adstate.dart';
import 'package:wristcheck/ui/more_menu/timeline/timeline_body.dart';
import 'package:wristcheck/ui/watch/watchview.dart';
import 'package:wristcheck/util/ad_widget_helper.dart';

class ServicingWidget extends StatefulWidget {
  ServicingWidget({Key? key}) : super(key: key);
  final wristCheckController = Get.put(WristCheckController());

  static void showHelpDialog(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    Get.defaultDialog(
      title: l.helpTab,
      barrierDismissible: true,
      middleText: l.serviceScheduleHelpText,
    );
  }

  @override
  State<ServicingWidget> createState() => _ServicingWidgetState();
}

class _ServicingWidgetState extends State<ServicingWidget> {
  FirebaseAnalytics? get _analytics =>
      Firebase.apps.isNotEmpty ? FirebaseAnalytics.instance : null;

  final watchBox = Boxes.getWatches();
  BannerAd? banner;
  bool purchaseStatus = WristCheckPreferences.getAppPurchasedStatus() ?? false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!purchaseStatus && banner == null) {
      final adState = Provider.of<AdState>(context);
      adState.initialization.then((status) {
        if (!mounted || banner != null) return;
        setState(() {
          banner = BannerAd(
            adUnitId: WristCheckConfig.prodBuild == false
                ? adState.getTestAds
                : AdUnits.servicePageBannerAdUnitId,
            size: AdSize.banner,
            request: const AdRequest(),
            listener: adState.adListener,
          )..load();
        });
      });
    }
  }

  @override
  void initState() {
    _analytics?.setAnalyticsCollectionEnabled(true);
    _analytics?.logScreenView(screenName: "servicing");
    super.initState();
  }

  @override
  void dispose() {
    banner?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final buttonColor = Theme.of(context).buttonTheme.colorScheme?.primary ??
        Theme.of(context).colorScheme.primary;

    return Scaffold(
      body: Obx(
        () => Column(
          children: [
            widget.wristCheckController.isAppPro.value ||
                    widget.wristCheckController.isDrawerOpen.value
                ? const SizedBox(height: 0)
                : AdWidgetHelper.buildSmallAdSpace(banner, context),
            Expanded(
              child: ValueListenableBuilder<Box<Watches>>(
                valueListenable: watchBox.listenable(),
                builder: (context, box, _) {
                  return TimelineBody(
                    orderAscending: true,
                    showPurchases: false,
                    showSold: false,
                    showServiced: false,
                    showNextService: true,
                    showWarranty: true,
                    showPreOrders: false,
                    onEventTap: (event) {
                      if (event.watch != null) {
                        Get.to(() => WatchView(currentWatch: event.watch));
                      }
                    },
                  );
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Expanded(
                  flex: 3,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8.0, 12.0, 8.0, 25.0),
                    child: Container(
                      decoration: BoxDecoration(
                        color: buttonColor,
                        shape: BoxShape.circle,
                      ),
                      child: IconButton(
                        tooltip: l.helpTab,
                        icon: const FaIcon(
                          FontAwesomeIcons.question,
                          color: Colors.white,
                          size: 20,
                        ),
                        onPressed: () {
                          ServicingWidget.showHelpDialog(context);
                          _analytics?.logEvent(name: "servicing_help_opened");
                        },
                      ),
                    ),
                  ),
                ),
                const Expanded(
                  flex: 4,
                  child: SizedBox(width: 0),
                ),
                Expanded(
                  flex: 3,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8.0, 12.0, 8.0, 25.0),
                    child: Container(
                      decoration: BoxDecoration(
                        color: buttonColor,
                        shape: BoxShape.circle,
                      ),
                      child: IconButton(
                        tooltip: l.calendar,
                        icon: const Icon(
                          Icons.calendar_month_sharp,
                          color: Colors.white,
                        ),
                        onPressed: () {
                          widget.wristCheckController.updateCalendarOrService(true);
                          _analytics?.logEvent(
                            name: "change_cal_view",
                            parameters: {"open_cal": true},
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 100),
          ],
        ),
      ),
    );
  }
}
