import 'dart:convert';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:rive/rive.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wristcheck/api/keys.dart';
import 'package:wristcheck/controllers/filter_controller.dart';
import 'package:wristcheck/controllers/language_controller.dart';
import 'package:wristcheck/controllers/wristcheck_controller.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:wristcheck/model/ai_recap_config.dart';
import 'package:wristcheck/model/measurement.dart';
import 'package:wristcheck/model/wristtrack_timezone.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';
import 'package:wristcheck/privacy/biometric_lock_wrapper.dart';
import 'package:wristcheck/privacy/initialise_screen.dart';
import 'package:wristcheck/provider/adstate.dart';
import 'package:wristcheck/ui/appdata/data_completeness.dart';
import 'package:wristcheck/ui/appdata/datalinks.dart';
import 'package:wristcheck/ui/calendar/calendarhome.dart';
import 'package:wristcheck/ui/collection_stats.dart';
import 'package:wristcheck/ui/developer/developer_stats.dart';
import 'package:wristcheck/ui/onboarding.dart';
import 'package:wristcheck/ui/remove_ads.dart';
import 'package:wristcheck/ui/settings/SettingsPage.dart';
import 'package:wristcheck/ui/uploads/uploads_landing.dart';
import 'package:wristcheck/ui/user/otp_page.dart';
import 'package:wristcheck/ui/watchbox.dart';
import 'package:wristcheck/ui/wristcheck_home.dart';
import 'package:get/get.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:wristcheck/model/watches.dart';
import 'package:provider/provider.dart';
import 'package:wristcheck/provider/db_provider.dart';
import 'package:wristcheck/api/purchase_api.dart';
import 'package:json_theme/json_theme.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:wristcheck/util/cloud_migration_util.dart';
import 'package:wristcheck/util/accuracy_migration_util.dart';
import 'package:wristcheck/sync/sync_manager.dart';
import 'package:wristcheck/controllers/sync_controller.dart';
import 'firebase_options.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'l10n/app_localizations.dart';
import 'package:syncfusion_localizations/syncfusion_localizations.dart';
import 'package:wristcheck/util/images_util.dart';



Future main() async{
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Start independent async tasks concurrently to improve startup speed
  final firebaseFuture = Firebase.apps.isEmpty ? Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  ).timeout(const Duration(seconds: 10)).catchError((e) {
    debugPrint('Firebase initialization failed: $e');
    return Firebase.app();
  }) : Future.value(Firebase.app());

  final supabaseFuture = Supabase.initialize(
    url: WristCheckKeys.getSupabaseUrl(),
    publishableKey: WristCheckKeys.getSupabaseAnonKey(),
  ).timeout(const Duration(seconds: 10)).catchError((e) {
    debugPrint('Supabase initialization failed: $e');
    return Supabase.instance;
  });

  final revenueCatFuture = PurchaseApi.init().timeout(const Duration(seconds: 10)).catchError((e) {
    debugPrint('RevenueCat initialization failed: $e');
    return null;
  });

  final riveFuture = RiveNative.init().then<void>((_) {}).catchError((e) {
    debugPrint('Could not initialize RiveNative: $e');
  });

  final prefsFuture = WristCheckPreferences.init();
  final hiveInitFuture = Hive.initFlutter();
  final tzInitFuture = Future.microtask(() => tz.initializeTimeZones());
  final imagesUtilFuture = ImagesUtil.init();

  final themeDarkFuture = rootBundle.loadString('assets/theme/wc_theme_dark.json');
  final themeLightFuture = rootBundle.loadString('assets/theme/wc_theme_light.json');

  // Ads initialization (non-blocking for UI if we just pass the future)
  final initFuture = MobileAds.instance.initialize();
  final adState = AdState(initFuture);

  // 2. Await the first batch of core futures
  await Future.wait([
    firebaseFuture,
    supabaseFuture,
    revenueCatFuture,
    riveFuture,
    prefsFuture,
    hiveInitFuture,
    tzInitFuture,
    imagesUtilFuture,
  ]);

  // 3. Initialize Firebase dependents (Analytics, Crashlytics, RemoteConfig)
  try {
    final analytics = FirebaseAnalytics.instance;
    if (kDebugMode) {
      analytics.setUserProperty(name: 'app_environment', value: 'dev');
    } else {
      analytics.setUserProperty(name: 'app_environment', value: 'prod');
    }

    FlutterError.onError = (errorDetails) {
      FirebaseCrashlytics.instance.recordFlutterFatalError(errorDetails);
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };

    final remoteConfig = FirebaseRemoteConfig.instance;
    await remoteConfig.setConfigSettings(RemoteConfigSettings(
      fetchTimeout: const Duration(seconds: 10),
      minimumFetchInterval: const Duration(hours: 1),
    ));
    await remoteConfig.setDefaults(const {
      "show_merch_link": "true",
      "merch_url": "https://merch.wristtrack.app/",
      'global_banner_notice': '{}',
      'wrist_rewind_2026': false,
      'wrist_rewind_2026_notification': false,
      'enable_ai_watch_search': false,
      'ai_reward_tier': 'standard',
      'ai_credits_per_ad': 1,
      'ai_max_credit_bank': 10,
      'ai_text_search_cost': 1,
      'ai_image_search_cost': 1,
      AiRecapConfig.remoteConfigKey: AiRecapConfig.defaultJsonString,
    });
    
    await remoteConfig.fetchAndActivate().timeout(const Duration(seconds: 5));

    remoteConfig.onConfigUpdated.listen((event) async {
      await remoteConfig.activate();
      if (Get.isRegistered<WristCheckController>()) {
        final controller = Get.find<WristCheckController>();
        if (event.updatedKeys.contains('wrist_rewind_2026')) {
          await controller.refreshWristRewind2026();
        }
        if (event.updatedKeys.contains('wrist_rewind_2026_notification')) {
          await controller.checkForNotifications();
        }
        if (event.updatedKeys.contains('global_banner_notice')) {
          await controller.checkForGlobalBannerNotification();
        }
        if (event.updatedKeys.any((k) =>
            k == 'enable_ai_watch_search' || k.startsWith('ai_'))) {
          await controller.refreshAiSearchConfig();
          await controller.refreshAiRecapConfig();
        }
      }
    });
  } catch (e) {
    debugPrint('Firebase/RemoteConfig dependents failed: $e');
  }

  // 4. Await Theme JSONs and Parse
  final themeStrDark = await themeDarkFuture;
  final themeJsonDark = jsonDecode(themeStrDark);
  final themeDark = ThemeDecoder.decodeThemeData(themeJsonDark)!.copyWith(
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
  );

  final themeStrLight = await themeLightFuture;
  final themeJsonLight = jsonDecode(themeStrLight);
  final themeLight = ThemeDecoder.decodeThemeData(themeJsonLight)!.copyWith(
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      iconTheme: IconThemeData(color: Colors.black54),
      actionsIconTheme: IconThemeData(color: Colors.black54),
      titleTextStyle: TextStyle(
        color: Colors.black54,
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  // 5. Open Hive Boxes Concurrently
  Hive.registerAdapter(WatchesAdapter());
  Hive.registerAdapter(MeasurementAdapter());
  Hive.registerAdapter(WristTrackTimezoneAdapter());

  await Future.wait([
    Hive.openBox<Watches>("WatchBox"),
    Hive.openBox<Measurement>("AccuracyBox"),
    Hive.openBox<WristTrackTimezone>("wristtrack_timezones"),
    Hive.openBox<String>("AiRecapInsightsBox"),
  ]);

  // Run migrations
  CloudMigrationUtil.migrateExistingWatches();
  AccuracyMigrationUtil.migrateExistingMeasurements();

  // Initialize Supabase Sync Manager
  SyncManager.init();
  Get.put(SyncController());

  //Get SharedPreferences for watches and set opencount
  await WristCheckPreferences.init().then((_) => _updateOpenCount());
  //if this is the first time the app has opened, then set reference date
  if(WristCheckPreferences.getReferenceDate() == null || WristCheckPreferences.getOpenCount() == 1){
    WristCheckPreferences.setReferenceDate(DateTime.now());
  }
  //Ensure app purchase status is instantiated in preferences
  if(WristCheckPreferences.getAppPurchasedStatus() == null){
    WristCheckPreferences.setAppPurchasedStatus(false);
  }

  //Check if a locale has been set in preferences, if not default to US
  if(WristCheckPreferences.getLocale() == null){
    WristCheckPreferences.setLocale("en_US");
  }

  //Check if user has seen the first use demo
  final hasSeenDemo = WristCheckPreferences.getHasSeenDemo() ?? false;

  //Get Controllers
  final wristCheckController = Get.put(WristCheckController());
  await wristCheckController.refreshAiSearchConfig();
  await wristCheckController.refreshAiRecapConfig();
  final langController = Get.put(LanguageController());
  final filterController = Get.put(FilterController());


  initializeDateFormatting().then((_)=>
  runApp(

      MultiProvider(
        providers: [ChangeNotifierProvider<DatabaseProvider>(
            create: (_) => DatabaseProvider(),
        ),
          Provider.value(value: adState)


        ],
            child: Obx(()=> GetMaterialApp(
                debugShowCheckedModeBanner: false,
              title: 'WristCheck',
              builder: (context, child) => BiometricLockWrapper(child: child ?? const SizedBox()),

                        theme: themeLight ,
                        darkTheme: themeDark,
                        themeMode: wristCheckController.lightThemeChoice.value,
              locale: langController.language.value,
              localizationsDelegates: [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
                SfGlobalLocalizations.delegate
              ],
              supportedLocales: [
                Locale('en'),// English
                Locale('fr'),// French
                Locale('es'),// Spanish
                Locale('de'),// German
                Locale('ru'),// Russian
                Locale('cs'),// Czech
                Locale('it'),// Italian
                Locale('pt', 'BR'),// Brazilian Portuguese
                Locale('pl'),// Polish
              ],
              //Define deep links
              initialRoute: '/',
              getPages: [
                GetPage(name: '/', page: () => hasSeenDemo ? InitialiseScreen(targetWidget: WristCheckHome()) : const WristCheckOnboarding()),
                GetPage(name: '/settings', page: () => SettingsPage()),
                GetPage(name: '/remove-ads', page: () => RemoveAds()),
                GetPage(name: '/watchbox', page: () => Watchbox()),
                GetPage(name: '/calendar', page: () => CalendarHome()),
                GetPage(name: '/developer-stats', page: () => DeveloperStats()),
                GetPage(name: '/datacompleteness', page: () => DataCompleteness()),
                GetPage(name: '/appdata', page: () => DataLinks()),
                GetPage(name: '/uploads', page: () => UploadsLanding()),
                GetPage(name: '/collectionstats', page: () => CollectionStats()),
                GetPage(name: '/otp-demo', page: () => const OtpPage(email: 'test@example.com', onCancel: _dummyPop)),
              ],
              unknownRoute: GetPage(
                name: '/not-found',
                page: () => Scaffold(
                  appBar: AppBar(
                    title: const Text('Page Not Found'),
                  ),
                  body: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.error_outline, size: 64, color: Colors.grey),
                          const SizedBox(height: 16),
                          const Text(
                            'Oops! The requested route could not be found.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 24),
                          ElevatedButton(
                            onPressed: () => Get.offAll(() => InitialiseScreen(targetWidget: WristCheckHome())),
                            child: const Text('Return Home'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
                      ),
            )),
      ));


  //Make the app full-screen
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
  ));
}

void _dummyPop() {}

void _updateOpenCount(){
  int? currentCount = WristCheckPreferences.getOpenCount();
  currentCount == null? WristCheckPreferences.setOpenCount(1) : WristCheckPreferences.setOpenCount(currentCount+1);
}