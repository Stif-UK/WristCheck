import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:wristcheck/boxes.dart';
import 'package:wristcheck/config.dart';
import 'package:wristcheck/controllers/wristcheck_controller.dart';
import 'package:wristcheck/copy/dialogs.dart';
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
    WristCheckDialogs.getServiceScheduleHelpDialog(context: context);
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
            const SizedBox(height: 100),
          ],
        ),
      ),
    );
  }
}
