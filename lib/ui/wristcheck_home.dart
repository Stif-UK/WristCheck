import 'dart:async';
import 'dart:io';
import 'package:app_tracking_transparency/app_tracking_transparency.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:wristcheck/api/purchase_api.dart';
import 'package:wristcheck/config.dart';
import 'package:wristcheck/controllers/ai_credit_controller.dart';
import 'package:wristcheck/controllers/filter_controller.dart';
import 'package:wristcheck/controllers/wristcheck_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';
import 'package:wristcheck/ui/more_menu/more_menu.dart';
import 'package:wristcheck/ui/settings/SettingsPage.dart';
import 'package:wristcheck/ui/calendar/calendarhome.dart';
import 'package:wristcheck/ui/search/add_watch_option_sheet.dart';
import 'package:wristcheck/ui/search/ai_watch_search_sheet.dart';
import 'package:wristcheck/ui/user/auth_gate.dart';
import 'package:wristcheck/ui/watch/watchview.dart';
import 'package:wristcheck/ui/watchbox.dart';
import 'package:wristcheck/ui/StatsWidget.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wristcheck/boxes.dart';
import 'package:wristcheck/ui/watch_home_drawer.dart';
import 'package:wristcheck/ui/time/time_setting.dart';
import 'package:wristcheck/ui/widgets/wrist_track_bottom_nav_bar.dart';
import 'package:wristcheck/controllers/sync_controller.dart';
import 'package:wristcheck/services/ai_watch_lookup_service.dart';
import 'package:wristcheck/sync/sync_service.dart';
import 'package:wristcheck/ui/widgets/first_sync_dialog.dart';
import 'package:wristcheck/ui/widgets/sync_status_banner.dart';
import 'package:wristcheck/util/images_util.dart';
import 'package:wristcheck/util/startup_checks_util.dart';

class WristCheckHome extends StatefulWidget{
  final wristCheckController = Get.find<WristCheckController>();
  final filterController = Get.find<FilterController>();

  @visibleForTesting
  static Future<void> openAddWatchFlow({
    required BuildContext context,
    required bool isAiAvailable,
    Future<bool> Function()? connectivityChecker,
    VoidCallback? onOpenManual,
    Future<void> Function(String name)? logEvent,
    Future<AddWatchMethod?> Function()? pickMethod,
    Future<void> Function(AddWatchMethod method)? openAiMethod,
  }) async {
    final log = logEvent ??
        (name) async {
          try {
            await FirebaseAnalytics.instance.logEvent(name: name);
          } catch (_) {}
        };
    final openManual = onOpenManual ?? () => Get.to(() => WatchView());

    await log("add_watch_fab_pressed");
    if (!isAiAvailable) {
      openManual();
      return;
    }

    final checkOnline =
        connectivityChecker ?? AiWatchLookupService.hasNetworkConnection;
    final isOnline = await checkOnline();
    if (!context.mounted) return;

    if (!isOnline) {
      await log("ai_search_offline_fallback");
      final l10n = AppLocalizations.of(context)!;
      openManual();
      Get.snackbar(
        l10n.aiOfflineManualFallbackTitle,
        l10n.aiOfflineManualFallbackMessage,
        icon: const Icon(Icons.wifi_off),
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 4),
      );
      return;
    }

    final method = await (pickMethod != null
        ? pickMethod()
        : showModalBottomSheet<AddWatchMethod>(
            context: context,
            isScrollControlled: true,
            builder: (_) => const AddWatchOptionSheet(),
          ));
    if (!context.mounted || method == null) return;

    if (method == AddWatchMethod.manual) {
      openManual();
      return;
    }

    if (openAiMethod != null) {
      await openAiMethod(method);
      return;
    }

    switch (method) {
      case AddWatchMethod.manual:
        openManual();
        break;
      case AddWatchMethod.aiPhoto:
        final source = await ImagesUtil.imageSourcePopUp(context);
        if (source == null || !context.mounted) return;
        final pickedImage = await ImagesUtil.pickImage(source: source);
        if (pickedImage == null || !context.mounted) return;
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          builder: (_) => AiWatchSearchSheet(
            initialImage: pickedImage,
            initialEntry: 'photo',
          ),
        );
        break;
      case AddWatchMethod.aiText:
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          builder: (_) => const AiWatchSearchSheet(
            initialEntry: 'make_model',
            focusMakeField: true,
          ),
        );
        break;
    }
  }

  @override
  _WristCheckHomeState createState() => _WristCheckHomeState();
}

class _WristCheckHomeState extends State<WristCheckHome> {

  final FirebaseAnalytics analytics = FirebaseAnalytics.instance;
  bool _isOpeningAddWatch = false;
  Worker? _firstSyncAlertWorker;

  //int _currentIndex = 0;
  final List<Widget> _children =[
    Watchbox(),
    StatsWidget(),
    CalendarHome(),
    TimeSetting(),
    MoreMenu(),
  ];



  @override
  void initState() {
    analytics.setAnalyticsCollectionEnabled(true);
    super.initState();
    //Check for a version update and show a dialog if a new version has been released
    //Ensures the UI is ready before showing dialogs/bottomsheets
    WidgetsBinding.instance.addPostFrameCallback((_) {
      StartupChecksUtil.runStartupChecks(context);
      if (mounted) {
        FirstSyncDialogHelper.maybeShowFirstSyncDialog(context);
        _refreshAiWalletBalanceInBackground();
      }
    });

    if (Get.isRegistered<SyncController>()) {
      _firstSyncAlertWorker = ever<bool>(
        SyncController.to.shouldShowFirstSyncAlert,
        (bool shouldShow) {
          if (shouldShow && mounted && ModalRoute.of(context)?.isCurrent == true) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                FirstSyncDialogHelper.maybeShowFirstSyncDialog(context);
              }
            });
          }
        },
      );
    }

    //If app is pro, check entitlement is still valid - check once per week
    if(WristCheckPreferences.getAppPurchasedStatus() == true){
      final lastChecked = WristCheckPreferences.getLastEntitlementCheckDate();
      if(lastChecked == null){
        PurchaseApi.checkEntitlements();
      } else {
        final date2 = DateTime.now();
        final difference = date2.difference(lastChecked).inDays;
        if(difference > 6){
          PurchaseApi.checkEntitlements();
        }
      }

    }
    //Check for notifications on start
    widget.wristCheckController.checkForNotifications();
  }



  @override
  Widget build(BuildContext context) {
    analytics.logScreenView(screenName: "watchbox_home");
    //If platform is iOS, request tracking permission for ads
    if(Platform.isIOS) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        AppTrackingTransparency.requestTrackingAuthorization();
      });
    }

    final bool showRightRail = WristTrackBottomNavBar.isRightCutoutPortraitDevice(context);
    final List<BottomNavigationBarItem> navItems = [
      BottomNavigationBarItem(
        icon: const Icon(Icons.watch),
        label: AppLocalizations.of(context)!.collection,
      ),
      BottomNavigationBarItem(
        icon: const Icon(Icons.bar_chart),
        label: AppLocalizations.of(context)!.stats,
      ),
      BottomNavigationBarItem(
        icon: const Icon(Icons.calendar_month_sharp),
        label: AppLocalizations.of(context)!.calendar,
      ),
      BottomNavigationBarItem(
        icon: const FaIcon(FontAwesomeIcons.clock),
        label: AppLocalizations.of(context)!.time,
      ),
      BottomNavigationBarItem(
        icon: const FaIcon(FontAwesomeIcons.chevronRight),
        label: AppLocalizations.of(context)!.more,
      ),
    ];

    Future<void> onAddWatchFabPressed() async {
      if (_isOpeningAddWatch) return;
      _isOpeningAddWatch = true;
      try {
        await WristCheckHome.openAddWatchFlow(
          context: context,
          isAiAvailable: widget.wristCheckController.isAiWatchSearchAvailable,
          logEvent: (name) => analytics.logEvent(name: name),
        );
      } finally {
        _isOpeningAddWatch = false;
      }
    }

    Widget buildAddWatchFab() {
      return FloatingActionButton(
        child: const Icon(Icons.add_rounded),
        backgroundColor: Colors.red,
        onPressed: onAddWatchFabPressed,
      );
    }

    final Widget pageContent = Column(
      children: [
        const SyncStatusBanner(),
        //Only show static NBA here when not on collection screen (handled in Watchbox) and not on clock screen
        Obx(() => widget.wristCheckController.homePageIndex.value != 0 &&
                widget.wristCheckController.homePageIndex.value != 3
            ? (widget.wristCheckController.activeNBA.value ?? const SizedBox.shrink())
            : const SizedBox.shrink()),
        Expanded(child: Obx(() => _children[widget.wristCheckController.homePageIndex.value])),
      ],
    );

    return Scaffold(
      extendBody: !showRightRail,
      appBar: AppBar(
        title: Obx(() => getHeaderText()),
        actions: [
          // Global Sync Indicator
          Obx(() {
            final currentUser = Supabase.instance.client.auth.currentUser;
            final isLoggedIn = currentUser != null && !currentUser.isAnonymous;
            final isSyncing = SyncController.to.status.value == SyncStatusState.inProgress;
            final isFailure = SyncController.to.status.value == SyncStatusState.syncFailure;
            final anyDirty = Boxes.getWatches().values.any((w) => w.isDirty == true);

            IconData iconData;
            Color iconColor;
            String tooltip;

            if (!isLoggedIn) {
              iconData = Icons.cloud_off;
              iconColor = Colors.grey;
              tooltip = "Not signed in";
            } else if (isSyncing) {
              iconData = Icons.cloud_sync;
              iconColor = Colors.blue;
              tooltip = "Syncing...";
            } else if (isFailure) {
              iconData = Icons.cloud_off;
              iconColor = Colors.red;
              tooltip = "Sync failed";
            } else if (anyDirty) {
              iconData = Icons.cloud_upload;
              iconColor = Colors.orange;
              tooltip = "Unsynced changes";
            } else {
              iconData = Icons.cloud_done;
              iconColor = Colors.green;
              tooltip = "Up to date";
            }

            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0),
              child: Tooltip(
                message: tooltip,
                child: IconButton(
                  icon: Icon(iconData, color: iconColor),
                  onPressed: isLoggedIn && !isSyncing
                      ? () => SyncService.syncData(manualSync: true)
                      : null,
                ),
              ),
            );
          }),
          WristCheckConfig.enableLoginScreen? Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Theme.of(context).textTheme.headlineSmall!.color!, width: 1),
              ),
              child: Obx(() {
                final avatar = SyncController.to.userAvatarFile.value;
                final rev = SyncController.to.avatarRevision.value;
                return IconButton(
                  iconSize: avatar != null ? 36 : 20,
                  padding: avatar != null ? EdgeInsets.zero : const EdgeInsets.all(8.0),
                  icon: avatar != null 
                      ? CircleAvatar(
                          key: ValueKey('${avatar.path}_$rev'),
                          backgroundImage: FileImage(avatar),
                          backgroundColor: Colors.transparent,
                        )
                      : const FaIcon(FontAwesomeIcons.user),
                  onPressed: () async {
                    await Get.to(()=> const AuthGate());
                    SyncController.to.loadUserAvatar();
                  },
                );
              }),
            ),
          ):
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: (){Get.to(() => SettingsPage());},
          ),
          const SizedBox(width: 10,)
        ],
        leading: Builder(
          builder: (BuildContext context) {
            return IconButton(
          icon: const Icon(Icons.menu,
          size: 28,),
          onPressed: () { Scaffold.of(context).openDrawer(); },
          tooltip: MaterialLocalizations.of(context).openAppDrawerTooltip,
        );
        }),

      ),


      body: showRightRail
          ? WristTrackRightRailBody(
              rightRail: Obx(() => WristTrackRightNavRail(
                currentIndex: widget.wristCheckController.homePageIndex.value,
                onTap: _onTabTapped,
                items: navItems,
              )),
              floatingActionButton: Obx(() => widget.wristCheckController.homePageIndex.value == 0
                  ? buildAddWatchFab()
                  : const SizedBox.shrink()),
              child: pageContent,
            )
          : SafeArea(
              top: false,
              bottom: false,
              child: pageContent,
            ),
      drawer: WatchHomeDrawer(),
      onDrawerChanged: (isOpen){
        widget.wristCheckController.updateIsDrawerOpen(isOpen);
        if (isOpen) {
          _refreshAiWalletBalanceInBackground();
        }
      },

      //hide FAB except on collection screen
      floatingActionButton: showRightRail
          ? null
          : Obx(() => Container(
              child: widget.wristCheckController.homePageIndex.value == 0
                  ? buildAddWatchFab()
                  : null,
            )),

      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,

      bottomNavigationBar: showRightRail
          ? null
          : Obx(() => WristTrackBottomNavBar(
              currentIndex: widget.wristCheckController.homePageIndex.value,
              onTap: _onTabTapped,
              navBarAlignment: widget.wristCheckController.navBarAlignment.value,
              items: navItems,
            )),
    );

  }


  @override
  void dispose() {
    _firstSyncAlertWorker?.dispose();
    super.dispose();
  }

  void _refreshAiWalletBalanceInBackground() {
    if (widget.wristCheckController.isAppPro.value ||
        !widget.wristCheckController.isAiWatchSearchAvailable) {
      return;
    }
    final aiCreditController = Get.isRegistered<AiCreditController>()
        ? Get.find<AiCreditController>()
        : Get.put(AiCreditController());
    unawaited(aiCreditController.refreshBalance(createAnonymousIfMissing: false));
  }

  void onSettingsPressed() {
  }

  void _onTabTapped(int index) {
      analytics.logEvent(name: "homepage_bottom_nav",
      parameters: {
        "page_name" : _children[index].toString(),
        "page_index": index
      });
      widget.wristCheckController.updateHomePageIndex(index);

  }

  getHeaderText(){
    TextStyle style = TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.bold);//Theme.of(context).textTheme.headlineSmall!;
    return widget.wristCheckController.isAppPro.value? Text("WristTrack Pro", style: style,) : Text("WristTrack", style: style,);
  }

}

