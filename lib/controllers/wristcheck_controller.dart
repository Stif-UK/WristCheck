import 'dart:convert';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:hive_ce/hive.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:wristcheck/api/purchase_api.dart';
import 'package:wristcheck/boxes.dart';
import 'package:wristcheck/config.dart';
import 'package:wristcheck/errors/error_handling.dart';
import 'package:wristcheck/model/enums/calendar_view_enum.dart';
import 'package:wristcheck/model/enums/location.dart';
import 'package:wristcheck/model/enums/navbar_alignment.dart';
import 'package:wristcheck/model/enums/stats_enums/wr_units_enum.dart';
import 'package:wristcheck/model/enums/watch_day_chart_enum.dart';
import 'package:wristcheck/model/enums/watch_day_chart_filter_enum.dart';
import 'package:wristcheck/model/enums/watch_month_chart_enum.dart';
import 'package:wristcheck/model/enums/watch_month_chart_filter_enum.dart';
import 'package:wristcheck/model/enums/watch_year_chart_enum.dart';
import 'package:wristcheck/model/enums/watchbox_ordering.dart';
import 'package:wristcheck/model/enums/watchbox_view.dart';
import 'package:wristcheck/model/ai_recap_config.dart';
import 'package:wristcheck/model/watches.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';
import 'package:wristcheck/ui/widgets/nba_notifications/donation_notification.dart';
import 'package:wristcheck/ui/widgets/nba_notifications/go_pro_notification.dart';
import 'package:wristcheck/ui/widgets/nba_notifications/wrist_recap_notification.dart';
import 'package:wristcheck/ui/widgets/nba_notifications/wrist_rewind_2026_notification.dart';
import 'package:wristcheck/ui/widgets/nba_notifications/wristtrack_global_banner.dart';
import 'package:wristcheck/ui/wrist_recap/animated_recap_preview_page.dart';
import 'package:wristcheck/util/wristcheck_formatter.dart';

class WristCheckController extends GetxController {
  FirebaseRemoteConfig get remoteConfig => FirebaseRemoteConfig.instance;

  //Manage app purchase status
  final isAppPro = (kDebugMode && !WristCheckConfig.acknowledgePurchase)
      ? true.obs
      : WristCheckPreferences.getAppPurchasedStatus()!.obs;
  //Manage Watchbox view order
  final watchboxOrder = WristCheckPreferences.getWatchOrder().obs;
  //Manage Watchbox View Type
  final watchBoxView = WristCheckPreferences.getWatchBoxView().obs;
  //Manage visibility of last worn date, wear count and wear frequency
  final showLastWornDate = WristCheckPreferences.getShowLastWornDatePref().obs;
  final showWearCount = WristCheckPreferences.getShowWearCountPref().obs;
  final showWearFrequency = WristCheckPreferences.getShowWearFrequencyPref().obs;
  final enableShrinkOnScroll = WristCheckPreferences.getEnableShrinkOnScrollPref().obs;
  //Manage locale
  final locale = WristCheckFormatter.getLocaleEnum(WristCheckPreferences.getLocale()!).obs;
  //homepage
  final homePageIndex = WristCheckPreferences.getHomePageIndex().obs;
  //WristRecap notification
  final lastRecapNotificationDismissed = WristCheckPreferences.getLastRecapNotification().obs;
  final showRecapNotification = false.obs;
  //Donation Prompt Notification
  final daysSinceLastDonation = 0.obs;
  final showDonationPrompt = false.obs;
  final donationShowMore = false.obs;
  final lastDonationNotificationDismissed = (WristCheckPreferences.getLastDonationNotificationDismissed()).obs;
  //Go Pro notification
  final showGoProNotification = false.obs;
  final lastGoProNotificationDismissed = (WristCheckPreferences.getLastGoProNotificationDismissed()).obs;
  final goProShowMore = false.obs;
  //Merch Store
  final showMerchStore = false.obs;
  final merchStoreUrl = "".obs;
  //2026 Wrist Rewind
  static const Duration wristRewind2026ActiveDuration = Duration(days: 7);
  final showWristRewind2026 = false.obs;
  final showWristRewind2026Notification = false.obs;

  // Global Banner Notification
  final showGlobalBanner = false.obs;
  final globalBannerId = "".obs;
  final globalBannerTitle = "".obs;
  final globalBannerMessage = "".obs;
  final globalBannerShowMore = false.obs;
  final globalBannerExtendedMessage = "".obs;
  final globalBannerDismissible = true.obs;
  final globalBannerActionUrl = "".obs;
  final globalBannerExpanded = false.obs;
  final globalBannerType = "announcement".obs;
  final Set<String> _loggedGlobalBannerShownKeys = <String>{};

  //Track the currently active notification to display in the header
  final activeNBA = Rxn<Widget>();

  // AI Watch Search Remote Config state
  final enableAiWatchSearch = false.obs;
  final aiRewardTier = 'standard'.obs;
  final aiCreditsPerAd = 1.obs;
  final aiMaxCreditBank = 10.obs;
  final aiTextSearchCost = 1.obs;
  final aiImageSearchCost = 1.obs;

  bool get isAiWatchSearchAvailable =>
      WristCheckConfig.enableAiWatchSearch && enableAiWatchSearch.value;

  // AI WristRecap Insights Remote Config state (parsed from `ai_recap_config` JSON)
  final aiRecapConfig = AiRecapConfig.defaults.obs;

  bool get isAiRecapInsightsAvailable =>
      WristCheckConfig.enableAiRecapInsights && aiRecapConfig.value.enabled;

  bool get isAnyAiFeatureAvailable =>
      isAiWatchSearchAvailable || isAiRecapInsightsAvailable;

  updateHomePageIndex(int index){
    homePageIndex(index);
  }

  //Calling updateAppPurchaseStatus triggers a call to the Purchases package which will update the app status
  //based on whether the user holds the WristCheck Pro entitlement.
  updateAppPurchaseStatus() async {
    bool? isPro = false;
    try {
      print("Trying to check purchase status");
      CustomerInfo customerInfo = await Purchases.getCustomerInfo();
      isPro = customerInfo.entitlements.all["WristCheck Pro"]?.isActive;
      print("Entitlement checked value: $isPro");
    } on PlatformException catch (e) {
      WristCheckErrorHandling.surfacePlatformError(e);
    }
    isAppPro(isPro);
    await WristCheckPreferences.setAppPurchasedStatus(isPro!);
  }

  revertPurchaseStatus() async {
    isAppPro(false);
    await WristCheckPreferences.setAppPurchasedStatus(false);
  }

  //Set the watch order
  updateWatchOrder(WatchOrder boxOrder) async {
    await WristCheckPreferences.setWatchBoxOrder(boxOrder);
    watchboxOrder(boxOrder);
    update(); //Not sure if this line makes a difference...
  }

  /**
   * checkForNotifications runs each of the checkers for homepage notifications
   * setting the boolean values to true if a notification is available.
   */
  checkForNotifications({
    DateTime? nowOverride,
    bool? wristRewindEnabledOverride,
    bool? wristRewindNotificationEnabledOverride,
    List<Watches>? watchesOverride,
  }) async {
    DateTime now = nowOverride ?? DateTime.now();

    if (wristRewindEnabledOverride != null) {
      await refreshWristRewind2026(enabledOverride: wristRewindEnabledOverride);
    }

    // Check 2026 Wrist Rewind banner first: it stays active for 7 days across app sessions
    // (rather than single-day dismissal) until dismissed, followed, or expired.
    if (await checkForWristRewind2026Notification(
      enabledOverride: wristRewindNotificationEnabledOverride,
      nowOverride: now,
      watchesOverride: watchesOverride,
    )) {
      if (activeNBA.value is! WristRewind2026Notification) {
        activeNBA(WristRewind2026Notification());
      }
      return;
    } else if (activeNBA.value is WristRewind2026Notification) {
      activeNBA(const SizedBox.shrink());
    }

    //Only proceed if we haven't already shown a notification today
    DateTime lastShown = WristCheckPreferences.getLastNBADate();

    // Check if it's a new day (ignoring time)
    bool isNewDay = now.year != lastShown.year || now.month != lastShown.month || now.day != lastShown.day;

    if (!isNewDay && activeNBA.value == null) {
      // If it's not a new day and nothing is showing, don't re-trigger
      return;
    }

    // Run underlying checks to populate showRecapNotification, showDonationPrompt, showGoProNotification
    await checkForRecapNotification();
    await checkForDonationNotification(nowOverride: now);
    await checkForGoProNotification();
    await checkForGlobalBannerNotification();

    // If nothing is currently active, and we are allowed to show something new today
    if (activeNBA.value == null && isNewDay) {
      if (showRecapNotification.value) {
        activeNBA(WristRecapNotification());
        await WristCheckPreferences.setLastNBADate(now);
      } else if (!isAppPro.value && showGoProNotification.value) {
        activeNBA(GoProNotification());
        await WristCheckPreferences.setLastNBADate(now);
      } else if (isAppPro.value && showDonationPrompt.value) {
        activeNBA(DonationNotification());
        await WristCheckPreferences.setLastNBADate(now);
      } else if (showGlobalBanner.value) {
        activeNBA(WristtrackGlobalBanner());
        await WristCheckPreferences.setLastNBADate(now);
      }
    }
  }

  checkForDonationNotification({
    DateTime? nowOverride,
    Future<String> Function()? purchaseDateFetcher,
  }) async {
    //If the app is not pro, exit immediately
    if(!isAppPro.value) {
      showDonationPrompt(false);
      return;
    }

    DateTime now = nowOverride ?? DateTime.now();
    //Check greater than 365 days since last donation
    String purchaseDateStr = await (purchaseDateFetcher != null
        ? purchaseDateFetcher()
        : PurchaseApi.getAppPurchaseDate(false));
    DateTime? lastPurchaseDate = DateTime.tryParse(purchaseDateStr);
    if (lastPurchaseDate == null) {
      showDonationPrompt(false);
      return;
    }

    int daysSinceLastPurchase = now.difference(lastPurchaseDate).inDays;
    daysSinceLastDonation(daysSinceLastPurchase);

    bool purchasedOver365 = daysSinceLastPurchase > 365;
    if(purchasedOver365){
      //If yes, check if the last notification dismissed was over 365 days ago
      DateTime lastNotificationDismissed = WristCheckPreferences.getLastDonationNotificationDismissed() ?? DateTime(2020, 1, 1);
      if(now.difference(lastNotificationDismissed).inDays > 365){
        showDonationPrompt(true);
      } else {
        showDonationPrompt(false);
      }
    } else {
      showDonationPrompt(false);
    }
  }

  dismissDonationNotification(DateTime lastDonationNotification) async {
    showDonationPrompt(false);
    lastDonationNotificationDismissed(lastDonationNotification);
    await WristCheckPreferences.setLastDonationNotificationDismissed(lastDonationNotification);
    Future.microtask(() => activeNBA(SizedBox.shrink()));
  }

  checkForRecapNotification() async {
    var showNotification = false;
    //First check if a notification has been dismissed already this month
    final DateTime now = DateTime.now();
    //normalise each to the start of the month
    final DateTime lastNotificationMonth = DateTime(lastRecapNotificationDismissed.value.year, lastRecapNotificationDismissed.value.month, 1);
    final currentMonthStart = DateTime(now.year, now.month, 1);

    // If the given month is before the current month, it's previous or older
    if (lastNotificationMonth.isBefore(currentMonthStart)){
      //If no notification shown this month, then check if there were any wears in the previous month

      final DateTime lastMonth = DateTime(now.year, now.month-1);
      final watchList = Boxes.getAllNonArchivedWatches();

      outerLoop:
      for (var watch in watchList) {
        for (var wearDate in watch.wearList) {
          if (wearDate.month == lastMonth.month && wearDate.year == lastMonth.year) {
            showNotification = true;
            break outerLoop;
          }
        }
      }
    }
    showRecapNotification(showNotification);
  }

  //Set last recap notification
  dismissRecapNotification(DateTime lastRecap) async {
    showRecapNotification(false);
    lastRecapNotificationDismissed(lastRecap);
    await WristCheckPreferences.setLastRecapNotification(lastRecap);
    Future.microtask(() => activeNBA(SizedBox.shrink()));
  }

  checkForGoProNotification() async {
    //This notification relies on wearCount and openCount - both will be unique to the device
    //unless an OS level data transfer has been used, so may not reflect o.g. totals.
    int openCount = WristCheckPreferences.getOpenCount() ?? 0;
    int wearCount = WristCheckPreferences.getWearCount() ?? 0;
    bool isPro = isAppPro.value;

    if(!isPro && openCount > 30 && wearCount > 30 ){
      DateTime lastPromptDismissed = WristCheckPreferences.getLastGoProNotificationDismissed();
      DateTime now = DateTime.now();
      if(now.difference(lastPromptDismissed).inDays > 90) {
        showGoProNotification(true);
      } else {
        showGoProNotification(false);
      }
    } else {
      showGoProNotification(false);
    }
  }

  //Dismiss notification and capture the date
  dismissGoProNotification(DateTime lastPrompt) async {
    showGoProNotification(false);
    lastGoProNotificationDismissed(lastPrompt);
    await WristCheckPreferences.setLastGoProNotificationDismissed(lastPrompt);
    Future.microtask(() => activeNBA(SizedBox.shrink()));
  }


  //Set the watch view
  updateWatchBoxView(WatchBoxView newValue) async {
    await WristCheckPreferences.setWatchBoxView(newValue);
    watchBoxView(newValue);
  }

  //Update visibility of last worn date
  updateShowLastWornDate(bool showDate) async {
    await WristCheckPreferences.setShowLastWornDatePref(showDate);
    showLastWornDate(showDate);
  }

  //Update visibility of wear count
  updateShowWearCount(bool showWears) async {
    await WristCheckPreferences.setShowWearCountPref(showWears);
    showWearCount(showWears);
  }

  //Update visibility of wear frequency
  updateShowWearFrequency(bool showFrequency) async {
    await WristCheckPreferences.setShowWearFrequencyPref(showFrequency);
    showWearFrequency(showFrequency);
  }

  //Update enable shrink-on-scroll animation
  updateEnableShrinkOnScroll(bool enable) async {
    await WristCheckPreferences.setEnableShrinkOnScrollPref(enable);
    enableShrinkOnScroll(enable);
  }

  //Set the locale
  updateLocale(LocationEnum location) async {
    await WristCheckPreferences.setLocale(WristCheckFormatter.getLocaleString(location));
    locale(location);
  }

  //Status of navigation drawer
  final isDrawerOpen = false.obs;

  updateIsDrawerOpen(bool isOpen) {
    isDrawerOpen(isOpen);
  }

  //Track the currently selected calendar date
  final selectedDate = Rxn<DateTime>();

  updateSelectedDate(DateTime? date){
    selectedDate.value = date;
  }

  //Track the current watch selection - this should be instantiated when used, and nulled when not in use.
  final selectedWatch = Rxn<Watches>();

  updateSelectedWatch(Watches? watch){
    selectedWatch.value = watch;
  }

  //Track if a null watch error should show
  final nullWatchMemo = false.obs;

  updateNullWatchMemo(bool nullWatch){
    nullWatchMemo(nullWatch);
  }

  //Determine which calendar tab view should be displayed (Calendar, Timeline, Schedule)
  final selectedCalendarView = CalendarViewEnum.calendar.obs;

  updateSelectedCalendarView(CalendarViewEnum view) {
    selectedCalendarView(view);
    calendarOrService(view == CalendarViewEnum.calendar);
  }

  //Determine if the calendar or service schedule should be displayed
  final calendarOrService = true.obs;

  updateCalendarOrService(bool cal){
    calendarOrService(cal);
    selectedCalendarView(cal ? CalendarViewEnum.calendar : CalendarViewEnum.schedule);
  }

  //Determine if the calendar layout is expanded (unsquashed) or squashed to fit the screen
  final isCalendarExpanded = false.obs;

  toggleCalendarExpanded(){
    isCalendarExpanded(!isCalendarExpanded.value);
  }

  //Track last opened servicing/warranty tab
  final lastServicingTabIndex = 0.obs;

  updateLastServicingTabIndex(int index){
    lastServicingTabIndex(index);
  }

  //Track Month Chart preference & filters
  final monthChartPreference = WristCheckPreferences.getDefaultMonthChartTypeV2().obs;
  final monthChartFilter = WatchMonthChartFilterEnum.all.obs;

  updateMonthChartPreference(WatchMonthChartEnum type) async {
    await WristCheckPreferences.setDefaultMonthChartTypeV2(type);
    monthChartPreference(type);
  }

  updateMonthChartFilter(WatchMonthChartFilterEnum newFilter){
    monthChartFilter(newFilter);
  }

  //Track Day Chart preference & filters
  final dayChartPreference = WristCheckPreferences.getDefaultDayChartTypeV2().obs;
  final dayChartFilter = WatchDayChartFilterEnum.all.obs;

  updateDayChartPreference(WatchDayChartEnum type) async {
    await WristCheckPreferences.setDefaultDayChartTypeV2(type);
    dayChartPreference(type);
  }

  updateDayChartFilter(WatchDayChartFilterEnum newFilter){
    dayChartFilter(newFilter);
  }

  //Track Year Chart preference
  final yearChartPreference = WatchYearChartEnum.bar.obs;

  updateYearChartPreference(WatchYearChartEnum type) {
    yearChartPreference(type);
  }

  //Fields for watch calendar view
  final dateAscenting = true.obs;
  final showDateList = false.obs;

  updateDateAscending(bool asc){
    dateAscenting(asc);
  }

  updateShowCalendar(bool showCal){
    showDateList(showCal);
  }

  //Fields to manage datelist length
final dateListLength = 0.obs;

  updateDateListLength(int length){
    dateListLength(length);
  }

  toggleDonationShowMore(){
    donationShowMore(!donationShowMore.value);
  }

  toggleGoProShowMore(){
    goProShowMore(!goProShowMore.value);
  }

  //First Day of the week preference
final firstDayOfWeek = WristCheckPreferences.getFirstDayOfWeek().obs;

  updateFirstDayOfWeek(int day) async {
    if(day > 0 && day < 8){
      await WristCheckPreferences.setFirstDayofWeek(day);
      firstDayOfWeek(day);
    }
  }

  //Light/Dark theme preference
final lightThemeChoice = WristCheckPreferences.getThemePreference().obs;

  updateLightThemeChoice(ThemeMode theme) async {
    await WristCheckPreferences.setThemePreference(theme);
    lightThemeChoice(theme);
  }

  //WR Unit choice
final waterResistanceUnit = WristCheckPreferences.getWaterResistancePreference().obs;

  updateWaterResistanceUnit(WRUnitsEnum units) async {
    await WristCheckPreferences.setWaterResistancePreference(units);
    waterResistanceUnit(units);
  }

  //Large screen navigation bar alignment
  final navBarAlignment = WristCheckPreferences.getNavBarAlignment().obs;

  updateNavBarAlignment(NavBarAlignment alignment) async {
    await WristCheckPreferences.setNavBarAlignment(alignment);
    navBarAlignment(alignment);
  }

  refreshShowMerchStore() async {
    try {
      bool showMerch = remoteConfig.getBool("show_merch_link");
      String merchUrl = remoteConfig.getString("merch_url");
      showMerchStore(showMerch);
      merchStoreUrl(merchUrl);
    } catch (e) {
      debugPrint('Failed to refresh merch store config: $e');
    }
  }

  Future<void> refreshWristRewind2026({bool? enabledOverride}) async {
    try {
      final bool enabled = enabledOverride ?? remoteConfig.getBool('wrist_rewind_2026');
      showWristRewind2026(enabled);
    } catch (e) {
      debugPrint('Failed to refresh wrist_rewind_2026 config: $e');
      showWristRewind2026(false);
    }
  }

  Future<void> refreshWristRewind2026Notification({bool? enabledOverride}) async {
    try {
      final bool enabled =
          enabledOverride ?? remoteConfig.getBool('wrist_rewind_2026_notification');
      showWristRewind2026Notification(enabled);
    } catch (e) {
      debugPrint('Failed to refresh wrist_rewind_2026_notification config: $e');
      showWristRewind2026Notification(false);
    }
  }

  Future<void> refreshAiSearchConfig({
    bool? enabledOverride,
    String? rewardTierOverride,
    int? creditsPerAdOverride,
    int? maxCreditBankOverride,
    int? textSearchCostOverride,
    int? imageSearchCostOverride,
  }) async {
    try {
      final bool enabled =
          enabledOverride ?? remoteConfig.getBool('enable_ai_watch_search');
      final String tierRaw =
          rewardTierOverride ?? remoteConfig.getString('ai_reward_tier');
      final int creditsPerAdVal =
          creditsPerAdOverride ?? remoteConfig.getInt('ai_credits_per_ad');
      final int maxBankVal =
          maxCreditBankOverride ?? remoteConfig.getInt('ai_max_credit_bank');
      final int textCostVal =
          textSearchCostOverride ?? remoteConfig.getInt('ai_text_search_cost');
      final int imageCostVal =
          imageSearchCostOverride ?? remoteConfig.getInt('ai_image_search_cost');

      enableAiWatchSearch(enabled);
      aiRewardTier(tierRaw == 'tier1' ? 'tier1' : 'standard');
      aiCreditsPerAd(creditsPerAdVal > 0 ? creditsPerAdVal : 1);
      aiMaxCreditBank(maxBankVal > 0 ? maxBankVal : 10);
      aiTextSearchCost(textCostVal > 0 ? textCostVal : 1);
      aiImageSearchCost(imageCostVal > 0 ? imageCostVal : 1);
    } catch (e) {
      debugPrint('Failed to refresh AI search Remote Config: $e');
      enableAiWatchSearch(enabledOverride ?? false);
      aiRewardTier(rewardTierOverride == 'tier1' ? 'tier1' : 'standard');
      aiCreditsPerAd(creditsPerAdOverride != null && creditsPerAdOverride > 0 ? creditsPerAdOverride : 1);
      aiMaxCreditBank(maxCreditBankOverride != null && maxCreditBankOverride > 0 ? maxCreditBankOverride : 10);
      aiTextSearchCost(textSearchCostOverride != null && textSearchCostOverride > 0 ? textSearchCostOverride : 1);
      aiImageSearchCost(imageSearchCostOverride != null && imageSearchCostOverride > 0 ? imageSearchCostOverride : 1);
    }
  }

  Future<void> refreshAiRecapConfig({
    String? jsonOverride,
  }) async {
    try {
      final String rawJson =
          jsonOverride ?? remoteConfig.getString(AiRecapConfig.remoteConfigKey);
      aiRecapConfig(AiRecapConfig.fromJsonString(rawJson));
    } catch (e) {
      debugPrint('Failed to refresh AI recap Remote Config: $e');
      aiRecapConfig(AiRecapConfig.fromJsonString(jsonOverride));
    }
  }

  static int getTrackedWears2026Count({
    List<Watches>? watchesOverride,
  }) {
    if (watchesOverride != null) {
      return AnimatedRecapPreviewPage.countTrackedWearsForYear(
        watchesOverride,
        year: 2026,
      );
    }
    if (!Hive.isBoxOpen('WatchBox')) {
      return 0;
    }
    return AnimatedRecapPreviewPage.countTrackedWearsForYear(
      Boxes.getAllNonArchivedWatches(),
      year: 2026,
    );
  }

  static bool hasEnoughDataForWristRewind2026Notification({
    List<Watches>? watchesOverride,
  }) {
    return AnimatedRecapPreviewPage.hasEnoughDataForRewind(
      getTrackedWears2026Count(watchesOverride: watchesOverride),
    );
  }

  Future<bool> checkForWristRewind2026Notification({
    bool? enabledOverride,
    DateTime? nowOverride,
    List<Watches>? watchesOverride,
  }) async {
    await refreshWristRewind2026Notification(enabledOverride: enabledOverride);

    if (!showWristRewind2026Notification.value) {
      return false;
    }

    if (!hasEnoughDataForWristRewind2026Notification(
      watchesOverride: watchesOverride,
    )) {
      return false;
    }

    if (WristCheckPreferences.getWristRewind2026Dismissed()) {
      return false;
    }

    final DateTime now = nowOverride ?? DateTime.now();
    DateTime? firstShown = WristCheckPreferences.getWristRewind2026FirstShown();
    if (firstShown == null) {
      firstShown = now;
      await WristCheckPreferences.setWristRewind2026FirstShown(firstShown);
    }

    return now.isBefore(firstShown.add(wristRewind2026ActiveDuration));
  }

  Future<void> dismissWristRewind2026Notification() async {
    await WristCheckPreferences.setWristRewind2026Dismissed(true);
    Future.microtask(() => activeNBA(const SizedBox.shrink()));
  }

  WristRewind2026CountdownStatus getWristRewind2026CountdownStatus({
    DateTime? nowOverride,
    List<Watches>? watchesOverride,
  }) {
    final DateTime now = nowOverride ?? DateTime.now();
    final bool enabled = showWristRewind2026Notification.value;
    final int trackedWears2026 = getTrackedWears2026Count(
      watchesOverride: watchesOverride,
    );
    final bool hasEnoughData = AnimatedRecapPreviewPage.hasEnoughDataForRewind(
      trackedWears2026,
    );
    final bool dismissed = WristCheckPreferences.getWristRewind2026Dismissed();
    final DateTime? firstShown = WristCheckPreferences.getWristRewind2026FirstShown();
    final DateTime? expiresAt = firstShown?.add(wristRewind2026ActiveDuration);
    final bool expired = expiresAt != null && !now.isBefore(expiresAt);
    final Duration? rawRemaining = expiresAt?.difference(now);
    final Duration? remaining = rawRemaining == null
        ? null
        : (rawRemaining.isNegative ? Duration.zero : rawRemaining);

    return WristRewind2026CountdownStatus(
      remoteConfigEnabled: enabled,
      trackedWears2026: trackedWears2026,
      hasEnoughData: hasEnoughData,
      firstShown: firstShown,
      expiresAt: expiresAt,
      isDismissed: dismissed,
      remaining: remaining,
      isExpired: expired,
      isActive: enabled && hasEnoughData && !dismissed && firstShown != null && !expired,
    );
  }

  Future<void> resetWristRewind2026Notification({
    bool? enabledOverride,
    DateTime? nowOverride,
    List<Watches>? watchesOverride,
  }) async {
    await WristCheckPreferences.clearWristRewind2026State();
    await checkForNotifications(
      nowOverride: nowOverride,
      wristRewindNotificationEnabledOverride: enabledOverride,
      watchesOverride: watchesOverride,
    );
  }

  checkForGlobalBannerNotification() async {
    // Parse global banner notification from Remote Config
    String bannerJsonStr = '';
    try {
      bannerJsonStr = remoteConfig.getString('global_banner_notice');
      if (bannerJsonStr.isEmpty || bannerJsonStr == '{}') {
        bannerJsonStr = remoteConfig.getString('global_banner_notification');
      }
    } catch (e) {
      debugPrint('Failed to read global banner config: $e');
      showGlobalBanner(false);
      return;
    }

    if (bannerJsonStr.isEmpty || bannerJsonStr == '{}') {
      showGlobalBanner(false);
      return;
    }

    try {
      Map<String, dynamic> data = jsonDecode(bannerJsonStr);
      bool active = data['active'] ?? false;
      if (!active) {
        showGlobalBanner(false);
        return;
      }

      String id = data['id'] ?? '';
      List<String> dismissedIds = WristCheckPreferences.getDismissedBannerIds();
      if (dismissedIds.contains(id)) {
        showGlobalBanner(false);
        return;
      }

      globalBannerId(id);
      globalBannerTitle(data['title'] ?? '');
      globalBannerMessage(data['message'] ?? '');
      globalBannerShowMore(data['showMore'] ?? false);
      globalBannerExtendedMessage(data['extendedMessage'] ?? '');
      globalBannerDismissible(data['dismissible'] ?? true);
      globalBannerActionUrl(data['action_url'] ?? data['actionUrl'] ?? '');
      globalBannerType(data['type'] ?? 'announcement');

      showGlobalBanner(true);
    } catch (e) {
      debugPrint('Failed to parse global banner JSON: $e');
      showGlobalBanner(false);
    }
  }

  dismissGlobalBannerNotification(String id) async {
    showGlobalBanner(false);
    if (id.isNotEmpty) {
      await WristCheckPreferences.addDismissedBannerId(id);
    }
    Future.microtask(() => activeNBA(SizedBox.shrink()));
  }

  toggleGlobalBannerShowMore() {
    globalBannerExpanded(!globalBannerExpanded.value);
  }

  bool markGlobalBannerShownLogged(String key) {
    return _loggedGlobalBannerShownKeys.add(key);
  }

}

class WristRewind2026CountdownStatus {
  const WristRewind2026CountdownStatus({
    required this.remoteConfigEnabled,
    required this.trackedWears2026,
    required this.hasEnoughData,
    required this.firstShown,
    required this.expiresAt,
    required this.isDismissed,
    required this.remaining,
    required this.isExpired,
    required this.isActive,
  });

  final bool remoteConfigEnabled;
  final int trackedWears2026;
  final bool hasEnoughData;
  final DateTime? firstShown;
  final DateTime? expiresAt;
  final bool isDismissed;
  final Duration? remaining;
  final bool isExpired;
  final bool isActive;
}
