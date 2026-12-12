import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_cs.dart';
import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_it.dart';
import 'app_localizations_pl.dart';
import 'app_localizations_pt.dart';
import 'app_localizations_ru.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('cs'),
    Locale('de'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('it'),
    Locale('pl'),
    Locale('pt'),
    Locale('pt', 'BR'),
    Locale('ru'),
  ];

  /// Watch box label
  ///
  /// In en, this message translates to:
  /// **'Watch Box'**
  String get watchBox;

  /// No description provided for @favouriteWatches.
  ///
  /// In en, this message translates to:
  /// **'Favourite Watches'**
  String get favouriteWatches;

  /// No description provided for @wishlist.
  ///
  /// In en, this message translates to:
  /// **'Wishlist'**
  String get wishlist;

  /// No description provided for @preOrders.
  ///
  /// In en, this message translates to:
  /// **'Pre-Orders'**
  String get preOrders;

  /// No description provided for @retiredWatches.
  ///
  /// In en, this message translates to:
  /// **'Retired Watches'**
  String get retiredWatches;

  /// No description provided for @onLoanWatches.
  ///
  /// In en, this message translates to:
  /// **'On Loan Watches'**
  String get onLoanWatches;

  /// No description provided for @randomWatch.
  ///
  /// In en, this message translates to:
  /// **'Random Watch'**
  String get randomWatch;

  /// No description provided for @statusInCollection.
  ///
  /// In en, this message translates to:
  /// **'In Collection'**
  String get statusInCollection;

  /// No description provided for @statusSold.
  ///
  /// In en, this message translates to:
  /// **'Sold'**
  String get statusSold;

  /// No description provided for @statusWishlist.
  ///
  /// In en, this message translates to:
  /// **'Wishlist'**
  String get statusWishlist;

  /// No description provided for @statusPreOrder.
  ///
  /// In en, this message translates to:
  /// **'Pre-Order'**
  String get statusPreOrder;

  /// No description provided for @statusRetired.
  ///
  /// In en, this message translates to:
  /// **'Retired'**
  String get statusRetired;

  /// No description provided for @statusArchived.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get statusArchived;

  /// No description provided for @statusOnLoan.
  ///
  /// In en, this message translates to:
  /// **'On Loan'**
  String get statusOnLoan;

  /// No description provided for @collection.
  ///
  /// In en, this message translates to:
  /// **'Collection'**
  String get collection;

  /// No description provided for @stats.
  ///
  /// In en, this message translates to:
  /// **'Stats'**
  String get stats;

  /// No description provided for @calendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get calendar;

  /// No description provided for @time.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get time;

  /// No description provided for @more.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get more;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @appData.
  ///
  /// In en, this message translates to:
  /// **'App Data'**
  String get appData;

  /// No description provided for @privacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get privacy;

  /// No description provided for @removeAds.
  ///
  /// In en, this message translates to:
  /// **'Remove Ads'**
  String get removeAds;

  /// No description provided for @support.
  ///
  /// In en, this message translates to:
  /// **'Support WristTrack'**
  String get support;

  /// No description provided for @review.
  ///
  /// In en, this message translates to:
  /// **'Leave an app review'**
  String get review;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @follow.
  ///
  /// In en, this message translates to:
  /// **'Follow WristTrack'**
  String get follow;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email Feedback'**
  String get email;

  /// No description provided for @visitWristTrackWeb.
  ///
  /// In en, this message translates to:
  /// **'Visit www.wristtrack.app'**
  String get visitWristTrackWeb;

  /// No description provided for @aboutWristTrack.
  ///
  /// In en, this message translates to:
  /// **'About WristTrack'**
  String get aboutWristTrack;

  /// No description provided for @aboutTheDeveloper.
  ///
  /// In en, this message translates to:
  /// **'About the Developer'**
  String get aboutTheDeveloper;

  /// No description provided for @acknowledgements.
  ///
  /// In en, this message translates to:
  /// **'Acknowledgements'**
  String get acknowledgements;

  /// No description provided for @versionHistory.
  ///
  /// In en, this message translates to:
  /// **'Version History'**
  String get versionHistory;

  /// No description provided for @viewOptionsPageTitle.
  ///
  /// In en, this message translates to:
  /// **'View Options'**
  String get viewOptionsPageTitle;

  /// No description provided for @collectionDisplaySectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Collection Display'**
  String get collectionDisplaySectionTitle;

  /// No description provided for @collectionDisplayShowAsList.
  ///
  /// In en, this message translates to:
  /// **'Show collection as list'**
  String get collectionDisplayShowAsList;

  /// No description provided for @collectionDisplayShowAsGrid.
  ///
  /// In en, this message translates to:
  /// **'Show collection as grid'**
  String get collectionDisplayShowAsGrid;

  /// No description provided for @collectionOrderSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Collection ordering'**
  String get collectionOrderSectionTitle;

  /// No description provided for @collectionInOrderOfEntry.
  ///
  /// In en, this message translates to:
  /// **'In order of entry'**
  String get collectionInOrderOfEntry;

  /// No description provided for @collectionInReverseOrderOfEntry.
  ///
  /// In en, this message translates to:
  /// **'In reverse order of entry'**
  String get collectionInReverseOrderOfEntry;

  /// No description provided for @collectionOrderAZ.
  ///
  /// In en, this message translates to:
  /// **'A-Z by manufacturer'**
  String get collectionOrderAZ;

  /// No description provided for @collectionOrderZA.
  ///
  /// In en, this message translates to:
  /// **'Z-A by manufacturer'**
  String get collectionOrderZA;

  /// No description provided for @collectionOrderMostWorn.
  ///
  /// In en, this message translates to:
  /// **'Order by most worn'**
  String get collectionOrderMostWorn;

  /// No description provided for @collectionOrderLastWornDate.
  ///
  /// In en, this message translates to:
  /// **'Order by last worn date'**
  String get collectionOrderLastWornDate;

  /// No description provided for @startPageSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Start Page'**
  String get startPageSectionTitle;

  /// No description provided for @startPageWatchCollection.
  ///
  /// In en, this message translates to:
  /// **'Watch Collection'**
  String get startPageWatchCollection;

  /// No description provided for @startPageCalendarView.
  ///
  /// In en, this message translates to:
  /// **'Calendar View'**
  String get startPageCalendarView;

  /// No description provided for @startPageTimeSetting.
  ///
  /// In en, this message translates to:
  /// **'Time Setting'**
  String get startPageTimeSetting;

  /// No description provided for @calendarOptionsSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Calendar Options'**
  String get calendarOptionsSectionTitle;

  /// No description provided for @firstDayOfTheWeekText.
  ///
  /// In en, this message translates to:
  /// **'First day of the week: '**
  String get firstDayOfTheWeekText;

  /// No description provided for @themeSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Light / Dark Theme'**
  String get themeSectionTitle;

  /// No description provided for @matchSystem.
  ///
  /// In en, this message translates to:
  /// **'Match System'**
  String get matchSystem;

  /// No description provided for @lightTheme.
  ///
  /// In en, this message translates to:
  /// **'Light Theme'**
  String get lightTheme;

  /// No description provided for @darkTheme.
  ///
  /// In en, this message translates to:
  /// **'Dark Theme'**
  String get darkTheme;

  /// No description provided for @wrUnitsSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'WR Units'**
  String get wrUnitsSectionTitle;

  /// No description provided for @largeScreenOptionsSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Large Screen Options'**
  String get largeScreenOptionsSectionTitle;

  /// No description provided for @navBarAlignmentTitle.
  ///
  /// In en, this message translates to:
  /// **'Navigation Bar Alignment'**
  String get navBarAlignmentTitle;

  /// No description provided for @navBarAlignmentDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose where the navigation bar appears on tablets and unfolded foldables'**
  String get navBarAlignmentDescription;

  /// No description provided for @navBarAlignLeft.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get navBarAlignLeft;

  /// No description provided for @navBarAlignCenter.
  ///
  /// In en, this message translates to:
  /// **'Center'**
  String get navBarAlignCenter;

  /// No description provided for @navBarAlignRight.
  ///
  /// In en, this message translates to:
  /// **'Right'**
  String get navBarAlignRight;

  /// No description provided for @accountAndCloudSyncLink.
  ///
  /// In en, this message translates to:
  /// **'Account & Cloud Sync'**
  String get accountAndCloudSyncLink;

  /// No description provided for @languageLink.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageLink;

  /// No description provided for @reminderLink.
  ///
  /// In en, this message translates to:
  /// **'Daily Reminder'**
  String get reminderLink;

  /// No description provided for @currencyLink.
  ///
  /// In en, this message translates to:
  /// **'Currency Options'**
  String get currencyLink;

  /// No description provided for @chartOptionsLink.
  ///
  /// In en, this message translates to:
  /// **'Chart Options'**
  String get chartOptionsLink;

  /// No description provided for @appPreferencesLink.
  ///
  /// In en, this message translates to:
  /// **'App Preferences'**
  String get appPreferencesLink;

  /// No description provided for @showArchiveLink.
  ///
  /// In en, this message translates to:
  /// **'Show Archived Watches'**
  String get showArchiveLink;

  /// No description provided for @showDemoLink.
  ///
  /// In en, this message translates to:
  /// **'Show First Use Demo'**
  String get showDemoLink;

  /// No description provided for @appUserIDTitle.
  ///
  /// In en, this message translates to:
  /// **'App User ID'**
  String get appUserIDTitle;

  /// No description provided for @appVersion.
  ///
  /// In en, this message translates to:
  /// **'App Version: '**
  String get appVersion;

  /// No description provided for @unknownAppVersionText.
  ///
  /// In en, this message translates to:
  /// **'Not determined'**
  String get unknownAppVersionText;

  /// No description provided for @wearStatsButton.
  ///
  /// In en, this message translates to:
  /// **'Wear Stats'**
  String get wearStatsButton;

  /// No description provided for @collectionStatsButton.
  ///
  /// In en, this message translates to:
  /// **'Collection Stats'**
  String get collectionStatsButton;

  /// No description provided for @wristRecap.
  ///
  /// In en, this message translates to:
  /// **'Wrist Recap'**
  String get wristRecap;

  /// No description provided for @recapOptionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Wrist Recap Settings'**
  String get recapOptionsTitle;

  /// No description provided for @recapMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get recapMonthly;

  /// No description provided for @recapAnnually.
  ///
  /// In en, this message translates to:
  /// **'Annually'**
  String get recapAnnually;

  /// No description provided for @watchesWornTitle.
  ///
  /// In en, this message translates to:
  /// **'Watches worn:'**
  String get watchesWornTitle;

  /// No description provided for @brandChartTitle.
  ///
  /// In en, this message translates to:
  /// **'Brand chart'**
  String get brandChartTitle;

  /// No description provided for @categoryChartTitle.
  ///
  /// In en, this message translates to:
  /// **'Category chart'**
  String get categoryChartTitle;

  /// No description provided for @wearChartTitle.
  ///
  /// In en, this message translates to:
  /// **'Wear chart'**
  String get wearChartTitle;

  /// No description provided for @statusChartTitle.
  ///
  /// In en, this message translates to:
  /// **'Status chart'**
  String get statusChartTitle;

  /// No description provided for @insightsTitle.
  ///
  /// In en, this message translates to:
  /// **'Insights'**
  String get insightsTitle;

  /// No description provided for @watchesWornInsightTitle.
  ///
  /// In en, this message translates to:
  /// **'Watches worn'**
  String get watchesWornInsightTitle;

  /// No description provided for @totalWearsInsightTitle.
  ///
  /// In en, this message translates to:
  /// **'Total wears tracked'**
  String get totalWearsInsightTitle;

  /// No description provided for @wearsPerDayInsightTitle.
  ///
  /// In en, this message translates to:
  /// **'Wears per day'**
  String get wearsPerDayInsightTitle;

  /// No description provided for @topBrandInsightTitle.
  ///
  /// In en, this message translates to:
  /// **'Top Brand'**
  String get topBrandInsightTitle;

  /// No description provided for @topCategoryInsightTitle.
  ///
  /// In en, this message translates to:
  /// **'Top Category'**
  String get topCategoryInsightTitle;

  /// No description provided for @topWatchMonthlyTitle.
  ///
  /// In en, this message translates to:
  /// **'Top Watch per Month'**
  String get topWatchMonthlyTitle;

  /// No description provided for @topBrandMonthlyTitle.
  ///
  /// In en, this message translates to:
  /// **'Top Brand per Month'**
  String get topBrandMonthlyTitle;

  /// No description provided for @topCategoryMonthlyTitle.
  ///
  /// In en, this message translates to:
  /// **'Top Category per Month'**
  String get topCategoryMonthlyTitle;

  /// No description provided for @collectionMovementTitle.
  ///
  /// In en, this message translates to:
  /// **'Collection Movement'**
  String get collectionMovementTitle;

  /// No description provided for @nWatchesBought.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No watches bought} =1{1 watch bought} other{{count} watches bought}}'**
  String nWatchesBought(num count);

  /// No description provided for @nWatchesSold.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No watches sold} =1{1 watch sold} other{{count} watches sold}}'**
  String nWatchesSold(num count);

  /// No description provided for @recapNoData.
  ///
  /// In en, this message translates to:
  /// **'No data tracked for the selected period.'**
  String get recapNoData;

  /// No description provided for @cmPurchasedOn.
  ///
  /// In en, this message translates to:
  /// **'Purchased on {shortDate}'**
  String cmPurchasedOn(Object shortDate);

  /// No description provided for @cmSoldOn.
  ///
  /// In en, this message translates to:
  /// **'Sold on {shortDate}'**
  String cmSoldOn(Object shortDate);

  /// No description provided for @wornPercentage.
  ///
  /// In en, this message translates to:
  /// **'Wear Percentage: {returnText}'**
  String wornPercentage(Object returnText);

  /// No description provided for @recapNotificationTitle.
  ///
  /// In en, this message translates to:
  /// **'New Wrist Recap available!'**
  String get recapNotificationTitle;

  /// No description provided for @recapNotificationSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Click to see last months stats'**
  String get recapNotificationSubtitle;

  /// No description provided for @recapNotificationSubtitleAnnual.
  ///
  /// In en, this message translates to:
  /// **'Click to see last years stats'**
  String get recapNotificationSubtitleAnnual;

  /// No description provided for @recapAdPromptTitle.
  ///
  /// In en, this message translates to:
  /// **'Thanks for using WristTrack'**
  String get recapAdPromptTitle;

  /// No description provided for @recapAdPromptSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Please consider clicking the play button to watch an optional short ad to support the app'**
  String get recapAdPromptSubtitle;

  /// No description provided for @recapAdPromptBody1.
  ///
  /// In en, this message translates to:
  /// **'WristTrack relies on donations and ad revenue to thrive. Watching an ad means a lot to me, and is hopefully only a small inconvenience to you.'**
  String get recapAdPromptBody1;

  /// No description provided for @recapAdPromptBody2.
  ///
  /// In en, this message translates to:
  /// **'Alternatively, why not consider unlocking WristTrack Pro with a donation. Click the icon to learn more'**
  String get recapAdPromptBody2;

  /// No description provided for @recapThanksSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your support is really appreciated!'**
  String get recapThanksSubtitle;

  /// No description provided for @lastSync.
  ///
  /// In en, this message translates to:
  /// **'Last Synced:'**
  String get lastSync;

  /// No description provided for @deviation.
  ///
  /// In en, this message translates to:
  /// **'System time deviation:'**
  String get deviation;

  /// No description provided for @inProgress.
  ///
  /// In en, this message translates to:
  /// **'Sync in progress - displaying system time...'**
  String get inProgress;

  /// No description provided for @beepCountdown.
  ///
  /// In en, this message translates to:
  /// **'Beep Countdown'**
  String get beepCountdown;

  /// No description provided for @timeFormat.
  ///
  /// In en, this message translates to:
  /// **'24 hour time'**
  String get timeFormat;

  /// No description provided for @timeSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Time Settings'**
  String get timeSettingsTitle;

  /// No description provided for @realisticMoonLabel.
  ///
  /// In en, this message translates to:
  /// **'Realistic Moon'**
  String get realisticMoonLabel;

  /// No description provided for @timeViewMoonPhase.
  ///
  /// In en, this message translates to:
  /// **'Moonphase'**
  String get timeViewMoonPhase;

  /// No description provided for @timeViewGMT.
  ///
  /// In en, this message translates to:
  /// **'GMT'**
  String get timeViewGMT;

  /// No description provided for @gmtTimeOffsetLabel.
  ///
  /// In en, this message translates to:
  /// **'Time offset:'**
  String get gmtTimeOffsetLabel;

  /// No description provided for @moonPhase.
  ///
  /// In en, this message translates to:
  /// **'Current Moon Phase'**
  String get moonPhase;

  /// No description provided for @upcomingPhases.
  ///
  /// In en, this message translates to:
  /// **'Upcoming phases'**
  String get upcomingPhases;

  /// No description provided for @newMoon.
  ///
  /// In en, this message translates to:
  /// **'New Moon'**
  String get newMoon;

  /// No description provided for @waxingCrescent.
  ///
  /// In en, this message translates to:
  /// **'Waxing Crescent'**
  String get waxingCrescent;

  /// No description provided for @firstQuarter.
  ///
  /// In en, this message translates to:
  /// **'First Quarter'**
  String get firstQuarter;

  /// No description provided for @waxingGibbous.
  ///
  /// In en, this message translates to:
  /// **'Waxing Gibbous'**
  String get waxingGibbous;

  /// No description provided for @fullMoon.
  ///
  /// In en, this message translates to:
  /// **'Full Moon'**
  String get fullMoon;

  /// No description provided for @waningGibbous.
  ///
  /// In en, this message translates to:
  /// **'Waning Gibbous'**
  String get waningGibbous;

  /// No description provided for @lastQuarter.
  ///
  /// In en, this message translates to:
  /// **'Last Quarter'**
  String get lastQuarter;

  /// No description provided for @waningCrescent.
  ///
  /// In en, this message translates to:
  /// **'Waning Crescent'**
  String get waningCrescent;

  /// No description provided for @gallery.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get gallery;

  /// No description provided for @timeline.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get timeline;

  /// No description provided for @merchStore.
  ///
  /// In en, this message translates to:
  /// **'Merch Store'**
  String get merchStore;

  /// No description provided for @opensInBrowser.
  ///
  /// In en, this message translates to:
  /// **'(opens in browser)'**
  String get opensInBrowser;

  /// No description provided for @lastWorn.
  ///
  /// In en, this message translates to:
  /// **'Last worn: {shortDate}'**
  String lastWorn(Object shortDate);

  /// No description provided for @wornToday.
  ///
  /// In en, this message translates to:
  /// **'Worn Today'**
  String get wornToday;

  /// No description provided for @wearToday.
  ///
  /// In en, this message translates to:
  /// **'Wear this watch today'**
  String get wearToday;

  /// No description provided for @editTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit: {watchName}'**
  String editTitle(Object watchName);

  /// No description provided for @addWatch.
  ///
  /// In en, this message translates to:
  /// **'Add Watch'**
  String get addWatch;

  /// No description provided for @addOptionalDetails.
  ///
  /// In en, this message translates to:
  /// **'Add optional details?'**
  String get addOptionalDetails;

  /// No description provided for @addedToWatchbox.
  ///
  /// In en, this message translates to:
  /// **'added to watchbox'**
  String get addedToWatchbox;

  /// No description provided for @favouriteLabel.
  ///
  /// In en, this message translates to:
  /// **'Favourite'**
  String get favouriteLabel;

  /// No description provided for @wearFrequency.
  ///
  /// In en, this message translates to:
  /// **'Wear Frequency: {returnText}%'**
  String wearFrequency(Object returnText);

  /// No description provided for @caseDiameterRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Case Diameter (mm):'**
  String get caseDiameterRowTitle;

  /// No description provided for @caseDiameterRowHintText.
  ///
  /// In en, this message translates to:
  /// **'Case Diameter'**
  String get caseDiameterRowHintText;

  /// No description provided for @caseThicknessRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Case Thickness (mm):'**
  String get caseThicknessRowTitle;

  /// No description provided for @caseThicknessRowHintText.
  ///
  /// In en, this message translates to:
  /// **'Case Thickness'**
  String get caseThicknessRowHintText;

  /// No description provided for @lastServicedDateRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Last Serviced Date:'**
  String get lastServicedDateRowTitle;

  /// No description provided for @lastServicedDateRowHintText.
  ///
  /// In en, this message translates to:
  /// **'Last Serviced Date'**
  String get lastServicedDateRowHintText;

  /// No description provided for @lug2lugRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Lug to Lug (mm):'**
  String get lug2lugRowTitle;

  /// No description provided for @lug2lugRowHintText.
  ///
  /// In en, this message translates to:
  /// **'Lug to Lug'**
  String get lug2lugRowHintText;

  /// No description provided for @lugWidthRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Lug Width (mm):'**
  String get lugWidthRowTitle;

  /// No description provided for @lugWidthHintText.
  ///
  /// In en, this message translates to:
  /// **'Lug Width'**
  String get lugWidthHintText;

  /// No description provided for @manufacturerRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Manufacturer:'**
  String get manufacturerRowTitle;

  /// No description provided for @manufacturerRowHintText.
  ///
  /// In en, this message translates to:
  /// **'Manufacturer'**
  String get manufacturerRowHintText;

  /// No description provided for @modelRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Model:'**
  String get modelRowTitle;

  /// No description provided for @modelRowHintText.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get modelRowHintText;

  /// No description provided for @primaryColourRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Colour:'**
  String get primaryColourRowTitle;

  /// No description provided for @primaryColourHintText.
  ///
  /// In en, this message translates to:
  /// **'Colour'**
  String get primaryColourHintText;

  /// No description provided for @secondaryColourRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Secondary Colour:'**
  String get secondaryColourRowTitle;

  /// No description provided for @secondaryColourHintText.
  ///
  /// In en, this message translates to:
  /// **'Secondary Colour'**
  String get secondaryColourHintText;

  /// No description provided for @primaryColourLabel.
  ///
  /// In en, this message translates to:
  /// **'Primary Colour'**
  String get primaryColourLabel;

  /// No description provided for @secondaryColourLabel.
  ///
  /// In en, this message translates to:
  /// **'Secondary Colour'**
  String get secondaryColourLabel;

  /// No description provided for @colourChartTitle.
  ///
  /// In en, this message translates to:
  /// **'Colour Chart'**
  String get colourChartTitle;

  /// No description provided for @primaryColourOnlySubHeader.
  ///
  /// In en, this message translates to:
  /// **'(primary colour only)'**
  String get primaryColourOnlySubHeader;

  /// No description provided for @purchaseDateRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Purchase Date:'**
  String get purchaseDateRowTitle;

  /// No description provided for @purchaseDateRowHintText.
  ///
  /// In en, this message translates to:
  /// **'Purchase Date'**
  String get purchaseDateRowHintText;

  /// No description provided for @purchasePriceRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Purchase Price:'**
  String get purchasePriceRowTitle;

  /// No description provided for @purchasePriceRowHintText.
  ///
  /// In en, this message translates to:
  /// **'Purchase Price'**
  String get purchasePriceRowHintText;

  /// No description provided for @currentValueRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Current Value:'**
  String get currentValueRowTitle;

  /// No description provided for @currentValueRowHintText.
  ///
  /// In en, this message translates to:
  /// **'Current Value'**
  String get currentValueRowHintText;

  /// No description provided for @purchasedFromRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Purchased From:'**
  String get purchasedFromRowTitle;

  /// No description provided for @purchasedFromHintText.
  ///
  /// In en, this message translates to:
  /// **'Purchased From'**
  String get purchasedFromHintText;

  /// No description provided for @referenceNumberRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Reference Number:'**
  String get referenceNumberRowTitle;

  /// No description provided for @referenceNumberOptionalTitle.
  ///
  /// In en, this message translates to:
  /// **'Reference Number (Optional):'**
  String get referenceNumberOptionalTitle;

  /// No description provided for @referenceNumberRowHelpText.
  ///
  /// In en, this message translates to:
  /// **'Reference Number'**
  String get referenceNumberRowHelpText;

  /// No description provided for @serialNumberRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Serial Number:'**
  String get serialNumberRowTitle;

  /// No description provided for @serialNumberOptionalTitle.
  ///
  /// In en, this message translates to:
  /// **'Serial Number (Optional):'**
  String get serialNumberOptionalTitle;

  /// No description provided for @serialNumberRowHintText.
  ///
  /// In en, this message translates to:
  /// **'Serial Number'**
  String get serialNumberRowHintText;

  /// No description provided for @soldDateRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Sold Date:'**
  String get soldDateRowTitle;

  /// No description provided for @soldDateRowHintText.
  ///
  /// In en, this message translates to:
  /// **'Sold Date'**
  String get soldDateRowHintText;

  /// No description provided for @soldPriceRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Sold Price:'**
  String get soldPriceRowTitle;

  /// No description provided for @soldPriceRowHintText.
  ///
  /// In en, this message translates to:
  /// **'Sold Price'**
  String get soldPriceRowHintText;

  /// No description provided for @soldToRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Sold To:'**
  String get soldToRowTitle;

  /// No description provided for @soldToRowHintText.
  ///
  /// In en, this message translates to:
  /// **'Sold To'**
  String get soldToRowHintText;

  /// No description provided for @warrantyEndRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Warranty Expiry Date:'**
  String get warrantyEndRowTitle;

  /// No description provided for @warrantyEndRowHintText.
  ///
  /// In en, this message translates to:
  /// **'Warranty Expiry Date'**
  String get warrantyEndRowHintText;

  /// No description provided for @waterResistanceRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Water Resistance {units}:'**
  String waterResistanceRowTitle(Object units);

  /// No description provided for @waterResistanceRowHintText.
  ///
  /// In en, this message translates to:
  /// **'Water Resistance'**
  String get waterResistanceRowHintText;

  /// No description provided for @movementRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Movement:'**
  String get movementRowTitle;

  /// No description provided for @categoryRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Category:'**
  String get categoryRowTitle;

  /// No description provided for @watchDetailsSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Watch Details'**
  String get watchDetailsSectionTitle;

  /// No description provided for @caseMaterialRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Case Material:'**
  String get caseMaterialRowTitle;

  /// No description provided for @winderSettingsSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Winder Settings'**
  String get winderSettingsSectionTitle;

  /// No description provided for @tpdRowTitle.
  ///
  /// In en, this message translates to:
  /// **'TPD:'**
  String get tpdRowTitle;

  /// No description provided for @winderDirectionRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Winder Direction:'**
  String get winderDirectionRowTitle;

  /// No description provided for @dateComplicationRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Date Complication:'**
  String get dateComplicationRowTitle;

  /// No description provided for @powerReserveRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Power Reserve (hours):'**
  String get powerReserveRowTitle;

  /// No description provided for @powerReserveRowHintText.
  ///
  /// In en, this message translates to:
  /// **'Power Reserve'**
  String get powerReserveRowHintText;

  /// No description provided for @notesRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Notes:'**
  String get notesRowTitle;

  /// No description provided for @notesRowHintText.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notesRowHintText;

  /// No description provided for @costPerWearRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Cost per Wear:'**
  String get costPerWearRowTitle;

  /// No description provided for @accuracyRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Accuracy:'**
  String get accuracyRowTitle;

  /// No description provided for @preOrderDueDateRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Due Date:'**
  String get preOrderDueDateRowTitle;

  /// No description provided for @preOrderDueDateRowHintText.
  ///
  /// In en, this message translates to:
  /// **'Due Date'**
  String get preOrderDueDateRowHintText;

  /// No description provided for @timeInCollectionRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Time in Collection'**
  String get timeInCollectionRowTitle;

  /// No description provided for @serviceIntervalRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Service Interval:'**
  String get serviceIntervalRowTitle;

  /// No description provided for @serviceIntervalRowHintText.
  ///
  /// In en, this message translates to:
  /// **'Service Interval (years)'**
  String get serviceIntervalRowHintText;

  /// No description provided for @modelYearRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Model Year:'**
  String get modelYearRowTitle;

  /// No description provided for @modelYearRowHintText.
  ///
  /// In en, this message translates to:
  /// **'Model Year (e.g. 2023)'**
  String get modelYearRowHintText;

  /// No description provided for @nextServiceDueRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Next Service Due:'**
  String get nextServiceDueRowTitle;

  /// No description provided for @nextServiceDueRowHintText.
  ///
  /// In en, this message translates to:
  /// **'Next Service Due:'**
  String get nextServiceDueRowHintText;

  /// No description provided for @mustBeNumber2decimals.
  ///
  /// In en, this message translates to:
  /// **'Must be numbers only with up to two decimal points'**
  String get mustBeNumber2decimals;

  /// No description provided for @mustBeWholeNumberLessThan99.
  ///
  /// In en, this message translates to:
  /// **'Must be a whole number less than 99'**
  String get mustBeWholeNumberLessThan99;

  /// No description provided for @manufacturerInvalidError.
  ///
  /// In en, this message translates to:
  /// **'Manufacturer missing or invalid characters included'**
  String get manufacturerInvalidError;

  /// No description provided for @modelInvalidError.
  ///
  /// In en, this message translates to:
  /// **'Model missing or invalid characters included'**
  String get modelInvalidError;

  /// No description provided for @primaryColourInvalidError.
  ///
  /// In en, this message translates to:
  /// **'Primary Colour contains invalid characters'**
  String get primaryColourInvalidError;

  /// No description provided for @secondaryColourInvalidError.
  ///
  /// In en, this message translates to:
  /// **'Secondary Colour contains invalid characters'**
  String get secondaryColourInvalidError;

  /// No description provided for @digitsNoDecimalsError.
  ///
  /// In en, this message translates to:
  /// **'Enter digits only, no decimals, we\'ll take care of the rest!'**
  String get digitsNoDecimalsError;

  /// No description provided for @invalidCharactersDetected.
  ///
  /// In en, this message translates to:
  /// **'Invalid characters detected.'**
  String get invalidCharactersDetected;

  /// No description provided for @referenceNumberErrorText.
  ///
  /// In en, this message translates to:
  /// **'Reference Number is missing or invalid characters included'**
  String get referenceNumberErrorText;

  /// No description provided for @serialNumberErrorText.
  ///
  /// In en, this message translates to:
  /// **'Serial Number contains invalid characters'**
  String get serialNumberErrorText;

  /// No description provided for @mustBeAValidWholeNumber.
  ///
  /// In en, this message translates to:
  /// **'Must be a whole number'**
  String get mustBeAValidWholeNumber;

  /// No description provided for @mustBe099orBlank.
  ///
  /// In en, this message translates to:
  /// **'Must be 0-99 or blank'**
  String get mustBe099orBlank;

  /// No description provided for @mustBe4DigitYearOrBlank.
  ///
  /// In en, this message translates to:
  /// **'Must be a 4 digit year or blank'**
  String get mustBe4DigitYearOrBlank;

  /// No description provided for @infoTabLabel.
  ///
  /// In en, this message translates to:
  /// **'Info'**
  String get infoTabLabel;

  /// No description provided for @scheduleTabLabel.
  ///
  /// In en, this message translates to:
  /// **'Dates'**
  String get scheduleTabLabel;

  /// No description provided for @valueTabLabel.
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get valueTabLabel;

  /// No description provided for @proDataTabLabel.
  ///
  /// In en, this message translates to:
  /// **'Pro Data'**
  String get proDataTabLabel;

  /// No description provided for @notesTabLabel.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notesTabLabel;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @january.
  ///
  /// In en, this message translates to:
  /// **'January'**
  String get january;

  /// No description provided for @february.
  ///
  /// In en, this message translates to:
  /// **'February'**
  String get february;

  /// No description provided for @march.
  ///
  /// In en, this message translates to:
  /// **'March'**
  String get march;

  /// No description provided for @april.
  ///
  /// In en, this message translates to:
  /// **'April'**
  String get april;

  /// No description provided for @may.
  ///
  /// In en, this message translates to:
  /// **'May'**
  String get may;

  /// No description provided for @june.
  ///
  /// In en, this message translates to:
  /// **'June'**
  String get june;

  /// No description provided for @july.
  ///
  /// In en, this message translates to:
  /// **'July'**
  String get july;

  /// No description provided for @august.
  ///
  /// In en, this message translates to:
  /// **'August'**
  String get august;

  /// No description provided for @september.
  ///
  /// In en, this message translates to:
  /// **'September'**
  String get september;

  /// No description provided for @october.
  ///
  /// In en, this message translates to:
  /// **'October'**
  String get october;

  /// No description provided for @november.
  ///
  /// In en, this message translates to:
  /// **'November'**
  String get november;

  /// No description provided for @december.
  ///
  /// In en, this message translates to:
  /// **'December'**
  String get december;

  /// No description provided for @day.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get day;

  /// No description provided for @month.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get month;

  /// No description provided for @year.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get year;

  /// No description provided for @monday.
  ///
  /// In en, this message translates to:
  /// **'Monday'**
  String get monday;

  /// No description provided for @tuesday.
  ///
  /// In en, this message translates to:
  /// **'Tuesday'**
  String get tuesday;

  /// No description provided for @wednesday.
  ///
  /// In en, this message translates to:
  /// **'Wednesday'**
  String get wednesday;

  /// No description provided for @thursday.
  ///
  /// In en, this message translates to:
  /// **'Thursday'**
  String get thursday;

  /// No description provided for @friday.
  ///
  /// In en, this message translates to:
  /// **'Friday'**
  String get friday;

  /// No description provided for @saturday.
  ///
  /// In en, this message translates to:
  /// **'Saturday'**
  String get saturday;

  /// No description provided for @sunday.
  ///
  /// In en, this message translates to:
  /// **'Sunday'**
  String get sunday;

  /// No description provided for @filter.
  ///
  /// In en, this message translates to:
  /// **'Filter:'**
  String get filter;

  /// No description provided for @wearsByDay.
  ///
  /// In en, this message translates to:
  /// **'Wears by Day'**
  String get wearsByDay;

  /// No description provided for @wearsByMonth.
  ///
  /// In en, this message translates to:
  /// **'Wears by Month'**
  String get wearsByMonth;

  /// No description provided for @wearsByYear.
  ///
  /// In en, this message translates to:
  /// **'Wears by Year'**
  String get wearsByYear;

  /// No description provided for @thisYear.
  ///
  /// In en, this message translates to:
  /// **'This Year'**
  String get thisYear;

  /// No description provided for @lastYear.
  ///
  /// In en, this message translates to:
  /// **'Last Year'**
  String get lastYear;

  /// No description provided for @last12Months.
  ///
  /// In en, this message translates to:
  /// **'Last 12 Months'**
  String get last12Months;

  /// No description provided for @last90days.
  ///
  /// In en, this message translates to:
  /// **'Last 90 Days'**
  String get last90days;

  /// No description provided for @emptyWearListWatchCharts.
  ///
  /// In en, this message translates to:
  /// **'You haven\'t tracked any wear dates for this watch yet.\n\nTrack data by clicking \'wear today\' on the watch page, or add dates via the calendar view. \n\nOnce tracked charts will show here breaking down your records by month and weekday.'**
  String get emptyWearListWatchCharts;

  /// No description provided for @wearChartFiltersSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Wear Chart Filters'**
  String get wearChartFiltersSheetTitle;

  /// No description provided for @showAll.
  ///
  /// In en, this message translates to:
  /// **'Show all'**
  String get showAll;

  /// No description provided for @thisMonth.
  ///
  /// In en, this message translates to:
  /// **'This Month'**
  String get thisMonth;

  /// No description provided for @lastMonth.
  ///
  /// In en, this message translates to:
  /// **'Last Month'**
  String get lastMonth;

  /// No description provided for @last30days.
  ///
  /// In en, this message translates to:
  /// **'Last 30 days'**
  String get last30days;

  /// No description provided for @last365days.
  ///
  /// In en, this message translates to:
  /// **'Last 365 days'**
  String get last365days;

  /// No description provided for @sinceLastPurchase.
  ///
  /// In en, this message translates to:
  /// **'Since Last Purchase'**
  String get sinceLastPurchase;

  /// No description provided for @selectMonthYear.
  ///
  /// In en, this message translates to:
  /// **'Select Month/Year'**
  String get selectMonthYear;

  /// No description provided for @betweenSelectedDates.
  ///
  /// In en, this message translates to:
  /// **'Between selected dates'**
  String get betweenSelectedDates;

  /// No description provided for @monthColon.
  ///
  /// In en, this message translates to:
  /// **'Month:'**
  String get monthColon;

  /// No description provided for @yearColon.
  ///
  /// In en, this message translates to:
  /// **'Year:'**
  String get yearColon;

  /// No description provided for @startDate.
  ///
  /// In en, this message translates to:
  /// **'Start Date:'**
  String get startDate;

  /// No description provided for @endDate.
  ///
  /// In en, this message translates to:
  /// **'  End Date:'**
  String get endDate;

  /// No description provided for @resetToDefaults.
  ///
  /// In en, this message translates to:
  /// **'Reset to Defaults'**
  String get resetToDefaults;

  /// No description provided for @chartGrouping.
  ///
  /// In en, this message translates to:
  /// **'Chart Grouping'**
  String get chartGrouping;

  /// No description provided for @byYear.
  ///
  /// In en, this message translates to:
  /// **'By Year'**
  String get byYear;

  /// No description provided for @byDecade.
  ///
  /// In en, this message translates to:
  /// **'By Decade'**
  String get byDecade;

  /// No description provided for @includeCurrentCollection.
  ///
  /// In en, this message translates to:
  /// **'Include Current Collection'**
  String get includeCurrentCollection;

  /// No description provided for @includeSoldWatches.
  ///
  /// In en, this message translates to:
  /// **'Include Sold Watches'**
  String get includeSoldWatches;

  /// No description provided for @includeRetiredWatches.
  ///
  /// In en, this message translates to:
  /// **'Include Retired Watches'**
  String get includeRetiredWatches;

  /// No description provided for @includeArchivedWatches.
  ///
  /// In en, this message translates to:
  /// **'Include Archived Watches'**
  String get includeArchivedWatches;

  /// No description provided for @includeOnLoanWatches.
  ///
  /// In en, this message translates to:
  /// **'Include On Loan Watches'**
  String get includeOnLoanWatches;

  /// No description provided for @includeWishlistedWatches.
  ///
  /// In en, this message translates to:
  /// **'Include Wishlisted Watches'**
  String get includeWishlistedWatches;

  /// No description provided for @filterByCategory.
  ///
  /// In en, this message translates to:
  /// **'Filter by Category'**
  String get filterByCategory;

  /// No description provided for @filterByMovement.
  ///
  /// In en, this message translates to:
  /// **'Filter by Movement'**
  String get filterByMovement;

  /// No description provided for @allData.
  ///
  /// In en, this message translates to:
  /// **'All Data'**
  String get allData;

  /// No description provided for @wornThisYear.
  ///
  /// In en, this message translates to:
  /// **'Worn This Year'**
  String get wornThisYear;

  /// No description provided for @wornThisMonth.
  ///
  /// In en, this message translates to:
  /// **'Worn This Month'**
  String get wornThisMonth;

  /// No description provided for @wornLastMonth.
  ///
  /// In en, this message translates to:
  /// **'Worn Last Month'**
  String get wornLastMonth;

  /// No description provided for @wornLastYear.
  ///
  /// In en, this message translates to:
  /// **'Worn Last Year'**
  String get wornLastYear;

  /// No description provided for @wornInLast30Days.
  ///
  /// In en, this message translates to:
  /// **'Worn in last 30 days'**
  String get wornInLast30Days;

  /// No description provided for @wornInLast90Days.
  ///
  /// In en, this message translates to:
  /// **'Worn in last 90 days'**
  String get wornInLast90Days;

  /// No description provided for @wornInLast365Days.
  ///
  /// In en, this message translates to:
  /// **'Worn in last 365 days'**
  String get wornInLast365Days;

  /// No description provided for @wornBetweenDates.
  ///
  /// In en, this message translates to:
  /// **'Worn between {shortDate} & {shortDate2}'**
  String wornBetweenDates(Object shortDate, Object shortDate2);

  /// No description provided for @yearSelected.
  ///
  /// In en, this message translates to:
  /// **'Year: {yearValue}'**
  String yearSelected(Object yearValue);

  /// No description provided for @monthSelected.
  ///
  /// In en, this message translates to:
  /// **'Month: {monthValue}'**
  String monthSelected(Object monthValue);

  /// No description provided for @advancedFilterHeaderLastPurchase.
  ///
  /// In en, this message translates to:
  /// **'{returnText} Last Purchase: {shortDate}, '**
  String advancedFilterHeaderLastPurchase(Object returnText, Object shortDate);

  /// No description provided for @advancedFilterHeaderGrouping.
  ///
  /// In en, this message translates to:
  /// **'{returnText} Group by {filterText}, '**
  String advancedFilterHeaderGrouping(Object filterText, Object returnText);

  /// No description provided for @advancedFilterHeaderCategories.
  ///
  /// In en, this message translates to:
  /// **'{returnText} Categories({filterText}), '**
  String advancedFilterHeaderCategories(Object filterText, Object returnText);

  /// No description provided for @advancedFilterHeaderMovements.
  ///
  /// In en, this message translates to:
  /// **'{returnText} Movements({filterText}), '**
  String advancedFilterHeaderMovements(Object filterText, Object returnText);

  /// No description provided for @advancedFilterHeaderHideCollection.
  ///
  /// In en, this message translates to:
  /// **'{returnText} hide Collection, '**
  String advancedFilterHeaderHideCollection(Object returnText);

  /// No description provided for @advancedFilterHeaderIncSold.
  ///
  /// In en, this message translates to:
  /// **'{returnText} inc. Sold, '**
  String advancedFilterHeaderIncSold(Object returnText);

  /// No description provided for @advancedFilterHeaderIncRetired.
  ///
  /// In en, this message translates to:
  /// **'{returnText} inc. Retired, '**
  String advancedFilterHeaderIncRetired(Object returnText);

  /// No description provided for @advancedFilterHeaderIncArchived.
  ///
  /// In en, this message translates to:
  /// **'{returnText} inc. Archived, '**
  String advancedFilterHeaderIncArchived(Object returnText);

  /// No description provided for @advancedFilterHeaderIncOnLoan.
  ///
  /// In en, this message translates to:
  /// **'{returnText} inc. On Loan, '**
  String advancedFilterHeaderIncOnLoan(Object returnText);

  /// No description provided for @chartsEmptyBackgroundText.
  ///
  /// In en, this message translates to:
  /// **'No data available for the chosen filter'**
  String get chartsEmptyBackgroundText;

  /// No description provided for @generatedWithWristTrackPro.
  ///
  /// In en, this message translates to:
  /// **'This chart generated with WristTrack Pro'**
  String get generatedWithWristTrackPro;

  /// No description provided for @generatedWithWristTrack.
  ///
  /// In en, this message translates to:
  /// **'This chart generated with WristTrack'**
  String get generatedWithWristTrack;

  /// No description provided for @pieChart.
  ///
  /// In en, this message translates to:
  /// **'Pie Chart'**
  String get pieChart;

  /// No description provided for @barChart.
  ///
  /// In en, this message translates to:
  /// **'Bar Chart'**
  String get barChart;

  /// No description provided for @chartOptionsPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Chart Options'**
  String get chartOptionsPageTitle;

  /// No description provided for @wearChartsDefaultFilterSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Wear Stats default filter'**
  String get wearChartsDefaultFilterSectionTitle;

  /// No description provided for @wearChartsFilterGuidanceText.
  ///
  /// In en, this message translates to:
  /// **'Set the default filter for the Wear Stats page. \nThe graph can still be updated to show different filters as required, but will always initially load with the chosen default.'**
  String get wearChartsFilterGuidanceText;

  /// No description provided for @showAllRecordedWears.
  ///
  /// In en, this message translates to:
  /// **'Show all recorded wears'**
  String get showAllRecordedWears;

  /// No description provided for @wearStatsResultsOrderSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Wear Stats results order'**
  String get wearStatsResultsOrderSectionTitle;

  /// No description provided for @wearStatsResultsOrderGuidanceText.
  ///
  /// In en, this message translates to:
  /// **'Set the default order that results show in the graph - by default watches are listed in the same order selected for the collection view, however can also be displayed in ascending or descending order.'**
  String get wearStatsResultsOrderGuidanceText;

  /// No description provided for @showResultsInCollectionOrder.
  ///
  /// In en, this message translates to:
  /// **'Show in Collection Order'**
  String get showResultsInCollectionOrder;

  /// No description provided for @showResultsAscendingByWearCount.
  ///
  /// In en, this message translates to:
  /// **'Ascending order by wear count'**
  String get showResultsAscendingByWearCount;

  /// No description provided for @showResultsDescendingByWearCount.
  ///
  /// In en, this message translates to:
  /// **'Descending order by wear count'**
  String get showResultsDescendingByWearCount;

  /// No description provided for @defaultChartTypeSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Default chart type'**
  String get defaultChartTypeSectionTitle;

  /// No description provided for @defaultChartTypeGuidanceText.
  ///
  /// In en, this message translates to:
  /// **'Select the default chart type.\nThis can also be changed on the chart view itself and will remember the last chart type used.'**
  String get defaultChartTypeGuidanceText;

  /// No description provided for @watch.
  ///
  /// In en, this message translates to:
  /// **'Watch'**
  String get watch;

  /// No description provided for @movement.
  ///
  /// In en, this message translates to:
  /// **'Movement'**
  String get movement;

  /// No description provided for @category.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get category;

  /// No description provided for @manufacturer.
  ///
  /// In en, this message translates to:
  /// **'Manufacturer'**
  String get manufacturer;

  /// No description provided for @caseMaterial.
  ///
  /// In en, this message translates to:
  /// **'Case Material'**
  String get caseMaterial;

  /// No description provided for @dateComplication.
  ///
  /// In en, this message translates to:
  /// **'Date Complication'**
  String get dateComplication;

  /// No description provided for @pageTitleCollectionStats.
  ///
  /// In en, this message translates to:
  /// **'Collection Stats'**
  String get pageTitleCollectionStats;

  /// No description provided for @labelCharts.
  ///
  /// In en, this message translates to:
  /// **'Charts'**
  String get labelCharts;

  /// No description provided for @labelInfo.
  ///
  /// In en, this message translates to:
  /// **'Info'**
  String get labelInfo;

  /// No description provided for @labelValue.
  ///
  /// In en, this message translates to:
  /// **'Value Data'**
  String get labelValue;

  /// No description provided for @collectionCost.
  ///
  /// In en, this message translates to:
  /// **'Current Collection Cost'**
  String get collectionCost;

  /// No description provided for @noValue.
  ///
  /// In en, this message translates to:
  /// **'No value captured'**
  String get noValue;

  /// No description provided for @totalSpend.
  ///
  /// In en, this message translates to:
  /// **'Total Collection Spend'**
  String get totalSpend;

  /// No description provided for @totalSold.
  ///
  /// In en, this message translates to:
  /// **'Total Sold Value'**
  String get totalSold;

  /// No description provided for @totalTrackedValue.
  ///
  /// In en, this message translates to:
  /// **'Total Tracked Value'**
  String get totalTrackedValue;

  /// No description provided for @watchesTrackedSummary.
  ///
  /// In en, this message translates to:
  /// **'({aTracked}/{bTotal} watches tracked)'**
  String watchesTrackedSummary(Object aTracked, Object bTotal);

  /// No description provided for @averageResale.
  ///
  /// In en, this message translates to:
  /// **'Average Resale %'**
  String get averageResale;

  /// No description provided for @noDataTracked.
  ///
  /// In en, this message translates to:
  /// **'No Data Tracked'**
  String get noDataTracked;

  /// No description provided for @resaleRatio.
  ///
  /// In en, this message translates to:
  /// **'Resale Ratio ='**
  String get resaleRatio;

  /// No description provided for @sizeOfCollection.
  ///
  /// In en, this message translates to:
  /// **'Size of Collection'**
  String get sizeOfCollection;

  /// No description provided for @oldestWatch.
  ///
  /// In en, this message translates to:
  /// **'Oldest Watch'**
  String get oldestWatch;

  /// No description provided for @newestWatch.
  ///
  /// In en, this message translates to:
  /// **'Newest Watch'**
  String get newestWatch;

  /// No description provided for @mostWorn.
  ///
  /// In en, this message translates to:
  /// **'Most Worn'**
  String get mostWorn;

  /// No description provided for @leastWorn.
  ///
  /// In en, this message translates to:
  /// **'Least Worn'**
  String get leastWorn;

  /// No description provided for @wishListCount.
  ///
  /// In en, this message translates to:
  /// **'Wish listed Watches'**
  String get wishListCount;

  /// No description provided for @soldWatches.
  ///
  /// In en, this message translates to:
  /// **'Sold Watches'**
  String get soldWatches;

  /// No description provided for @noPurchaseDatesTracked.
  ///
  /// In en, this message translates to:
  /// **'No purchase dates tracked'**
  String get noPurchaseDatesTracked;

  /// No description provided for @upgradeToProForMoreCharts.
  ///
  /// In en, this message translates to:
  /// **'Upgrade to WristTrack Pro for more charts here...'**
  String get upgradeToProForMoreCharts;

  /// No description provided for @movements.
  ///
  /// In en, this message translates to:
  /// **'Movements'**
  String get movements;

  /// No description provided for @categories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get categories;

  /// No description provided for @dateComplications.
  ///
  /// In en, this message translates to:
  /// **'Date Complications'**
  String get dateComplications;

  /// No description provided for @caseDiameter.
  ///
  /// In en, this message translates to:
  /// **'Case Diameter'**
  String get caseDiameter;

  /// No description provided for @lugWidth.
  ///
  /// In en, this message translates to:
  /// **'Lug Width'**
  String get lugWidth;

  /// No description provided for @lugToLug.
  ///
  /// In en, this message translates to:
  /// **'Lug to Lug'**
  String get lugToLug;

  /// No description provided for @caseThickness.
  ///
  /// In en, this message translates to:
  /// **'Case Thickness'**
  String get caseThickness;

  /// No description provided for @waterResistance.
  ///
  /// In en, this message translates to:
  /// **'Water Resistance'**
  String get waterResistance;

  /// No description provided for @caseMaterials.
  ///
  /// In en, this message translates to:
  /// **'Case Materials'**
  String get caseMaterials;

  /// No description provided for @costPerWear.
  ///
  /// In en, this message translates to:
  /// **'Cost Per Wear'**
  String get costPerWear;

  /// No description provided for @timeInCollectionDays.
  ///
  /// In en, this message translates to:
  /// **'{count} days'**
  String timeInCollectionDays(num count);

  /// No description provided for @timeInCollectionYears.
  ///
  /// In en, this message translates to:
  /// **'{count}+ years'**
  String timeInCollectionYears(num count);

  /// No description provided for @timeInCollectionThreePlusMonths.
  ///
  /// In en, this message translates to:
  /// **'3+ months'**
  String get timeInCollectionThreePlusMonths;

  /// No description provided for @timeInCollectionSixPlusMonths.
  ///
  /// In en, this message translates to:
  /// **'6+ months'**
  String get timeInCollectionSixPlusMonths;

  /// No description provided for @timeInCollectionNinePlusMonths.
  ///
  /// In en, this message translates to:
  /// **'9+ months'**
  String get timeInCollectionNinePlusMonths;

  /// No description provided for @showPaymentOptions.
  ///
  /// In en, this message translates to:
  /// **'Show Payment Options'**
  String get showPaymentOptions;

  /// No description provided for @donateAgain.
  ///
  /// In en, this message translates to:
  /// **'Donate Again'**
  String get donateAgain;

  /// No description provided for @removeAdsMainCopy.
  ///
  /// In en, this message translates to:
  /// **'### Unlock WristTrack Pro\n\nKeep your collection tracking clean and distraction-free. Choose any amount below to remove ads and upgrade to Pro.\n\nYour contribution directly supports ongoing server hosting and active development for future updates.\n\n**Pro Features:**\n\n* 100% ad-free experience\n* Second daily logging reminder\n* Monthly and weekday wear breakdown charts\n* Extended watch metadata and visual metrics\n* Moon Phase display and GMT calculators'**
  String get removeAdsMainCopy;

  /// No description provided for @supporterCopy.
  ///
  /// In en, this message translates to:
  /// **'Thank you for supporting WristTrack!\n\nYour support means a lot and makes it possible for me to continue to develop WristTrack!\n\nIf you\'re enjoying the app please consider telling your friends about it or leave a review to let me know what you like about the app and what else you\'d like to see added to it!\n\nIf you\'d like to continue to support WristTrack additional donations can be made at any time.'**
  String get supporterCopy;

  /// No description provided for @purchaseRestored.
  ///
  /// In en, this message translates to:
  /// **'Purchase Restored'**
  String get purchaseRestored;

  /// No description provided for @youreAdFree.
  ///
  /// In en, this message translates to:
  /// **'You\'re now ad free!'**
  String get youreAdFree;

  /// No description provided for @restoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Restore Failed'**
  String get restoreFailed;

  /// No description provided for @noPurchaseFound.
  ///
  /// In en, this message translates to:
  /// **'No previous or active purchase found for user'**
  String get noPurchaseFound;

  /// No description provided for @restorePurchase.
  ///
  /// In en, this message translates to:
  /// **'Restore Purchase Status'**
  String get restorePurchase;

  /// No description provided for @noOptionsFound.
  ///
  /// In en, this message translates to:
  /// **'No Options Found, try again later'**
  String get noOptionsFound;

  /// No description provided for @supportWristTrack.
  ///
  /// In en, this message translates to:
  /// **'Support WristTrack'**
  String get supportWristTrack;

  /// No description provided for @payWhatYouLike.
  ///
  /// In en, this message translates to:
  /// **'Pay what you like! Choose any option upgrade to WristTrack Pro'**
  String get payWhatYouLike;

  /// No description provided for @noDataRecorded.
  ///
  /// In en, this message translates to:
  /// **'No Data Recorded'**
  String get noDataRecorded;

  /// No description provided for @warning.
  ///
  /// In en, this message translates to:
  /// **'Warning'**
  String get warning;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// No description provided for @noThanks.
  ///
  /// In en, this message translates to:
  /// **'No Thanks'**
  String get noThanks;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @tellMeMore.
  ///
  /// In en, this message translates to:
  /// **'Tell me more'**
  String get tellMeMore;

  /// No description provided for @showMore.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get showMore;

  /// No description provided for @showLess.
  ///
  /// In en, this message translates to:
  /// **'Show less'**
  String get showLess;

  /// No description provided for @soldSuffix.
  ///
  /// In en, this message translates to:
  /// **'(Sold)'**
  String get soldSuffix;

  /// No description provided for @retiredSuffix.
  ///
  /// In en, this message translates to:
  /// **'(Retired)'**
  String get retiredSuffix;

  /// No description provided for @archivedSuffix.
  ///
  /// In en, this message translates to:
  /// **'(Archived)'**
  String get archivedSuffix;

  /// No description provided for @onLoanSuffix.
  ///
  /// In en, this message translates to:
  /// **'(On Loan)'**
  String get onLoanSuffix;

  /// No description provided for @goProTitle.
  ///
  /// In en, this message translates to:
  /// **'Go Pro!'**
  String get goProTitle;

  /// No description provided for @watchColon.
  ///
  /// In en, this message translates to:
  /// **'Watch:'**
  String get watchColon;

  /// No description provided for @deleting.
  ///
  /// In en, this message translates to:
  /// **'Deleting'**
  String get deleting;

  /// No description provided for @errorHeader.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get errorHeader;

  /// No description provided for @dontShowThisMessageAgain.
  ///
  /// In en, this message translates to:
  /// **'Don\'t show this message again'**
  String get dontShowThisMessageAgain;

  /// No description provided for @success.
  ///
  /// In en, this message translates to:
  /// **'Success!'**
  String get success;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @notWornYet.
  ///
  /// In en, this message translates to:
  /// **'Not worn yet'**
  String get notWornYet;

  /// No description provided for @lastWornDate.
  ///
  /// In en, this message translates to:
  /// **'Last worn: {shortDate}'**
  String lastWornDate(Object shortDate);

  /// No description provided for @wearCount.
  ///
  /// In en, this message translates to:
  /// **'Worn {count} times'**
  String wearCount(num count);

  /// No description provided for @notRecorded.
  ///
  /// In en, this message translates to:
  /// **'Not Recorded'**
  String get notRecorded;

  /// No description provided for @soldDetails.
  ///
  /// In en, this message translates to:
  /// **'Sold on {shortDate} \nfor {price}'**
  String soldDetails(Object price, Object shortDate);

  /// No description provided for @countDownNA.
  ///
  /// In en, this message translates to:
  /// **'Countdown: N/A'**
  String get countDownNA;

  /// No description provided for @dueInXDays.
  ///
  /// In en, this message translates to:
  /// **'Due: {nDays}'**
  String dueInXDays(Object nDays);

  /// No description provided for @overdueXDays.
  ///
  /// In en, this message translates to:
  /// **'Overdue: {nDays}'**
  String overdueXDays(Object nDays);

  /// No description provided for @basic.
  ///
  /// In en, this message translates to:
  /// **'Basic'**
  String get basic;

  /// No description provided for @advanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get advanced;

  /// No description provided for @na.
  ///
  /// In en, this message translates to:
  /// **'N/A'**
  String get na;

  /// No description provided for @schedule.
  ///
  /// In en, this message translates to:
  /// **'Every {nYears}'**
  String schedule(Object nYears);

  /// No description provided for @meters.
  ///
  /// In en, this message translates to:
  /// **'meters'**
  String get meters;

  /// No description provided for @feet.
  ///
  /// In en, this message translates to:
  /// **'feet'**
  String get feet;

  /// No description provided for @backupRestore.
  ///
  /// In en, this message translates to:
  /// **'Backup / Restore Database'**
  String get backupRestore;

  /// No description provided for @altExports.
  ///
  /// In en, this message translates to:
  /// **'Alternative Exports'**
  String get altExports;

  /// No description provided for @dataImport.
  ///
  /// In en, this message translates to:
  /// **'Data Import'**
  String get dataImport;

  /// No description provided for @deleteCollection.
  ///
  /// In en, this message translates to:
  /// **'Delete Collection'**
  String get deleteCollection;

  /// No description provided for @backupRestoreHeader.
  ///
  /// In en, this message translates to:
  /// **'Backup / Restore'**
  String get backupRestoreHeader;

  /// No description provided for @backup.
  ///
  /// In en, this message translates to:
  /// **'Backup'**
  String get backup;

  /// No description provided for @restore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restore;

  /// No description provided for @backupDatabase.
  ///
  /// In en, this message translates to:
  /// **'Backup Database'**
  String get backupDatabase;

  /// No description provided for @restoreDatabase.
  ///
  /// In en, this message translates to:
  /// **'Restore Database'**
  String get restoreDatabase;

  /// No description provided for @pleaseSelectFile.
  ///
  /// In en, this message translates to:
  /// **'Please select backup file'**
  String get pleaseSelectFile;

  /// No description provided for @selectFile.
  ///
  /// In en, this message translates to:
  /// **'Select Backup File'**
  String get selectFile;

  /// No description provided for @fileSelected.
  ///
  /// In en, this message translates to:
  /// **'File selected: '**
  String get fileSelected;

  /// No description provided for @readyToLoad.
  ///
  /// In en, this message translates to:
  /// **'Ready to load'**
  String get readyToLoad;

  /// No description provided for @restoreFromBackup.
  ///
  /// In en, this message translates to:
  /// **'Restore from Backup'**
  String get restoreFromBackup;

  /// No description provided for @backupWatchImages.
  ///
  /// In en, this message translates to:
  /// **'Backup Watch Images'**
  String get backupWatchImages;

  /// No description provided for @simpleExtractButton.
  ///
  /// In en, this message translates to:
  /// **'Simple Extract (CSV)'**
  String get simpleExtractButton;

  /// No description provided for @detailedExtractButton.
  ///
  /// In en, this message translates to:
  /// **'Detailed Extract (CSV)'**
  String get detailedExtractButton;

  /// No description provided for @wristTrackProFeature.
  ///
  /// In en, this message translates to:
  /// **'WristTrack Pro Feature'**
  String get wristTrackProFeature;

  /// No description provided for @proFeature.
  ///
  /// In en, this message translates to:
  /// **'Pro Feature'**
  String get proFeature;

  /// No description provided for @track.
  ///
  /// In en, this message translates to:
  /// **'Track'**
  String get track;

  /// No description provided for @trackWear.
  ///
  /// In en, this message translates to:
  /// **'Track Wear'**
  String get trackWear;

  /// No description provided for @removeWear.
  ///
  /// In en, this message translates to:
  /// **'Remove Wear'**
  String get removeWear;

  /// No description provided for @removeDate.
  ///
  /// In en, this message translates to:
  /// **'Remove Date'**
  String get removeDate;

  /// No description provided for @date.
  ///
  /// In en, this message translates to:
  /// **'Date:'**
  String get date;

  /// No description provided for @pickWatch.
  ///
  /// In en, this message translates to:
  /// **'Pick Watch'**
  String get pickWatch;

  /// No description provided for @pleaseSelectAWatch.
  ///
  /// In en, this message translates to:
  /// **'Please select a watch'**
  String get pleaseSelectAWatch;

  /// No description provided for @searchByName.
  ///
  /// In en, this message translates to:
  /// **'Search by watch name'**
  String get searchByName;

  /// No description provided for @deleteWear.
  ///
  /// In en, this message translates to:
  /// **'Delete Wear Record'**
  String get deleteWear;

  /// No description provided for @deleteFromCalendar.
  ///
  /// In en, this message translates to:
  /// **'Delete Wear from Calendar'**
  String get deleteFromCalendar;

  /// No description provided for @addWearToCalendar.
  ///
  /// In en, this message translates to:
  /// **'Add Wear to Calendar'**
  String get addWearToCalendar;

  /// No description provided for @serviceDue.
  ///
  /// In en, this message translates to:
  /// **'Service Due'**
  String get serviceDue;

  /// No description provided for @warrantyExpires.
  ///
  /// In en, this message translates to:
  /// **'Warranty Expires'**
  String get warrantyExpires;

  /// No description provided for @deliveryExpected.
  ///
  /// In en, this message translates to:
  /// **'delivery expected'**
  String get deliveryExpected;

  /// No description provided for @longPressToAddRemove.
  ///
  /// In en, this message translates to:
  /// **'Long press to add/remove wear dates'**
  String get longPressToAddRemove;

  /// No description provided for @tapToAddMultipleDates.
  ///
  /// In en, this message translates to:
  /// **'Tap here to add multiple dates'**
  String get tapToAddMultipleDates;

  /// No description provided for @deleteDate.
  ///
  /// In en, this message translates to:
  /// **'Delete Date'**
  String get deleteDate;

  /// No description provided for @watchWorn.
  ///
  /// In en, this message translates to:
  /// **'{watchName} worn'**
  String watchWorn(Object watchName);

  /// No description provided for @noDatesForWatch.
  ///
  /// In en, this message translates to:
  /// **'No dates recorded for this watch.'**
  String get noDatesForWatch;

  /// No description provided for @allDatesWorn.
  ///
  /// In en, this message translates to:
  /// **'All dates worn'**
  String get allDatesWorn;

  /// No description provided for @selectDatesToAdd.
  ///
  /// In en, this message translates to:
  /// **'Select Dates to Add'**
  String get selectDatesToAdd;

  /// No description provided for @selectionMode.
  ///
  /// In en, this message translates to:
  /// **'Selection Mode'**
  String get selectionMode;

  /// No description provided for @rangeDefinition.
  ///
  /// In en, this message translates to:
  /// **'Range (select start and end of range)'**
  String get rangeDefinition;

  /// No description provided for @individualSelectionDefinition.
  ///
  /// In en, this message translates to:
  /// **'Individual (pick multiple dates)'**
  String get individualSelectionDefinition;

  /// No description provided for @thereWasAProblemWithSomeDates.
  ///
  /// In en, this message translates to:
  /// **'There was a problem with some of the dates'**
  String get thereWasAProblemWithSomeDates;

  /// No description provided for @dateAlreadyExists.
  ///
  /// In en, this message translates to:
  /// **'Date already exists'**
  String get dateAlreadyExists;

  /// No description provided for @dateIsInTheFuture.
  ///
  /// In en, this message translates to:
  /// **'Date is in the future'**
  String get dateIsInTheFuture;

  /// No description provided for @watchAccuracy.
  ///
  /// In en, this message translates to:
  /// **'Watch Accuracy'**
  String get watchAccuracy;

  /// No description provided for @accuracyTracker.
  ///
  /// In en, this message translates to:
  /// **'Accuracy Tracker'**
  String get accuracyTracker;

  /// No description provided for @timeSynced.
  ///
  /// In en, this message translates to:
  /// **'Time synced with server: \n{timeStamp}'**
  String timeSynced(Object timeStamp);

  /// No description provided for @showAccuracyResultsOptions.
  ///
  /// In en, this message translates to:
  /// **'Show results in seconds per:'**
  String get showAccuracyResultsOptions;

  /// No description provided for @baseLineMeasurement.
  ///
  /// In en, this message translates to:
  /// **'Baseline measurement:'**
  String get baseLineMeasurement;

  /// No description provided for @setBaseLineGuide.
  ///
  /// In en, this message translates to:
  /// **'Set a new baseline if you\'ve just set the time of your watch'**
  String get setBaseLineGuide;

  /// No description provided for @lastBaseLine.
  ///
  /// In en, this message translates to:
  /// **'Last Baseline: {timeStamp}'**
  String lastBaseLine(Object timeStamp);

  /// No description provided for @addCheckPoint.
  ///
  /// In en, this message translates to:
  /// **'Add Checkpoint:'**
  String get addCheckPoint;

  /// No description provided for @seconds.
  ///
  /// In en, this message translates to:
  /// **'Seconds:'**
  String get seconds;

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'Saved!'**
  String get saved;

  /// No description provided for @record.
  ///
  /// In en, this message translates to:
  /// **'Record'**
  String get record;

  /// No description provided for @records.
  ///
  /// In en, this message translates to:
  /// **'Records'**
  String get records;

  /// No description provided for @baseLine.
  ///
  /// In en, this message translates to:
  /// **'Baseline'**
  String get baseLine;

  /// No description provided for @result.
  ///
  /// In en, this message translates to:
  /// **'Result'**
  String get result;

  /// No description provided for @noRecordsTracked.
  ///
  /// In en, this message translates to:
  /// **'No records tracked'**
  String get noRecordsTracked;

  /// No description provided for @measurementInProgress.
  ///
  /// In en, this message translates to:
  /// **'Measurement in progress...'**
  String get measurementInProgress;

  /// No description provided for @noRateFound.
  ///
  /// In en, this message translates to:
  /// **'No rate found'**
  String get noRateFound;

  /// No description provided for @systemTimeInUse.
  ///
  /// In en, this message translates to:
  /// **'... system time in use'**
  String get systemTimeInUse;

  /// No description provided for @accuracyHelpTextIntro.
  ///
  /// In en, this message translates to:
  /// **'Track your watches accuracy by creating checkpoints - WristTrack can then compare the change in the time on your watch to the change in time from the atomic clock and calculate if it is gaining or losing time\n\n'**
  String get accuracyHelpTextIntro;

  /// No description provided for @accuracyHelpTextBaselines.
  ///
  /// In en, this message translates to:
  /// **'**Baselines**\n\nWhen you set a checkpoint as a baseline, all following measurements will be compared to it. You should set a new baseline any time you have manually adjusted your watch since the last baseline.\n\nIf you have no records saved, the first result is always tagged as a baseline record.\n\n'**
  String get accuracyHelpTextBaselines;

  /// No description provided for @accuracyHelpTextAddAMeasurement.
  ///
  /// In en, this message translates to:
  /// **'**Capturing a Measurement**\n\nTo capture a data point, set the time value under \'add checkpoint\' to match your watch is going to be (it defaults to a minute ahead) and then press the \'00 seconds\' button when the seconds hand reaches twelve o\'clock. Alternatively, set the time to match your watch and use the \'15/30/45 seconds\' buttons when the seconds hand passes those to capture the timestamp.\n\nThe times captured will then appear in the \'Records\' section below, along with an accuracy calculated since the last baseline record (no accuracy value shows for baselines).\n\n'**
  String get accuracyHelpTextAddAMeasurement;

  /// No description provided for @accuracyHelpTextDeletingARecord.
  ///
  /// In en, this message translates to:
  /// **'**Deleting a Record**\n\nIf you capture a record in error, it can be deleted by swiping it away from right to left in the \'Records\' list.\n\n'**
  String get accuracyHelpTextDeletingARecord;

  /// No description provided for @accuracyHelpTextWhenToCapture.
  ///
  /// In en, this message translates to:
  /// **'**When to capture records**\n\nThe longer you track the watch from the baseline measurement, the more accurate the results are likely to be (as the small delays when pressing buttons become less prominent). As a guide, it\'s useful to leave 12-24 hours between measurements.\n\n'**
  String get accuracyHelpTextWhenToCapture;

  /// No description provided for @accuracyHelpTextOutro.
  ///
  /// In en, this message translates to:
  /// **'_*You can re-open this information box at any time by pressing the question mark in the top right of the page*_\n\n '**
  String get accuracyHelpTextOutro;

  /// No description provided for @secondsPerUnit.
  ///
  /// In en, this message translates to:
  /// **'seconds/{rateUnit}'**
  String secondsPerUnit(Object rateUnit);

  /// No description provided for @servicingTab.
  ///
  /// In en, this message translates to:
  /// **'Servicing'**
  String get servicingTab;

  /// No description provided for @warrantyTab.
  ///
  /// In en, this message translates to:
  /// **'Warranty'**
  String get warrantyTab;

  /// No description provided for @helpTab.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get helpTab;

  /// No description provided for @nextServiceBy.
  ///
  /// In en, this message translates to:
  /// **'Next Service by: {timeStamp}'**
  String nextServiceBy(Object timeStamp);

  /// No description provided for @warrantyExpiresOn.
  ///
  /// In en, this message translates to:
  /// **'Warranty Expires on: {timeStamp}'**
  String warrantyExpiresOn(Object timeStamp);

  /// No description provided for @emptyServiceText.
  ///
  /// In en, this message translates to:
  /// **'No Service Data to show\n\nTo populate a service schedule add purchase dates, service dates and service intervals to your watches.\n\n'**
  String get emptyServiceText;

  /// No description provided for @emptyWarrantyText.
  ///
  /// In en, this message translates to:
  /// **'No Warranty Data to show\n\nTo populate a warranty expiry schedule, add warranty end date values to your watches.\n'**
  String get emptyWarrantyText;

  /// No description provided for @serviceScheduleHelpText.
  ///
  /// In en, this message translates to:
  /// **'Service and Warranty schedule\n\n This page allows you to view a schedule of tracked service dates (calculated based on dates and frequencies tracked in your watch collection), and warranty end dates, based on the manually input warranty end date field for watches.\n'**
  String get serviceScheduleHelpText;

  /// No description provided for @pass.
  ///
  /// In en, this message translates to:
  /// **'Pass'**
  String get pass;

  /// No description provided for @fail.
  ///
  /// In en, this message translates to:
  /// **'Fail'**
  String get fail;

  /// No description provided for @partialPass.
  ///
  /// In en, this message translates to:
  /// **'Partial Pass'**
  String get partialPass;

  /// No description provided for @duplicateFound.
  ///
  /// In en, this message translates to:
  /// **'Duplicate Found'**
  String get duplicateFound;

  /// No description provided for @uploadSkipped.
  ///
  /// In en, this message translates to:
  /// **'Skipped'**
  String get uploadSkipped;

  /// No description provided for @successSubtitle.
  ///
  /// In en, this message translates to:
  /// **'All Watch fields successfully validated'**
  String get successSubtitle;

  /// No description provided for @failureSubtitle.
  ///
  /// In en, this message translates to:
  /// **'This watch record cannot be uploaded. The Watch manufacturer or model cannot be determined.'**
  String get failureSubtitle;

  /// No description provided for @partialPassSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Some fields are failing validation and will be ignored if not corrected'**
  String get partialPassSubtitle;

  /// No description provided for @duplicateFoundSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A matching Make & Model already exists in your collection. Choose whether to merge or create a new watch.'**
  String get duplicateFoundSubtitle;

  /// No description provided for @uploadSkippedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'This watch will be skipped and not imported'**
  String get uploadSkippedSubtitle;

  /// No description provided for @clockwise.
  ///
  /// In en, this message translates to:
  /// **'Clockwise'**
  String get clockwise;

  /// No description provided for @counterClockwise.
  ///
  /// In en, this message translates to:
  /// **'Counter-Clockwise'**
  String get counterClockwise;

  /// No description provided for @both.
  ///
  /// In en, this message translates to:
  /// **'Both'**
  String get both;

  /// No description provided for @dateComplicationsDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get dateComplicationsDate;

  /// No description provided for @dateComplicationsNoDate.
  ///
  /// In en, this message translates to:
  /// **'No Date'**
  String get dateComplicationsNoDate;

  /// No description provided for @dateComplicationsDayDate.
  ///
  /// In en, this message translates to:
  /// **'Day-Date'**
  String get dateComplicationsDayDate;

  /// No description provided for @dateComplicationsPointerDate.
  ///
  /// In en, this message translates to:
  /// **'Pointer Date'**
  String get dateComplicationsPointerDate;

  /// No description provided for @dateComplicationsPointerDayDate.
  ///
  /// In en, this message translates to:
  /// **'Pointer Day-Date'**
  String get dateComplicationsPointerDayDate;

  /// No description provided for @dateComplicationsSubDialDate.
  ///
  /// In en, this message translates to:
  /// **'Sub-Dial Date'**
  String get dateComplicationsSubDialDate;

  /// No description provided for @dateComplicationsSubDialDayDate.
  ///
  /// In en, this message translates to:
  /// **'Sub-Dial Day-Date'**
  String get dateComplicationsSubDialDayDate;

  /// No description provided for @dateComplicationsPerpetualDate.
  ///
  /// In en, this message translates to:
  /// **'Perpetual Date'**
  String get dateComplicationsPerpetualDate;

  /// No description provided for @dateComplicationsDigitalDate.
  ///
  /// In en, this message translates to:
  /// **'Digital Date'**
  String get dateComplicationsDigitalDate;

  /// No description provided for @dateComplicationsBigDate.
  ///
  /// In en, this message translates to:
  /// **'Big Date'**
  String get dateComplicationsBigDate;

  /// No description provided for @emptyWatchboxCopy.
  ///
  /// In en, this message translates to:
  /// **'Your watch-box is currently empty.\n\nPress the red button to add watches to your collection, or click the profile icon in the top right to log in\n\nTo set app preferences, such as preferred language and currency format open the sidebar and select \'Settings\''**
  String get emptyWatchboxCopy;

  /// No description provided for @emptySoldCopy.
  ///
  /// In en, this message translates to:
  /// **'You don\'t have any sold watches in your collection.\n\nYou can mark a watch as sold by editing it\'s status.\n'**
  String get emptySoldCopy;

  /// No description provided for @emptyWishlistCopy.
  ///
  /// In en, this message translates to:
  /// **'You aren\'t tracking any watches in your wishlist.\n\nTo add a watch to your wishlist, create a new watch record and set it\'s status to \'Wishlist\'.\n'**
  String get emptyWishlistCopy;

  /// No description provided for @emptyFavouritesCopy.
  ///
  /// In en, this message translates to:
  /// **'You don\'t have any watches marked as \'favourite\' yet. \n\nTo mark a watch as a favourite adjust the toggle on the watch detail screen.\n'**
  String get emptyFavouritesCopy;

  /// No description provided for @emptyPreOrderCopy.
  ///
  /// In en, this message translates to:
  /// **'You\'re not tracking any watch pre-orders. \n\nTo track a countdown for a pre-ordered watch, create a new watch record with a status of \'pre-ordered\'.'**
  String get emptyPreOrderCopy;

  /// No description provided for @emptyOnLoanCopy.
  ///
  /// In en, this message translates to:
  /// **'You don\'t have any watches marked as \'On Loan\' currently.\n\nYou can mark a watch as on loan by editing its status.'**
  String get emptyOnLoanCopy;

  /// No description provided for @listViewTitle.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get listViewTitle;

  /// No description provided for @gridViewTitle.
  ///
  /// In en, this message translates to:
  /// **'Grid'**
  String get gridViewTitle;

  /// No description provided for @displayOrderTitle.
  ///
  /// In en, this message translates to:
  /// **'Display Order:'**
  String get displayOrderTitle;

  /// No description provided for @inOrderOfEntry.
  ///
  /// In en, this message translates to:
  /// **'In order of entry'**
  String get inOrderOfEntry;

  /// No description provided for @inReverseOrderOfEntry.
  ///
  /// In en, this message translates to:
  /// **'In reverse order of entry'**
  String get inReverseOrderOfEntry;

  /// No description provided for @azByManufacturer.
  ///
  /// In en, this message translates to:
  /// **'A-Z by manufacturer'**
  String get azByManufacturer;

  /// No description provided for @zaByManufacturer.
  ///
  /// In en, this message translates to:
  /// **'Z-A by manufacturer'**
  String get zaByManufacturer;

  /// No description provided for @orderByMostWorn.
  ///
  /// In en, this message translates to:
  /// **'Order by most worn'**
  String get orderByMostWorn;

  /// No description provided for @orderByLastWornDate.
  ///
  /// In en, this message translates to:
  /// **'Order by last worn date'**
  String get orderByLastWornDate;

  /// No description provided for @showLastWornDateOption.
  ///
  /// In en, this message translates to:
  /// **'Show last worn dates'**
  String get showLastWornDateOption;

  /// No description provided for @showWearCountOption.
  ///
  /// In en, this message translates to:
  /// **'Show wear counts'**
  String get showWearCountOption;

  /// No description provided for @showWearFrequencyOption.
  ///
  /// In en, this message translates to:
  /// **'Show wear frequency'**
  String get showWearFrequencyOption;

  /// No description provided for @enableShrinkOnScroll.
  ///
  /// In en, this message translates to:
  /// **'Enable shrink-on-scroll animation'**
  String get enableShrinkOnScroll;

  /// No description provided for @watchNamePurchased.
  ///
  /// In en, this message translates to:
  /// **'{watchName} purchased'**
  String watchNamePurchased(Object watchName);

  /// No description provided for @watchNameSold.
  ///
  /// In en, this message translates to:
  /// **'{watchName} sold'**
  String watchNameSold(Object watchName);

  /// No description provided for @watchNamePreOrderDue.
  ///
  /// In en, this message translates to:
  /// **'{watchName} pre-order due'**
  String watchNamePreOrderDue(Object watchName);

  /// No description provided for @watchNamePreOrderWasDue.
  ///
  /// In en, this message translates to:
  /// **'{watchName} pre-order was due'**
  String watchNamePreOrderWasDue(Object watchName);

  /// No description provided for @watchNameLastServiced.
  ///
  /// In en, this message translates to:
  /// **'{watchName} last serviced'**
  String watchNameLastServiced(Object watchName);

  /// No description provided for @watchNameNextService.
  ///
  /// In en, this message translates to:
  /// **'{watchName} next service due'**
  String watchNameNextService(Object watchName);

  /// No description provided for @watchNameServiceWasDue.
  ///
  /// In en, this message translates to:
  /// **'{watchName} service was due'**
  String watchNameServiceWasDue(Object watchName);

  /// No description provided for @watchNameWarrantyExpires.
  ///
  /// In en, this message translates to:
  /// **'{watchName} warranty expires'**
  String watchNameWarrantyExpires(Object watchName);

  /// No description provided for @watchNameWarrantyExpired.
  ///
  /// In en, this message translates to:
  /// **'{watchName} warranty expired'**
  String watchNameWarrantyExpired(Object watchName);

  /// No description provided for @timelineSettings.
  ///
  /// In en, this message translates to:
  /// **'Timeline Settings'**
  String get timelineSettings;

  /// No description provided for @orderAscending.
  ///
  /// In en, this message translates to:
  /// **'Order: Ascending.'**
  String get orderAscending;

  /// No description provided for @orderDescending.
  ///
  /// In en, this message translates to:
  /// **'Order: Descending.'**
  String get orderDescending;

  /// No description provided for @showWatchesPurchased.
  ///
  /// In en, this message translates to:
  /// **'Show watches purchased.'**
  String get showWatchesPurchased;

  /// No description provided for @showWatchesSold.
  ///
  /// In en, this message translates to:
  /// **'Show watches sold.'**
  String get showWatchesSold;

  /// No description provided for @showPreOrderDueDates.
  ///
  /// In en, this message translates to:
  /// **'Show pre-order due dates.'**
  String get showPreOrderDueDates;

  /// No description provided for @showLastServicedDates.
  ///
  /// In en, this message translates to:
  /// **'Show last serviced dates.'**
  String get showLastServicedDates;

  /// No description provided for @showNextServiceDates.
  ///
  /// In en, this message translates to:
  /// **'Show next service dates.'**
  String get showNextServiceDates;

  /// No description provided for @showWarrantyEndDates.
  ///
  /// In en, this message translates to:
  /// **'Show warranty end dates.'**
  String get showWarrantyEndDates;

  /// No description provided for @timelineEmptyData.
  ///
  /// In en, this message translates to:
  /// **'No data was found to display.\n\nAdd dates to the \'schedule\' tab for your watches to populate your timeline.'**
  String get timelineEmptyData;

  /// No description provided for @scheduleViewTitle.
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get scheduleViewTitle;

  /// No description provided for @timelinePlaceholderText.
  ///
  /// In en, this message translates to:
  /// **'Timeline view coming soon.'**
  String get timelinePlaceholderText;

  /// No description provided for @noWatchWornOnDay.
  ///
  /// In en, this message translates to:
  /// **'No watch worn'**
  String get noWatchWornOnDay;

  /// Empty state shown on the calendar timeline tab when no watches were worn in the selected year
  ///
  /// In en, this message translates to:
  /// **'No watches worn in {year}.'**
  String noWatchesWornInYear(int year);

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get privacyPolicy;

  /// No description provided for @termsAndConditions.
  ///
  /// In en, this message translates to:
  /// **'Terms & Conditions'**
  String get termsAndConditions;

  /// No description provided for @privacySettings.
  ///
  /// In en, this message translates to:
  /// **'Privacy Settings'**
  String get privacySettings;

  /// No description provided for @privacySettingsUpdated.
  ///
  /// In en, this message translates to:
  /// **'Your Privacy choices have been updated'**
  String get privacySettingsUpdated;

  /// No description provided for @privacyError.
  ///
  /// In en, this message translates to:
  /// **'An error occurred whilst attempting to update privacy settings - please try again'**
  String get privacyError;

  /// No description provided for @anAppForEnthusiasts.
  ///
  /// In en, this message translates to:
  /// **'An app for watch enthusiasts. \nSwipe to learn what WristTrack can do...'**
  String get anAppForEnthusiasts;

  /// No description provided for @yourDigitalWatchbox.
  ///
  /// In en, this message translates to:
  /// **'Your Digital Watchbox'**
  String get yourDigitalWatchbox;

  /// No description provided for @recordAllYourWatches.
  ///
  /// In en, this message translates to:
  /// **'Record all your watches - quickly search, re-organise or get a random pick'**
  String get recordAllYourWatches;

  /// No description provided for @trackTheDetail.
  ///
  /// In en, this message translates to:
  /// **'Track The Detail'**
  String get trackTheDetail;

  /// No description provided for @categoriseAndCaptureTheDetails.
  ///
  /// In en, this message translates to:
  /// **'Categorise and capture the particulars of your watches, or add your own notes'**
  String get categoriseAndCaptureTheDetails;

  /// No description provided for @analyseTheData.
  ///
  /// In en, this message translates to:
  /// **'Analyse The Data'**
  String get analyseTheData;

  /// No description provided for @getInsightsWithDataAndCharts.
  ///
  /// In en, this message translates to:
  /// **'Get insights into your collection through data and charts'**
  String get getInsightsWithDataAndCharts;

  /// No description provided for @letsGo.
  ///
  /// In en, this message translates to:
  /// **'Let\'s go!'**
  String get letsGo;

  /// No description provided for @skip.
  ///
  /// In en, this message translates to:
  /// **'SKIP'**
  String get skip;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'NEXT'**
  String get next;

  /// No description provided for @primaryImage.
  ///
  /// In en, this message translates to:
  /// **'Primary Image'**
  String get primaryImage;

  /// No description provided for @updateImage.
  ///
  /// In en, this message translates to:
  /// **'Update Image'**
  String get updateImage;

  /// No description provided for @deleteImage.
  ///
  /// In en, this message translates to:
  /// **'Delete Image'**
  String get deleteImage;

  /// No description provided for @imageBottomSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'{watchName}\nImage {count}'**
  String imageBottomSheetTitle(Object count, Object watchName);

  /// No description provided for @takeWithCamera.
  ///
  /// In en, this message translates to:
  /// **'Take with Camera'**
  String get takeWithCamera;

  /// No description provided for @selectFromGallery.
  ///
  /// In en, this message translates to:
  /// **'Select from Gallery'**
  String get selectFromGallery;

  /// No description provided for @cropImage.
  ///
  /// In en, this message translates to:
  /// **'Crop Image'**
  String get cropImage;

  /// No description provided for @longPressToEditOrDelete.
  ///
  /// In en, this message translates to:
  /// **'Long press to edit or delete'**
  String get longPressToEditOrDelete;

  /// No description provided for @watchGallery.
  ///
  /// In en, this message translates to:
  /// **'{watchName} Photos'**
  String watchGallery(Object watchName);

  /// No description provided for @galleryTitle.
  ///
  /// In en, this message translates to:
  /// **'Watch Gallery'**
  String get galleryTitle;

  /// No description provided for @galleryEmptyFilterReturn.
  ///
  /// In en, this message translates to:
  /// **'No Images were found for this filter'**
  String get galleryEmptyFilterReturn;

  /// No description provided for @galleryError.
  ///
  /// In en, this message translates to:
  /// **'An error occurred: {error}'**
  String galleryError(Object error);

  /// No description provided for @galleryCollectionTab.
  ///
  /// In en, this message translates to:
  /// **'Collection Watches'**
  String get galleryCollectionTab;

  /// No description provided for @galleryArchivedTab.
  ///
  /// In en, this message translates to:
  /// **'Archived Watches'**
  String get galleryArchivedTab;

  /// No description provided for @galleryWishlistedWatchesTab.
  ///
  /// In en, this message translates to:
  /// **'Wishlisted Watches'**
  String get galleryWishlistedWatchesTab;

  /// No description provided for @galleryEverythingTab.
  ///
  /// In en, this message translates to:
  /// **'Everything'**
  String get galleryEverythingTab;

  /// No description provided for @notRecordedBrackets.
  ///
  /// In en, this message translates to:
  /// **'(Not recorded)'**
  String get notRecordedBrackets;

  /// No description provided for @gallerySubHeaderInCollection.
  ///
  /// In en, this message translates to:
  /// **'{watchStatus} - {returnText}'**
  String gallerySubHeaderInCollection(Object returnText, Object watchStatus);

  /// No description provided for @gallerySubHeaderSold.
  ///
  /// In en, this message translates to:
  /// **'{watchStatus}\nSold on: {shortDate}'**
  String gallerySubHeaderSold(Object shortDate, Object watchStatus);

  /// No description provided for @gallerySubHeaderPreOrder.
  ///
  /// In en, this message translates to:
  /// **'{watchStatus}\nDue date: {shortDate}'**
  String gallerySubHeaderPreOrder(Object shortDate, Object watchStatus);

  /// No description provided for @currencyOptionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Currency Options'**
  String get currencyOptionsTitle;

  /// No description provided for @currencyOptionsGuideText.
  ///
  /// In en, this message translates to:
  /// **'WristTrack can track values of watches and collections, and in places will display these in a currency format of your choosing.\n\n,Note: All watch values should be saved in the same currency to enable accurate calculations.'**
  String get currencyOptionsGuideText;

  /// No description provided for @currencyPleaseSelect.
  ///
  /// In en, this message translates to:
  /// **'Please select your preferred currency layout:'**
  String get currencyPleaseSelect;

  /// No description provided for @currencyExample.
  ///
  /// In en, this message translates to:
  /// **'Example output'**
  String get currencyExample;

  /// No description provided for @currencyAdditionRequest.
  ///
  /// In en, this message translates to:
  /// **'Something missing? Please contact the developer to make a request!'**
  String get currencyAdditionRequest;

  /// No description provided for @currencySterling.
  ///
  /// In en, this message translates to:
  /// **'British Pound'**
  String get currencySterling;

  /// No description provided for @currencyEuroIreland.
  ///
  /// In en, this message translates to:
  /// **'Euro (Ireland)'**
  String get currencyEuroIreland;

  /// No description provided for @currencyIndianRupee.
  ///
  /// In en, this message translates to:
  /// **'Indian Rupee'**
  String get currencyIndianRupee;

  /// No description provided for @currencyUSDollar.
  ///
  /// In en, this message translates to:
  /// **'US Dollar'**
  String get currencyUSDollar;

  /// No description provided for @currencyYen.
  ///
  /// In en, this message translates to:
  /// **'Japanese Yen'**
  String get currencyYen;

  /// No description provided for @currencyEuroTrailing.
  ///
  /// In en, this message translates to:
  /// **'Euro (trailing icon)'**
  String get currencyEuroTrailing;

  /// No description provided for @currencyEuroLeading.
  ///
  /// In en, this message translates to:
  /// **'Euro (leading icon)'**
  String get currencyEuroLeading;

  /// No description provided for @currencySwissFranc.
  ///
  /// In en, this message translates to:
  /// **'Swiss Franc'**
  String get currencySwissFranc;

  /// No description provided for @currencyHungarianForint.
  ///
  /// In en, this message translates to:
  /// **'Hungarian Forint'**
  String get currencyHungarianForint;

  /// No description provided for @currencyPolishZloty.
  ///
  /// In en, this message translates to:
  /// **'Polish Zloty'**
  String get currencyPolishZloty;

  /// No description provided for @currencyThaiBaht.
  ///
  /// In en, this message translates to:
  /// **'Thai Baht'**
  String get currencyThaiBaht;

  /// No description provided for @currencyNorwegianKrone.
  ///
  /// In en, this message translates to:
  /// **'Norwegian Krone'**
  String get currencyNorwegianKrone;

  /// No description provided for @currencyCzechKoruna.
  ///
  /// In en, this message translates to:
  /// **'Czech Koruna'**
  String get currencyCzechKoruna;

  /// No description provided for @currencyMalaysianRinggit.
  ///
  /// In en, this message translates to:
  /// **'Malaysian Ringgit'**
  String get currencyMalaysianRinggit;

  /// No description provided for @currencyPhilippinePeso.
  ///
  /// In en, this message translates to:
  /// **'Philippine Peso'**
  String get currencyPhilippinePeso;

  /// No description provided for @currencyKoreanWon.
  ///
  /// In en, this message translates to:
  /// **'Korean Won'**
  String get currencyKoreanWon;

  /// No description provided for @currencyBrazilianReal.
  ///
  /// In en, this message translates to:
  /// **'Brazilian Real'**
  String get currencyBrazilianReal;

  /// No description provided for @currencyDanishKrone.
  ///
  /// In en, this message translates to:
  /// **'Danish Krone'**
  String get currencyDanishKrone;

  /// No description provided for @currencySwedishKrona.
  ///
  /// In en, this message translates to:
  /// **'Swedish Krona'**
  String get currencySwedishKrona;

  /// No description provided for @currencyCanadianDollar.
  ///
  /// In en, this message translates to:
  /// **'Canadian Dollar'**
  String get currencyCanadianDollar;

  /// No description provided for @currencyTurkishLira.
  ///
  /// In en, this message translates to:
  /// **'Turkish Lira'**
  String get currencyTurkishLira;

  /// No description provided for @currencySaudiRiyal.
  ///
  /// In en, this message translates to:
  /// **'Saudi Riyal'**
  String get currencySaudiRiyal;

  /// No description provided for @caseMaterialNotEntered.
  ///
  /// In en, this message translates to:
  /// **'Not Entered'**
  String get caseMaterialNotEntered;

  /// No description provided for @caseMaterialSteel.
  ///
  /// In en, this message translates to:
  /// **'Steel'**
  String get caseMaterialSteel;

  /// No description provided for @caseMaterialTitanium.
  ///
  /// In en, this message translates to:
  /// **'Titanium'**
  String get caseMaterialTitanium;

  /// No description provided for @caseMaterialGold.
  ///
  /// In en, this message translates to:
  /// **'Gold'**
  String get caseMaterialGold;

  /// No description provided for @caseMaterialWhiteGold.
  ///
  /// In en, this message translates to:
  /// **'White Gold'**
  String get caseMaterialWhiteGold;

  /// No description provided for @caseMaterialTwoTone.
  ///
  /// In en, this message translates to:
  /// **'Two-Tone'**
  String get caseMaterialTwoTone;

  /// No description provided for @caseMaterialPlatinum.
  ///
  /// In en, this message translates to:
  /// **'Platinum'**
  String get caseMaterialPlatinum;

  /// No description provided for @caseMaterialBronze.
  ///
  /// In en, this message translates to:
  /// **'Bronze'**
  String get caseMaterialBronze;

  /// No description provided for @caseMaterialCeramic.
  ///
  /// In en, this message translates to:
  /// **'Ceramic'**
  String get caseMaterialCeramic;

  /// No description provided for @caseMaterialCarbon.
  ///
  /// In en, this message translates to:
  /// **'Carbon'**
  String get caseMaterialCarbon;

  /// No description provided for @caseMaterialResin.
  ///
  /// In en, this message translates to:
  /// **'Resin'**
  String get caseMaterialResin;

  /// No description provided for @caseMaterialPlastic.
  ///
  /// In en, this message translates to:
  /// **'Plastic'**
  String get caseMaterialPlastic;

  /// No description provided for @caseMaterialOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get caseMaterialOther;

  /// No description provided for @caseMaterialPVDDLC.
  ///
  /// In en, this message translates to:
  /// **'PVD/DLC Steel'**
  String get caseMaterialPVDDLC;

  /// No description provided for @caseMaterialTungsten.
  ///
  /// In en, this message translates to:
  /// **'Tungsten'**
  String get caseMaterialTungsten;

  /// No description provided for @notSelected.
  ///
  /// In en, this message translates to:
  /// **'Not Selected'**
  String get notSelected;

  /// No description provided for @categoryDiver.
  ///
  /// In en, this message translates to:
  /// **'Diver'**
  String get categoryDiver;

  /// No description provided for @categorySports.
  ///
  /// In en, this message translates to:
  /// **'Sports'**
  String get categorySports;

  /// No description provided for @categoryFlight.
  ///
  /// In en, this message translates to:
  /// **'Flight'**
  String get categoryFlight;

  /// No description provided for @categoryField.
  ///
  /// In en, this message translates to:
  /// **'Field'**
  String get categoryField;

  /// No description provided for @categoryDress.
  ///
  /// In en, this message translates to:
  /// **'Dress'**
  String get categoryDress;

  /// No description provided for @categoryTool.
  ///
  /// In en, this message translates to:
  /// **'Tool'**
  String get categoryTool;

  /// No description provided for @categoryChronograph.
  ///
  /// In en, this message translates to:
  /// **'Chronograph'**
  String get categoryChronograph;

  /// No description provided for @categoryTravel.
  ///
  /// In en, this message translates to:
  /// **'Travel'**
  String get categoryTravel;

  /// No description provided for @categoryDigital.
  ///
  /// In en, this message translates to:
  /// **'Digital'**
  String get categoryDigital;

  /// No description provided for @categoryGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get categoryGeneral;

  /// No description provided for @categoryCasual.
  ///
  /// In en, this message translates to:
  /// **'Casual'**
  String get categoryCasual;

  /// No description provided for @categorySmartWatch.
  ///
  /// In en, this message translates to:
  /// **'Smart Watch'**
  String get categorySmartWatch;

  /// No description provided for @categoryLuxury.
  ///
  /// In en, this message translates to:
  /// **'Luxury'**
  String get categoryLuxury;

  /// No description provided for @notEntered.
  ///
  /// In en, this message translates to:
  /// **'Not Entered'**
  String get notEntered;

  /// No description provided for @movementMechanicalManual.
  ///
  /// In en, this message translates to:
  /// **'Mechanical - Manual'**
  String get movementMechanicalManual;

  /// No description provided for @movementMechanicalAutomatic.
  ///
  /// In en, this message translates to:
  /// **'Mechanical - Automatic'**
  String get movementMechanicalAutomatic;

  /// No description provided for @movementAnalogueQuartz.
  ///
  /// In en, this message translates to:
  /// **'Analogue Quartz'**
  String get movementAnalogueQuartz;

  /// No description provided for @movementDigitalQuartz.
  ///
  /// In en, this message translates to:
  /// **'Digital Quartz'**
  String get movementDigitalQuartz;

  /// No description provided for @movementAnaDigiQuartz.
  ///
  /// In en, this message translates to:
  /// **'Ana-Digi Quartz'**
  String get movementAnaDigiQuartz;

  /// No description provided for @movementKinetic.
  ///
  /// In en, this message translates to:
  /// **'Kinetic'**
  String get movementKinetic;

  /// No description provided for @movementMechaQuartz.
  ///
  /// In en, this message translates to:
  /// **'Mecha-Quartz'**
  String get movementMechaQuartz;

  /// No description provided for @movementSmartWatch.
  ///
  /// In en, this message translates to:
  /// **'Smartwatch'**
  String get movementSmartWatch;

  /// No description provided for @movementTourbillon.
  ///
  /// In en, this message translates to:
  /// **'Tourbillon'**
  String get movementTourbillon;

  /// No description provided for @movementSolarQuartz.
  ///
  /// In en, this message translates to:
  /// **'Solar Quartz'**
  String get movementSolarQuartz;

  /// No description provided for @movementTuningFork.
  ///
  /// In en, this message translates to:
  /// **'Tuning Fork'**
  String get movementTuningFork;

  /// No description provided for @other.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get other;

  /// No description provided for @movementSpringDrive.
  ///
  /// In en, this message translates to:
  /// **'Spring Drive'**
  String get movementSpringDrive;

  /// No description provided for @archiveScreenTitle.
  ///
  /// In en, this message translates to:
  /// **'Archived Watches'**
  String get archiveScreenTitle;

  /// No description provided for @archiveEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Your Archive is currently empty'**
  String get archiveEmptyMessage;

  /// No description provided for @archiveDeleteDialogConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm Delete'**
  String get archiveDeleteDialogConfirmTitle;

  /// No description provided for @archiveDeleteDialogConfirmText.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete {watchName}? This cannot be undone.'**
  String archiveDeleteDialogConfirmText(Object watchName);

  /// No description provided for @archiveRestoreDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Restore Watch'**
  String get archiveRestoreDialogTitle;

  /// No description provided for @archiveRestoreDialogText.
  ///
  /// In en, this message translates to:
  /// **'Do you want to restore {watchName}?'**
  String archiveRestoreDialogText(Object watchName);

  /// No description provided for @archiveRestoreDialogStatusPicker.
  ///
  /// In en, this message translates to:
  /// **'Restore to status:'**
  String get archiveRestoreDialogStatusPicker;

  /// No description provided for @archiveRestoreButtonLabel.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get archiveRestoreButtonLabel;

  /// No description provided for @archiveBackgroundRestoreLabel.
  ///
  /// In en, this message translates to:
  /// **'Restore...'**
  String get archiveBackgroundRestoreLabel;

  /// No description provided for @archiveBackgroundDeleteLabel.
  ///
  /// In en, this message translates to:
  /// **'Deleting...'**
  String get archiveBackgroundDeleteLabel;

  /// No description provided for @enableDailyWearReminder.
  ///
  /// In en, this message translates to:
  /// **'Enable Daily Wear Reminder'**
  String get enableDailyWearReminder;

  /// No description provided for @morning.
  ///
  /// In en, this message translates to:
  /// **'Morning (8am)'**
  String get morning;

  /// No description provided for @afternoon.
  ///
  /// In en, this message translates to:
  /// **'Afternoon (12pm)'**
  String get afternoon;

  /// No description provided for @evening.
  ///
  /// In en, this message translates to:
  /// **'Evening (6pm)'**
  String get evening;

  /// No description provided for @customTime.
  ///
  /// In en, this message translates to:
  /// **'Custom Time'**
  String get customTime;

  /// No description provided for @yourReminderIsSetForTime.
  ///
  /// In en, this message translates to:
  /// **'Your daily reminder is scheduled for {hourTimeStamp}'**
  String yourReminderIsSetForTime(Object hourTimeStamp);

  /// No description provided for @yourSecondReminderIsSetFor.
  ///
  /// In en, this message translates to:
  /// **'Your second reminder is set for {hourTimeStamp}'**
  String yourSecondReminderIsSetFor(Object hourTimeStamp);

  /// No description provided for @notificationTitle.
  ///
  /// In en, this message translates to:
  /// **'WristTrack Reminder'**
  String get notificationTitle;

  /// No description provided for @notificationOneBody.
  ///
  /// In en, this message translates to:
  /// **'Don\'t forget to track what\'s on your wrist today!'**
  String get notificationOneBody;

  /// No description provided for @notificationConfirmationBody.
  ///
  /// In en, this message translates to:
  /// **'Your notifications have now been scheduled for {hourTimeStamp} every day!'**
  String notificationConfirmationBody(Object hourTimeStamp);

  /// No description provided for @notificationTwoBody.
  ///
  /// In en, this message translates to:
  /// **'It\'s time to track what\'s on your wrist!'**
  String get notificationTwoBody;

  /// No description provided for @notificationTwoConfirmationBody.
  ///
  /// In en, this message translates to:
  /// **'Your second notification is set for {hourTimeStamp} every day!'**
  String notificationTwoConfirmationBody(Object hourTimeStamp);

  /// No description provided for @enableSecondDailyWearReminder.
  ///
  /// In en, this message translates to:
  /// **'Enable Second Daily Reminder'**
  String get enableSecondDailyWearReminder;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @searchOptionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Search Options'**
  String get searchOptionsTitle;

  /// No description provided for @searchByColourLabel.
  ///
  /// In en, this message translates to:
  /// **'Search by colour'**
  String get searchByColourLabel;

  /// No description provided for @searchByNotesLabel.
  ///
  /// In en, this message translates to:
  /// **'Search notes'**
  String get searchByNotesLabel;

  /// No description provided for @searchByLugWidthLabel.
  ///
  /// In en, this message translates to:
  /// **'Search by lug width'**
  String get searchByLugWidthLabel;

  /// No description provided for @noResultsFound.
  ///
  /// In en, this message translates to:
  /// **'No Results Found'**
  String get noResultsFound;

  /// Returns the number of times a watch has been worn
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No wears tracked} =1{Worn 1 time} other{Worn {count} times}}'**
  String nWears(num count);

  /// Returns the suitable plural form for the given number of watches
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No watches} =1{1 watch} other{{count} watches}}'**
  String nWatches(num count);

  /// Returns the suitable plural of days
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{0 days} =1{1 day} other{{count} days}}'**
  String nDays(num count);

  /// Returns the suitable plural of years
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{0 years} =1{1 year} other{{count} years}}'**
  String nYears(num count);

  /// No description provided for @deleteWarning.
  ///
  /// In en, this message translates to:
  /// **'If you proceed all local data will be deleted from your device. If you are signed in, cloud data remains unaffected. To delete cloud data please choose to delete your account via Settings > Account & Cloud data.'**
  String get deleteWarning;

  /// No description provided for @deleteLocalData.
  ///
  /// In en, this message translates to:
  /// **'Delete Local Data'**
  String get deleteLocalData;

  /// No description provided for @backupInstruction.
  ///
  /// In en, this message translates to:
  /// **'Press the button below to create a copy of the app database (this can take a few seconds!). \n\nOnce created a \'share\' pop-up should appear, allowing you to choose where to send the backup file.  '**
  String get backupInstruction;

  /// No description provided for @imageBackupInstructions.
  ///
  /// In en, this message translates to:
  /// **'Watch Images can be separately exported.'**
  String get imageBackupInstructions;

  /// No description provided for @altExtractsGuidance.
  ///
  /// In en, this message translates to:
  /// **'**Alternative Data Extracts**\n\nThese options allow your watch and wear data to be extracted from **WristTrack**\n\nThey are meant to free your data, rather than as a backup _(see the Backup/Restore options if you are simply looking to move data from one device to another)._\n\nThe simple extract provides a list of all watch data, including wear count and notes **(one row per watch)**\n\nThe detailed extract provides a line of data for each **tracked wear date** (and a single row for unworn watches). **(multiple rows per watch)**\n\nThis raw data is output in CSV format, allowing easy import into your favourite spreadsheet application.'**
  String get altExtractsGuidance;

  /// No description provided for @watchChartsUpgradeCopy.
  ///
  /// In en, this message translates to:
  /// **'**Watch Wear Charts**\n\nWatch charts are a **WristTrack Pro** feature.\n\nThey allow you to view charts breaking down which months and days this watch has been worn.\n\nWant to know more about **WristTrack Pro**? Click the button below...'**
  String get watchChartsUpgradeCopy;

  /// No description provided for @addWearSnackbarTitle.
  ///
  /// In en, this message translates to:
  /// **'Wear Recorded'**
  String get addWearSnackbarTitle;

  /// No description provided for @addWearSnackbarText.
  ///
  /// In en, this message translates to:
  /// **'{watchName} was worn on {shortDate}'**
  String addWearSnackbarText(Object shortDate, Object watchName);

  /// No description provided for @dateDeletedSnackbarTitle.
  ///
  /// In en, this message translates to:
  /// **'Date Deleted'**
  String get dateDeletedSnackbarTitle;

  /// No description provided for @dateDeletedSnackbarText.
  ///
  /// In en, this message translates to:
  /// **'{shortDate} was removed from the record for {watchName}'**
  String dateDeletedSnackbarText(Object shortDate, Object watchName);

  /// No description provided for @collectionDeletedSnackbarTitle.
  ///
  /// In en, this message translates to:
  /// **'Watches Cleared'**
  String get collectionDeletedSnackbarTitle;

  /// No description provided for @collectionDeletedSnackbarText.
  ///
  /// In en, this message translates to:
  /// **'Your watch collection is now empty'**
  String get collectionDeletedSnackbarText;

  /// No description provided for @deleteWatchPermanentlySnackbarTitle.
  ///
  /// In en, this message translates to:
  /// **'Watch Deleted'**
  String get deleteWatchPermanentlySnackbarTitle;

  /// No description provided for @deleteWatchPermanentlySnackbarText.
  ///
  /// In en, this message translates to:
  /// **'{watchName} has been permanently deleted'**
  String deleteWatchPermanentlySnackbarText(Object watchName);

  /// No description provided for @restoreWatchSnackbarTitle.
  ///
  /// In en, this message translates to:
  /// **'Watch Restored'**
  String get restoreWatchSnackbarTitle;

  /// No description provided for @restoreWatchSnackbarText.
  ///
  /// In en, this message translates to:
  /// **'{watchName} has been restored with status {returnText}'**
  String restoreWatchSnackbarText(Object returnText, Object watchName);

  /// No description provided for @reminderSetSnackbarTitle.
  ///
  /// In en, this message translates to:
  /// **'Reminder Set'**
  String get reminderSetSnackbarTitle;

  /// No description provided for @reminderSetSnackbarText.
  ///
  /// In en, this message translates to:
  /// **'You\'ll get a reminder every day at {returnText}'**
  String reminderSetSnackbarText(Object returnText);

  /// No description provided for @copiedSnackbarTitle.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get copiedSnackbarTitle;

  /// No description provided for @appUserIDCopiedSnackbarText.
  ///
  /// In en, this message translates to:
  /// **'appUserID saved to clipboard'**
  String get appUserIDCopiedSnackbarText;

  /// No description provided for @serviceIntervalTitle.
  ///
  /// In en, this message translates to:
  /// **'Service Interval'**
  String get serviceIntervalTitle;

  /// No description provided for @serviceIntervalText.
  ///
  /// In en, this message translates to:
  /// **'By setting a service interval a \'service due date\' will be calculated and displayed on the Service screen of the app (as long as either a purchase date or last service date is set).\n  \nThe value of this field can be left at zero to disable for this watch.'**
  String get serviceIntervalText;

  /// No description provided for @duplicateWearTitle.
  ///
  /// In en, this message translates to:
  /// **'Duplicate Date Warning'**
  String get duplicateWearTitle;

  /// No description provided for @duplicateWearText.
  ///
  /// In en, this message translates to:
  /// **'It looks like you\'ve already worn this watch on the given date! \n \nIf you want to track an additional wear, select \'Add Again\' to track. \n \notherwise cancel to go back'**
  String get duplicateWearText;

  /// No description provided for @duplicateWearConfirm.
  ///
  /// In en, this message translates to:
  /// **'Add Again'**
  String get duplicateWearConfirm;

  /// No description provided for @collectionStatsDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Collection Stats'**
  String get collectionStatsDialogTitle;

  /// No description provided for @collectionStatsDialogText.
  ///
  /// In en, this message translates to:
  /// **'All values are based on data held within your watch collection.\n\nWhere calculations are made based on dates (such as \'oldest watch\') the data is only as accurate as the data provided to the application.\n\nYou can edit data associated with individual watches by navigating to them via the main watch box screens.'**
  String get collectionStatsDialogText;

  /// No description provided for @archivedHelpDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Watch Archive'**
  String get archivedHelpDialogTitle;

  /// No description provided for @archivedHelpDialogText.
  ///
  /// In en, this message translates to:
  /// **'When a watch status is marked as \'Archived\' it is removed from the main collection and stored here.\n\nWatches in the archive can be permanently deleted with a swipe to the left or restored to your watchbox by swiping right'**
  String get archivedHelpDialogText;

  /// No description provided for @backupHelpDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Backup Database Help'**
  String get backupHelpDialogTitle;

  /// No description provided for @backupHelpDialogText.
  ///
  /// In en, this message translates to:
  /// **'Getting a new phone or just want a backup in case the worst happens?\n You\'re in the right place!\n\nCreate a backup of your watchbox or restore an existing copy.\n\nNote: Restoring the database will clear down any existing data and REPLACE it with the backup.\n\nIf any issues arise during the backup / restore process these can often be resolved by killing and restarting the application.'**
  String get backupHelpDialogText;

  /// No description provided for @incorrectFilenameDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Incorrect file'**
  String get incorrectFilenameDialogTitle;

  /// No description provided for @incorrectFilenameDialogText.
  ///
  /// In en, this message translates to:
  /// **'The file {fileName} does not match the expected file of watchbox.hive\n\nPlease select a watchbox.hive file'**
  String incorrectFilenameDialogText(Object fileName);

  /// No description provided for @confirmRestoreDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Restore from Backup'**
  String get confirmRestoreDialogTitle;

  /// No description provided for @confirmRestoreDialogText.
  ///
  /// In en, this message translates to:
  /// **'Restoring this backup will over-write your current watch-box.\n\nDo you want to continue?'**
  String get confirmRestoreDialogText;

  /// No description provided for @restoreFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Restore Failed'**
  String get restoreFailedTitle;

  /// No description provided for @restoreFailedText.
  ///
  /// In en, this message translates to:
  /// **'Failed to restore from backup, an error occurred:\n\n{error}\n\nPlease try again - if the issue persists please contact the app developer'**
  String restoreFailedText(Object error);

  /// No description provided for @restoreSuccessDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Restore Successful'**
  String get restoreSuccessDialogTitle;

  /// No description provided for @restoreSuccessDialogText.
  ///
  /// In en, this message translates to:
  /// **'Database successfully restored!\n\nIf watches don\'t show immediately try navigating between the main tabs.'**
  String get restoreSuccessDialogText;

  /// No description provided for @backupLocationNullDialogText.
  ///
  /// In en, this message translates to:
  /// **'No Backup location is specified. Please first select where to store the backup file'**
  String get backupLocationNullDialogText;

  /// No description provided for @backupFailedDialogText.
  ///
  /// In en, this message translates to:
  /// **'Backup Failed\n\n{error}\n\nIt could be that the selected location is not accessible to the application. Try with a different location.\n\nIf this doesn\'t work, please provide feedback to the developer via the app store.'**
  String backupFailedDialogText(Object error);

  /// No description provided for @watchboxFailedErrorDialog.
  ///
  /// In en, this message translates to:
  /// **'Failed to re-open watchbox\n\n{error}\n\nSome errors can be resolved by killing and restarting the application.\n\nIf this doesn\'t work, please provide feedback to the developer via the app store.'**
  String watchboxFailedErrorDialog(Object error);

  /// No description provided for @backupCompleteDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Backup Complete'**
  String get backupCompleteDialogTitle;

  /// No description provided for @backupCompleteDialogText.
  ///
  /// In en, this message translates to:
  /// **'WatchBox Data has been saved.'**
  String get backupCompleteDialogText;

  /// No description provided for @wristTrackUpdatedBottomSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'WristTrack just updated...'**
  String get wristTrackUpdatedBottomSheetTitle;

  /// No description provided for @futureDateErrorDialogText.
  ///
  /// In en, this message translates to:
  /// **'Wear dates must be in the past, please select a different date.'**
  String get futureDateErrorDialogText;

  /// No description provided for @notificationSettingsHelpDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Notification Settings'**
  String get notificationSettingsHelpDialogTitle;

  /// No description provided for @notificationsSettingsHelpDialogText.
  ///
  /// In en, this message translates to:
  /// **'When enabled a notification will trigger daily at the selected time.'**
  String get notificationsSettingsHelpDialogText;

  /// No description provided for @notificationSettingsHelpDialogTextAndroid.
  ///
  /// In en, this message translates to:
  /// **'\n\nNote: Some device manufacturers run customised versions of Android OS which may impact the ability for the app to generate notifications when in the background.\n\nUnfortunately as a developer there\'s little that can be done to prevent this. \n\nThis is known to affect Huawei and Xiaomi phones, but may also affect others. '**
  String get notificationSettingsHelpDialogTextAndroid;

  /// No description provided for @wearDatesHelpDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Wear History'**
  String get wearDatesHelpDialogTitle;

  /// No description provided for @wearDatesHelpDialogText.
  ///
  /// In en, this message translates to:
  /// **'This calendar shows the dates this watch was worn, as well as other tracked dates for the watch.\n\nTo add or delete wear dates directly, long press on an individual date.'**
  String get wearDatesHelpDialogText;

  /// No description provided for @deleteImageDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Image'**
  String get deleteImageDialogTitle;

  /// No description provided for @deleteImageDialogText.
  ///
  /// In en, this message translates to:
  /// **'Do you want to delete this image?\nThis cannot be undone'**
  String get deleteImageDialogText;

  /// No description provided for @deleteWatchTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Watch'**
  String get deleteWatchTitle;

  /// No description provided for @deleteWatchDialogText.
  ///
  /// In en, this message translates to:
  /// **'Do you want to remove this watch from your collection?\n\n(Watches deleted in error can be restored from the Archive, found in Settings)'**
  String get deleteWatchDialogText;

  /// No description provided for @deleteWatchSnackbarConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Watch Deleted'**
  String get deleteWatchSnackbarConfirmation;

  /// No description provided for @deleteWatchSnackbarText.
  ///
  /// In en, this message translates to:
  /// **'{watchName} has been moved to the Archive'**
  String deleteWatchSnackbarText(Object watchName);

  /// No description provided for @failedToPickImageDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Failed to Pick Image'**
  String get failedToPickImageDialogTitle;

  /// No description provided for @failedToPickImageDialogText.
  ///
  /// In en, this message translates to:
  /// **'The platform encountered an error:\n\n{error}'**
  String failedToPickImageDialogText(Object error);

  /// No description provided for @setupDailyReminderDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Setup Daily Reminders'**
  String get setupDailyReminderDialogTitle;

  /// No description provided for @setupDailyRemindersDialogText.
  ///
  /// In en, this message translates to:
  /// **'WristTrack can send you a daily reminder to track what you\'re wearing\n\nWould you like to set one up?\n\n(This can be found at any time in the settings menu)'**
  String get setupDailyRemindersDialogText;

  /// No description provided for @soldStatusPopupDialogText.
  ///
  /// In en, this message translates to:
  /// **'You\'re marking this watch as sold:\n\nYou can now add a sold date, sale price and information on the buyer under the schedule and value tabs.'**
  String get soldStatusPopupDialogText;

  /// No description provided for @preorderStatusPopupDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Pre-Ordered Watches'**
  String get preorderStatusPopupDialogTitle;

  /// No description provided for @preorderStatusPopupDialogText.
  ///
  /// In en, this message translates to:
  /// **'You\'re marking this watch as Pre-Ordered:\n\nYou can now add a due date on the schedule tab.\nThis will enable a countdown to the given date.'**
  String get preorderStatusPopupDialogText;

  /// No description provided for @noImagesFoundPopupTitle.
  ///
  /// In en, this message translates to:
  /// **'No Images Found'**
  String get noImagesFoundPopupTitle;

  /// No description provided for @noImagesFoundPopupText.
  ///
  /// In en, this message translates to:
  /// **'No backup has been generated as no watch images were identified'**
  String get noImagesFoundPopupText;

  /// No description provided for @failedToBackupImagesDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Failed to Backup Images'**
  String get failedToBackupImagesDialogTitle;

  /// No description provided for @failedToBackupImagesDialogText.
  ///
  /// In en, this message translates to:
  /// **'Failed to backup images, the following error was returned:\n{error}'**
  String failedToBackupImagesDialogText(Object error);

  /// No description provided for @imageBackupSuccessDialogText.
  ///
  /// In en, this message translates to:
  /// **'{count} Images successfully backed up'**
  String imageBackupSuccessDialogText(Object count);

  /// No description provided for @watchboxSuccessfullyBackedUpText.
  ///
  /// In en, this message translates to:
  /// **'Watchbox successfully backed up'**
  String get watchboxSuccessfullyBackedUpText;

  /// No description provided for @extractSuccessfullyCreatedDialogText.
  ///
  /// In en, this message translates to:
  /// **'Extract Successfully Created'**
  String get extractSuccessfullyCreatedDialogText;

  /// No description provided for @generalErrorDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong!'**
  String get generalErrorDialogTitle;

  /// No description provided for @generalErrorDialogText.
  ///
  /// In en, this message translates to:
  /// **'An unexpected error occured with message: {error}'**
  String generalErrorDialogText(Object error);

  /// No description provided for @proDialogText.
  ///
  /// In en, this message translates to:
  /// **'This is a WristTrack Pro feature.\n\nTo learn more and upgrade, click below.'**
  String get proDialogText;

  /// No description provided for @saveUpdates.
  ///
  /// In en, this message translates to:
  /// **'Save Updates'**
  String get saveUpdates;

  /// No description provided for @updatesSaved.
  ///
  /// In en, this message translates to:
  /// **'Updates Saved'**
  String get updatesSaved;

  /// No description provided for @unknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get unknown;

  /// No description provided for @editWatchUnsavedChangesTitle.
  ///
  /// In en, this message translates to:
  /// **'You have unsaved changes'**
  String get editWatchUnsavedChangesTitle;

  /// No description provided for @editWatchUnsavedChangesCopy.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to exit?\nUnsaved changes will be lost.'**
  String get editWatchUnsavedChangesCopy;

  /// No description provided for @editWatchUnsavedChangesExitOption.
  ///
  /// In en, this message translates to:
  /// **'Exit without saving'**
  String get editWatchUnsavedChangesExitOption;

  /// No description provided for @editWatchUnsavedChangesContinueEditingOption.
  ///
  /// In en, this message translates to:
  /// **'Continue editing'**
  String get editWatchUnsavedChangesContinueEditingOption;

  /// No description provided for @currentCollectionCostHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'Current Collection Cost'**
  String get currentCollectionCostHelpTitle;

  /// No description provided for @currentCollectionCostHelpText.
  ///
  /// In en, this message translates to:
  /// **'This value is the sum of all recorded purchase prices of all watches currently marked as \'In Collection\''**
  String get currentCollectionCostHelpText;

  /// No description provided for @totalCollectionSpendHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'Total Collection Spend'**
  String get totalCollectionSpendHelpTitle;

  /// No description provided for @totalCollectionSpendHelpText.
  ///
  /// In en, this message translates to:
  /// **'This value is the sum of all recorded purchase prices of all watches marked as either \'In Collection\' or \'Sold\''**
  String get totalCollectionSpendHelpText;

  /// No description provided for @totalSoldValueHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'Total Sold Value'**
  String get totalSoldValueHelpTitle;

  /// No description provided for @totalSoldValueHelpText.
  ///
  /// In en, this message translates to:
  /// **'This value is the sum of all recorded sale prices of all watches with a status of \'Sold\''**
  String get totalSoldValueHelpText;

  /// No description provided for @totalTrackedValueHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'Total Tracked Value'**
  String get totalTrackedValueHelpTitle;

  /// No description provided for @totalTrackedValueHelpText.
  ///
  /// In en, this message translates to:
  /// **'This is the sum of all manually recorded values of all watches currently marked as \'In Collection\'.'**
  String get totalTrackedValueHelpText;

  /// No description provided for @averageResaleHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'Average Resale Percentage'**
  String get averageResaleHelpTitle;

  /// No description provided for @averageResaleHelpText.
  ///
  /// In en, this message translates to:
  /// **'This value is the average percentage returned when selling a watch - it is only calculated for watches with status \'Sold\' which have both a purchase and sale price tracked.\n\nThe percentage is calculated using total sale value divided by total purchase cost.'**
  String get averageResaleHelpText;

  /// Calculated average power reserve formatted text
  ///
  /// In en, this message translates to:
  /// **'Average Power Reserve: {value} hours'**
  String averagePowerReserve(String value);

  /// Calculated average water resistance formatted text
  ///
  /// In en, this message translates to:
  /// **'Average Water Resistance: {value} {unit}'**
  String averageWaterResistance(String value, String unit);

  /// Calculated average case diameter formatted text
  ///
  /// In en, this message translates to:
  /// **'Average Case Diameter: {value} mm'**
  String averageCaseDiameter(String value);

  /// Calculated average case thickness formatted text
  ///
  /// In en, this message translates to:
  /// **'Average Case Thickness: {value} mm'**
  String averageCaseThickness(String value);

  /// Calculated average lug to lug formatted text
  ///
  /// In en, this message translates to:
  /// **'Average Lug to Lug: {value} mm'**
  String averageLugToLug(String value);

  /// Calculated median lug width formatted text
  ///
  /// In en, this message translates to:
  /// **'Median Lug Width: {value}'**
  String medianLugWidth(String value);

  /// No description provided for @noColourDataRecorded.
  ///
  /// In en, this message translates to:
  /// **'No colour data recorded'**
  String get noColourDataRecorded;

  /// No description provided for @biometricAppLock.
  ///
  /// In en, this message translates to:
  /// **'Biometric App Lock'**
  String get biometricAppLock;

  /// No description provided for @biometricsTitle.
  ///
  /// In en, this message translates to:
  /// **'Biometrics'**
  String get biometricsTitle;

  /// No description provided for @biometricsDescription.
  ///
  /// In en, this message translates to:
  /// **'Want to keep your collection private? Enable biometrics to use your face or fingerprint to unlock the app.\n\nYou\'ll then be asked to authenticate every time you open the app.\n\n(Note: Your device must support biometrics, and have them enrolled on this device)'**
  String get biometricsDescription;

  /// No description provided for @enableBiometrics.
  ///
  /// In en, this message translates to:
  /// **'Enable Biometrics'**
  String get enableBiometrics;

  /// No description provided for @biometricsEnabledSubtitle.
  ///
  /// In en, this message translates to:
  /// **'App is currently locked with biometrics'**
  String get biometricsEnabledSubtitle;

  /// No description provided for @biometricsDisabledSubtitle.
  ///
  /// In en, this message translates to:
  /// **'App lock is currently turned off'**
  String get biometricsDisabledSubtitle;

  /// No description provided for @biometricsNotSupported.
  ///
  /// In en, this message translates to:
  /// **'Biometric authentication is not available or set up on this device.'**
  String get biometricsNotSupported;

  /// No description provided for @biometricsAuthReasonEnable.
  ///
  /// In en, this message translates to:
  /// **'Please authenticate to enable biometric lock'**
  String get biometricsAuthReasonEnable;

  /// No description provided for @biometricsAuthReasonDisable.
  ///
  /// In en, this message translates to:
  /// **'Please authenticate to disable biometric lock'**
  String get biometricsAuthReasonDisable;

  /// No description provided for @biometricsLockEnabledSnackBar.
  ///
  /// In en, this message translates to:
  /// **'Biometric lock enabled'**
  String get biometricsLockEnabledSnackBar;

  /// No description provided for @biometricsLockDisabledSnackBar.
  ///
  /// In en, this message translates to:
  /// **'Biometric lock disabled'**
  String get biometricsLockDisabledSnackBar;

  /// No description provided for @biometricsAuthErrorPrefix.
  ///
  /// In en, this message translates to:
  /// **'Biometric authentication error: {error}'**
  String biometricsAuthErrorPrefix(Object error);

  /// No description provided for @biometricsAuthReasonAccess.
  ///
  /// In en, this message translates to:
  /// **'Please authenticate to access WristTrack'**
  String get biometricsAuthReasonAccess;

  /// No description provided for @appLockedTitle.
  ///
  /// In en, this message translates to:
  /// **'WristTrack Locked'**
  String get appLockedTitle;

  /// No description provided for @appLockedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Authentication required to access your watch collection.'**
  String get appLockedSubtitle;

  /// No description provided for @unlockAppButton.
  ///
  /// In en, this message translates to:
  /// **'Unlock App'**
  String get unlockAppButton;

  /// No description provided for @databaseSync.
  ///
  /// In en, this message translates to:
  /// **'Database Sync'**
  String get databaseSync;

  /// No description provided for @syncStatusUpToDate.
  ///
  /// In en, this message translates to:
  /// **'Up to date'**
  String get syncStatusUpToDate;

  /// No description provided for @syncStatusInProgress.
  ///
  /// In en, this message translates to:
  /// **'In Progress'**
  String get syncStatusInProgress;

  /// No description provided for @syncStatusWaitingForConnection.
  ///
  /// In en, this message translates to:
  /// **'Waiting for connection'**
  String get syncStatusWaitingForConnection;

  /// No description provided for @syncStatusFailure.
  ///
  /// In en, this message translates to:
  /// **'Sync Failure'**
  String get syncStatusFailure;

  /// No description provided for @syncLastSyncNever.
  ///
  /// In en, this message translates to:
  /// **'Last Sync: Never'**
  String get syncLastSyncNever;

  /// No description provided for @syncLastSyncTime.
  ///
  /// In en, this message translates to:
  /// **'Last Sync: {time}'**
  String syncLastSyncTime(Object time);

  /// No description provided for @watchRecords.
  ///
  /// In en, this message translates to:
  /// **'Watch Records'**
  String get watchRecords;

  /// No description provided for @accuracyRecords.
  ///
  /// In en, this message translates to:
  /// **'Accuracy Records'**
  String get accuracyRecords;

  /// No description provided for @watchImages.
  ///
  /// In en, this message translates to:
  /// **'Watch Images'**
  String get watchImages;

  /// No description provided for @existingCloudDataTitle.
  ///
  /// In en, this message translates to:
  /// **'Existing Cloud Data Found'**
  String get existingCloudDataTitle;

  /// No description provided for @existingCloudDataMessage.
  ///
  /// In en, this message translates to:
  /// **'We found existing watch data in your cloud account as well as on this device.\n\nWould you like to prioritize the Cloud collection (which will overwrite local data), or Merge collections?'**
  String get existingCloudDataMessage;

  /// No description provided for @prioritizeCloudOption.
  ///
  /// In en, this message translates to:
  /// **'Prioritize Cloud (Overwrite)'**
  String get prioritizeCloudOption;

  /// No description provided for @mergeCollectionsOption.
  ///
  /// In en, this message translates to:
  /// **'Merge Collections'**
  String get mergeCollectionsOption;

  /// No description provided for @collectionConflictsTitle.
  ///
  /// In en, this message translates to:
  /// **'Collection Conflicts Found'**
  String get collectionConflictsTitle;

  /// No description provided for @collectionConflictsMessage.
  ///
  /// In en, this message translates to:
  /// **'We found watches on this device that match watches already saved in your cloud account. Please choose how to handle each potential duplicate:'**
  String get collectionConflictsMessage;

  /// No description provided for @localLastWorn.
  ///
  /// In en, this message translates to:
  /// **'Local: Last Worn: {date}'**
  String localLastWorn(Object date);

  /// No description provided for @cloudLastWorn.
  ///
  /// In en, this message translates to:
  /// **'Cloud: Last Worn: {date}'**
  String cloudLastWorn(Object date);

  /// No description provided for @neverWorn.
  ///
  /// In en, this message translates to:
  /// **'Never worn'**
  String get neverWorn;

  /// No description provided for @prioritizeCloudDiscardLocal.
  ///
  /// In en, this message translates to:
  /// **'Prioritize Cloud (Discard Local)'**
  String get prioritizeCloudDiscardLocal;

  /// No description provided for @prioritizeLocalOverwriteCloud.
  ///
  /// In en, this message translates to:
  /// **'Prioritize Local (Overwrite Cloud)'**
  String get prioritizeLocalOverwriteCloud;

  /// No description provided for @keepBothAllowDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Keep Both (Allow Duplicate)'**
  String get keepBothAllowDuplicate;

  /// No description provided for @applyAndContinueSync.
  ///
  /// In en, this message translates to:
  /// **'Apply & Continue Sync'**
  String get applyAndContinueSync;

  /// No description provided for @loginTitle.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get loginTitle;

  /// No description provided for @loginButton.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get loginButton;

  /// No description provided for @whySignInTitle.
  ///
  /// In en, this message translates to:
  /// **'Why sign in?'**
  String get whySignInTitle;

  /// No description provided for @whySignInDescription.
  ///
  /// In en, this message translates to:
  /// **'WristTrack is a \'Local First\' app - your data lives on your device and works offline, owned by you.\n\nCreating an account and logging in is optional. \nIt allows your collection to backup to the cloud and sync with other devices, as well as tracking WristTrack Pro purchases between devices.'**
  String get whySignInDescription;

  /// No description provided for @emailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get emailLabel;

  /// No description provided for @emailHint.
  ///
  /// In en, this message translates to:
  /// **'Enter your email address'**
  String get emailHint;

  /// No description provided for @emailRequired.
  ///
  /// In en, this message translates to:
  /// **'Email is required'**
  String get emailRequired;

  /// No description provided for @enterValidEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email'**
  String get enterValidEmail;

  /// No description provided for @passwordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get passwordLabel;

  /// No description provided for @passwordHint.
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get passwordHint;

  /// No description provided for @passwordRequired.
  ///
  /// In en, this message translates to:
  /// **'Password is required'**
  String get passwordRequired;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot Password?'**
  String get forgotPassword;

  /// No description provided for @orLoginWith.
  ///
  /// In en, this message translates to:
  /// **'or login with'**
  String get orLoginWith;

  /// No description provided for @dontHaveAnAccount.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account?'**
  String get dontHaveAnAccount;

  /// No description provided for @signUp.
  ///
  /// In en, this message translates to:
  /// **'Sign Up'**
  String get signUp;

  /// No description provided for @createAnAccount.
  ///
  /// In en, this message translates to:
  /// **'Create an account'**
  String get createAnAccount;

  /// No description provided for @verifyPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Verify Password'**
  String get verifyPasswordLabel;

  /// No description provided for @verifyPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Verify your password'**
  String get verifyPasswordHint;

  /// No description provided for @verifyPasswordRequired.
  ///
  /// In en, this message translates to:
  /// **'Please verify your password'**
  String get verifyPasswordRequired;

  /// No description provided for @passwordsDoNotMatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get passwordsDoNotMatch;

  /// No description provided for @orSignUpWith.
  ///
  /// In en, this message translates to:
  /// **'or sign-up with'**
  String get orSignUpWith;

  /// No description provided for @createAccountButton.
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get createAccountButton;

  /// No description provided for @resetPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset Password'**
  String get resetPasswordTitle;

  /// No description provided for @resetPasswordDescription.
  ///
  /// In en, this message translates to:
  /// **'Enter the email address associated with your account. We will send you a 6-digit code to reset your password.'**
  String get resetPasswordDescription;

  /// No description provided for @requestResetButton.
  ///
  /// In en, this message translates to:
  /// **'Request Reset'**
  String get requestResetButton;

  /// No description provided for @checkYourEmailTitle.
  ///
  /// In en, this message translates to:
  /// **'Check Your Email'**
  String get checkYourEmailTitle;

  /// No description provided for @checkYourEmailMessage.
  ///
  /// In en, this message translates to:
  /// **'If an account exists for {email}, you will receive an email with a 6-digit OTP code to reset your password.'**
  String checkYourEmailMessage(Object email);

  /// No description provided for @recapDataIncompleteTooltip.
  ///
  /// In en, this message translates to:
  /// **'Data for this period is incomplete; not all worn watches track this field.'**
  String get recapDataIncompleteTooltip;

  /// No description provided for @recapDataCompleteTooltip.
  ///
  /// In en, this message translates to:
  /// **'All data is available for worn watches in this period.'**
  String get recapDataCompleteTooltip;

  /// No description provided for @recapDataIncompleteDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Incomplete Data'**
  String get recapDataIncompleteDialogTitle;

  /// No description provided for @recapDataCompleteDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Complete Data'**
  String get recapDataCompleteDialogTitle;

  /// No description provided for @viewDataCompleteness.
  ///
  /// In en, this message translates to:
  /// **'Data Completeness'**
  String get viewDataCompleteness;

  /// No description provided for @recapPackChartsTitle.
  ///
  /// In en, this message translates to:
  /// **'Compact chart alignment'**
  String get recapPackChartsTitle;

  /// No description provided for @recapPackChartsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Fill available space across columns on large screens instead of aligning rows'**
  String get recapPackChartsSubtitle;

  /// No description provided for @collectionDataIncompleteTooltip.
  ///
  /// In en, this message translates to:
  /// **'Collection data is incomplete; not all watches in your collection track this field.'**
  String get collectionDataIncompleteTooltip;

  /// No description provided for @collectionDataCompleteTooltip.
  ///
  /// In en, this message translates to:
  /// **'All data is available for watches in your collection.'**
  String get collectionDataCompleteTooltip;

  /// No description provided for @donutChart.
  ///
  /// In en, this message translates to:
  /// **'Donut Chart'**
  String get donutChart;

  /// No description provided for @columnChart.
  ///
  /// In en, this message translates to:
  /// **'Column Chart'**
  String get columnChart;

  /// No description provided for @lineChart.
  ///
  /// In en, this message translates to:
  /// **'Line Chart'**
  String get lineChart;

  /// No description provided for @splineAreaChart.
  ///
  /// In en, this message translates to:
  /// **'Spline Area Chart'**
  String get splineAreaChart;

  /// No description provided for @yearDecadeOnlyChartHint.
  ///
  /// In en, this message translates to:
  /// **'Year or Decade grouping only (uses Bar Chart otherwise)'**
  String get yearDecadeOnlyChartHint;

  /// No description provided for @restoreOrderGuidance.
  ///
  /// In en, this message translates to:
  /// **'Restore your database first so your watches are loaded, then restore your watch images from your backup folder.'**
  String get restoreOrderGuidance;

  /// No description provided for @restoreWatchImages.
  ///
  /// In en, this message translates to:
  /// **'Restore Watch Images'**
  String get restoreWatchImages;

  /// No description provided for @restoreWatchImagesGuidance.
  ///
  /// In en, this message translates to:
  /// **'Select the directory containing your backed-up watch images. Images are matched to watches using their saved database paths first, then by filename.'**
  String get restoreWatchImagesGuidance;

  /// No description provided for @restoringWatchImages.
  ///
  /// In en, this message translates to:
  /// **'Restoring watch images...'**
  String get restoringWatchImages;

  /// No description provided for @restoreImagesCompleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Image Restore Complete'**
  String get restoreImagesCompleteTitle;

  /// No description provided for @restoreImagesFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Image Restore Failed'**
  String get restoreImagesFailedTitle;

  /// No description provided for @restoreImagesNoWatchesWarning.
  ///
  /// In en, this message translates to:
  /// **'No watches were found in the local database. Restore your database first so images can be matched to your watches.'**
  String get restoreImagesNoWatchesWarning;

  /// No description provided for @addWatchMethodTitle.
  ///
  /// In en, this message translates to:
  /// **'Add Watch'**
  String get addWatchMethodTitle;

  /// No description provided for @addWatchManuallyTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter Manually'**
  String get addWatchManuallyTitle;

  /// No description provided for @addWatchManuallySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Fill in watch details yourself'**
  String get addWatchManuallySubtitle;

  /// No description provided for @searchWithAiTitle.
  ///
  /// In en, this message translates to:
  /// **'Search with AI'**
  String get searchWithAiTitle;

  /// No description provided for @searchWithAiSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Identify a watch by photo or model and pre-fill specs'**
  String get searchWithAiSubtitle;

  /// No description provided for @searchByPhotoTitle.
  ///
  /// In en, this message translates to:
  /// **'Search by Photo'**
  String get searchByPhotoTitle;

  /// No description provided for @searchByPhotoSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Take or choose a photo to identify the watch'**
  String get searchByPhotoSubtitle;

  /// No description provided for @searchByMakeModelTitle.
  ///
  /// In en, this message translates to:
  /// **'Search by Make & Model'**
  String get searchByMakeModelTitle;

  /// No description provided for @searchByMakeModelSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Look up specs using brand, model, or reference'**
  String get searchByMakeModelSubtitle;

  /// No description provided for @aiWatchSearchTitle.
  ///
  /// In en, this message translates to:
  /// **'Wrist Reason'**
  String get aiWatchSearchTitle;

  /// No description provided for @aiWatchSearchTitleSuffix.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get aiWatchSearchTitleSuffix;

  /// No description provided for @aiProUnlimitedLabel.
  ///
  /// In en, this message translates to:
  /// **'Pro Unlimited'**
  String get aiProUnlimitedLabel;

  /// No description provided for @aiCreditBalanceLabel.
  ///
  /// In en, this message translates to:
  /// **'{balance} / {max} Credits'**
  String aiCreditBalanceLabel(int balance, int max);

  /// No description provided for @aiWatchAdButton.
  ///
  /// In en, this message translates to:
  /// **'Watch Ad (+{credits})'**
  String aiWatchAdButton(int credits);

  /// No description provided for @aiBankFullLabel.
  ///
  /// In en, this message translates to:
  /// **'Bank Full'**
  String get aiBankFullLabel;

  /// No description provided for @aiVerifyingRewardLabel.
  ///
  /// In en, this message translates to:
  /// **'Verifying reward...'**
  String get aiVerifyingRewardLabel;

  /// No description provided for @aiLoadingAdLabel.
  ///
  /// In en, this message translates to:
  /// **'Loading ad...'**
  String get aiLoadingAdLabel;

  /// No description provided for @aiPhotoOptionalLabel.
  ///
  /// In en, this message translates to:
  /// **'Watch Photo (Optional)'**
  String get aiPhotoOptionalLabel;

  /// No description provided for @aiAttachPhotoLabel.
  ///
  /// In en, this message translates to:
  /// **'Attach Photo'**
  String get aiAttachPhotoLabel;

  /// No description provided for @aiChangePhotoLabel.
  ///
  /// In en, this message translates to:
  /// **'Change Photo'**
  String get aiChangePhotoLabel;

  /// No description provided for @aiRemovePhotoLabel.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get aiRemovePhotoLabel;

  /// No description provided for @aiAdditionalDetailsLabel.
  ///
  /// In en, this message translates to:
  /// **'Additional Details (Optional)'**
  String get aiAdditionalDetailsLabel;

  /// No description provided for @aiAdditionalDetailsHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Blue dial, 39mm, 2023'**
  String get aiAdditionalDetailsHint;

  /// No description provided for @aiSearchCostLabel.
  ///
  /// In en, this message translates to:
  /// **'Search cost: {cost} {cost, plural, =1{credit} other{credits}}'**
  String aiSearchCostLabel(int cost);

  /// No description provided for @aiSearchCostFreePro.
  ///
  /// In en, this message translates to:
  /// **'Included with WristTrack Pro'**
  String get aiSearchCostFreePro;

  /// No description provided for @aiSearchButton.
  ///
  /// In en, this message translates to:
  /// **'Find Watch Matches'**
  String get aiSearchButton;

  /// No description provided for @aiSearchingLabel.
  ///
  /// In en, this message translates to:
  /// **'Searching watch database...'**
  String get aiSearchingLabel;

  /// No description provided for @aiNeedPhotoOrMakeModelError.
  ///
  /// In en, this message translates to:
  /// **'Attach a photo or enter both manufacturer and model.'**
  String get aiNeedPhotoOrMakeModelError;

  /// No description provided for @aiInsufficientCreditsTitle.
  ///
  /// In en, this message translates to:
  /// **'More Credits Needed'**
  String get aiInsufficientCreditsTitle;

  /// No description provided for @aiInsufficientCreditsBody.
  ///
  /// In en, this message translates to:
  /// **'This search requires {required} {required, plural, =1{credit} other{credits}}, and you have {balance}. Watch a short rewarded ad to earn credits, or upgrade to Pro for unlimited searches.'**
  String aiInsufficientCreditsBody(int required, int balance);

  /// No description provided for @aiUpgradeToProButton.
  ///
  /// In en, this message translates to:
  /// **'Upgrade to Pro'**
  String get aiUpgradeToProButton;

  /// No description provided for @aiResultsTitle.
  ///
  /// In en, this message translates to:
  /// **'Select a Match'**
  String get aiResultsTitle;

  /// No description provided for @aiResultsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Review the top matches below to pre-fill your new watch.'**
  String get aiResultsSubtitle;

  /// No description provided for @aiConfidenceHigh.
  ///
  /// In en, this message translates to:
  /// **'High match'**
  String get aiConfidenceHigh;

  /// No description provided for @aiConfidenceMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium match'**
  String get aiConfidenceMedium;

  /// No description provided for @aiConfidenceLow.
  ///
  /// In en, this message translates to:
  /// **'Possible match'**
  String get aiConfidenceLow;

  /// No description provided for @aiUsePhotoAsFrontImage.
  ///
  /// In en, this message translates to:
  /// **'Use attached photo as watch image'**
  String get aiUsePhotoAsFrontImage;

  /// No description provided for @aiSelectMatchButton.
  ///
  /// In en, this message translates to:
  /// **'Use This Match'**
  String get aiSelectMatchButton;

  /// No description provided for @aiSearchAgainButton.
  ///
  /// In en, this message translates to:
  /// **'Refine Search'**
  String get aiSearchAgainButton;

  /// No description provided for @aiNoMatchTitle.
  ///
  /// In en, this message translates to:
  /// **'No Match Found'**
  String get aiNoMatchTitle;

  /// No description provided for @aiNoMatchBody.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t confidently match that watch. Try adding the manufacturer, model, or reference number, or enter it manually.'**
  String get aiNoMatchBody;

  /// No description provided for @aiRewardGrantedMessage.
  ///
  /// In en, this message translates to:
  /// **'Credits added! Ready to search.'**
  String get aiRewardGrantedMessage;

  /// No description provided for @aiRewardPendingMessage.
  ///
  /// In en, this message translates to:
  /// **'Reward is still confirming. Tap refresh in a moment.'**
  String get aiRewardPendingMessage;

  /// No description provided for @aiPrefilledBannerTitle.
  ///
  /// In en, this message translates to:
  /// **'Pre-filled with AI'**
  String get aiPrefilledBannerTitle;

  /// No description provided for @aiPrefilledBannerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Please review all specs before saving.'**
  String get aiPrefilledBannerSubtitle;

  /// No description provided for @aiSearchAccuracyHint.
  ///
  /// In en, this message translates to:
  /// **'Hint: Adding a reference number/SKU or short description returns more accurate results faster.'**
  String get aiSearchAccuracyHint;

  /// No description provided for @aiOrUpgradeToProText.
  ///
  /// In en, this message translates to:
  /// **'...or upgrade to WristTrack Pro for unlimited free searches'**
  String get aiOrUpgradeToProText;

  /// No description provided for @aiOfflineManualFallbackTitle.
  ///
  /// In en, this message translates to:
  /// **'Offline Mode'**
  String get aiOfflineManualFallbackTitle;

  /// No description provided for @aiOfflineManualFallbackMessage.
  ///
  /// In en, this message translates to:
  /// **'AI Watch Search requires an internet connection. Opening manual entry.'**
  String get aiOfflineManualFallbackMessage;

  /// No description provided for @aiCreditsInfoTitle.
  ///
  /// In en, this message translates to:
  /// **'Why WristTrack Uses AI Credits'**
  String get aiCreditsInfoTitle;

  /// No description provided for @aiCreditsInfoButtonLabel.
  ///
  /// In en, this message translates to:
  /// **'Why credits?'**
  String get aiCreditsInfoButtonLabel;

  /// No description provided for @aiCreditsInfoBody.
  ///
  /// In en, this message translates to:
  /// **'AI features send queries to an AI model to look up watch specs or give insights into your wear data, which carries a per-use server cost. Earning and banking credits is the fairest way to share that cost amongst users.\n\n• Free users can bank up to {max} credits by watching short ads, keeping WristTrack\'s core tracking free.\n• WristTrack Pro Donors help cover ongoing AI and server costs and get unlimited access to AI features with no ads.'**
  String aiCreditsInfoBody(int max);

  /// No description provided for @aiCreditsInfoGotItButton.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get aiCreditsInfoGotItButton;

  /// No description provided for @aiCreditWalletTitle.
  ///
  /// In en, this message translates to:
  /// **'AI Credit Wallet'**
  String get aiCreditWalletTitle;

  /// No description provided for @aiCreditWalletBankFullNotice.
  ///
  /// In en, this message translates to:
  /// **'Your credit bank is full ({max} / {max}). Spend credits on any AI feature to make room for more.'**
  String aiCreditWalletBankFullNotice(int max);

  /// No description provided for @aiCreditWalletEarnAnytimeTitle.
  ///
  /// In en, this message translates to:
  /// **'Earn Credits Anytime'**
  String get aiCreditWalletEarnAnytimeTitle;

  /// No description provided for @aiCreditWalletEarnAnytimeBody.
  ///
  /// In en, this message translates to:
  /// **'Watch a short rewarded ad whenever you like to top up your wallet — up to {max} credits.'**
  String aiCreditWalletEarnAnytimeBody(int max);

  /// No description provided for @aiCreditWalletSyncTitle.
  ///
  /// In en, this message translates to:
  /// **'Follows You Between Devices'**
  String get aiCreditWalletSyncTitle;

  /// No description provided for @aiCreditWalletSyncSignedInBody.
  ///
  /// In en, this message translates to:
  /// **'You\'re signed in — your credit balance is linked to your WristTrack account and follows you across devices.'**
  String get aiCreditWalletSyncSignedInBody;

  /// No description provided for @aiCreditWalletSyncGuestBody.
  ///
  /// In en, this message translates to:
  /// **'Sign in to a WristTrack account so your AI credits follow you between devices.'**
  String get aiCreditWalletSyncGuestBody;

  /// No description provided for @aiCreditWalletSignInButton.
  ///
  /// In en, this message translates to:
  /// **'Sign In / Account'**
  String get aiCreditWalletSignInButton;

  /// No description provided for @aiCreditWalletFeaturesTitle.
  ///
  /// In en, this message translates to:
  /// **'Use Across AI Features'**
  String get aiCreditWalletFeaturesTitle;

  /// No description provided for @aiCreditWalletFeaturesBody.
  ///
  /// In en, this message translates to:
  /// **'Redeem your credits for any AI-powered feature in WristTrack, such as identifying a watch by image search or getting insights into your data'**
  String get aiCreditWalletFeaturesBody;

  /// No description provided for @aiCreditWalletRefreshTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh balance'**
  String get aiCreditWalletRefreshTooltip;

  /// No description provided for @aiRecapBannerTitle.
  ///
  /// In en, this message translates to:
  /// **'Wrist Reason'**
  String get aiRecapBannerTitle;

  /// No description provided for @aiRecapBannerTitleSuffix.
  ///
  /// In en, this message translates to:
  /// **'Insights'**
  String get aiRecapBannerTitleSuffix;

  /// No description provided for @aiRecapTeaserUnlocksOn.
  ///
  /// In en, this message translates to:
  /// **'Your {period} AI Recap unlocks on {date}'**
  String aiRecapTeaserUnlocksOn(String period, String date);

  /// No description provided for @aiRecapTeaserMinWears.
  ///
  /// In en, this message translates to:
  /// **'Log at least {minWears} wears to unlock your AI Recap ({currentWears}/{minWears} tracked)'**
  String aiRecapTeaserMinWears(int minWears, int currentWears);

  /// No description provided for @aiRecapReadyHeadlineMonthly.
  ///
  /// In en, this message translates to:
  /// **'Get an AI summary of your month'**
  String get aiRecapReadyHeadlineMonthly;

  /// No description provided for @aiRecapReadyHeadlineAnnual.
  ///
  /// In en, this message translates to:
  /// **'Get an AI summary of your year'**
  String get aiRecapReadyHeadlineAnnual;

  /// No description provided for @aiRecapReadySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Discover your standout pieces, streaks, unworn gems, and how your rotation evolved.'**
  String get aiRecapReadySubtitle;

  /// No description provided for @aiRecapGenerateButton.
  ///
  /// In en, this message translates to:
  /// **'Generate AI Recap'**
  String get aiRecapGenerateButton;

  /// No description provided for @aiRecapGenerateCostButton.
  ///
  /// In en, this message translates to:
  /// **'Generate AI Recap ({cost, plural, =1{1 credit} other{{cost} credits}})'**
  String aiRecapGenerateCostButton(int cost);

  /// No description provided for @aiRecapProBadge.
  ///
  /// In en, this message translates to:
  /// **'Pro · Unlimited'**
  String get aiRecapProBadge;

  /// No description provided for @aiRecapCreditBalanceChip.
  ///
  /// In en, this message translates to:
  /// **'{balance} / {max} credits'**
  String aiRecapCreditBalanceChip(int balance, int max);

  /// No description provided for @aiRecapOfflineHint.
  ///
  /// In en, this message translates to:
  /// **'Connect to the internet to generate your AI Recap.'**
  String get aiRecapOfflineHint;

  /// No description provided for @aiRecapLoadingTitle.
  ///
  /// In en, this message translates to:
  /// **'Analysing your wrist time...'**
  String get aiRecapLoadingTitle;

  /// No description provided for @aiRecapLoadingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Spotting streaks, rotation trends, and neglected gems.'**
  String get aiRecapLoadingSubtitle;

  /// No description provided for @aiRecapUnwornSpotlightTitle.
  ///
  /// In en, this message translates to:
  /// **'Unworn Spotlight'**
  String get aiRecapUnwornSpotlightTitle;

  /// No description provided for @aiRecapRotationTipTitle.
  ///
  /// In en, this message translates to:
  /// **'Rotation Tip'**
  String get aiRecapRotationTipTitle;

  /// No description provided for @aiRecapMetadataGenerated.
  ///
  /// In en, this message translates to:
  /// **'AI Recap · Generated {date}'**
  String aiRecapMetadataGenerated(String date);

  /// No description provided for @aiRecapCopyTooltip.
  ///
  /// In en, this message translates to:
  /// **'Copy summary'**
  String get aiRecapCopyTooltip;

  /// No description provided for @aiRecapShareTooltip.
  ///
  /// In en, this message translates to:
  /// **'Share recap card'**
  String get aiRecapShareTooltip;

  /// No description provided for @aiRecapCopiedMessage.
  ///
  /// In en, this message translates to:
  /// **'AI Recap copied to clipboard.'**
  String get aiRecapCopiedMessage;

  /// No description provided for @aiRecapDataChangedNotice.
  ///
  /// In en, this message translates to:
  /// **'Your wear data has changed since this summary was generated.'**
  String get aiRecapDataChangedNotice;

  /// No description provided for @aiRecapRefreshButton.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get aiRecapRefreshButton;

  /// No description provided for @aiRecapRefreshingLabel.
  ///
  /// In en, this message translates to:
  /// **'Refreshing...'**
  String get aiRecapRefreshingLabel;

  /// No description provided for @aiRecapRefreshDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Refresh AI Recap?'**
  String get aiRecapRefreshDialogTitle;

  /// No description provided for @aiRecapRefreshDialogBodyPro.
  ///
  /// In en, this message translates to:
  /// **'Your wear logs for this period have changed. Generate a fresh summary using your latest data?'**
  String get aiRecapRefreshDialogBodyPro;

  /// No description provided for @aiRecapRefreshDialogBodyCredits.
  ///
  /// In en, this message translates to:
  /// **'Your wear logs for this period have changed. Refreshing this summary will use {cost, plural, =1{1 AI credit} other{{cost} AI credits}}.'**
  String aiRecapRefreshDialogBodyCredits(int cost);

  /// No description provided for @aiRecapRefreshConfirmButton.
  ///
  /// In en, this message translates to:
  /// **'Refresh Summary'**
  String get aiRecapRefreshConfirmButton;

  /// No description provided for @aiRecapRegenCooldownMessage.
  ///
  /// In en, this message translates to:
  /// **'You recently refreshed this recap. Please wait {hours, plural, =1{about 1 hour} other{about {hours} hours}} before refreshing again.'**
  String aiRecapRegenCooldownMessage(int hours);

  /// No description provided for @aiRecapRegenCooldownMinutesMessage.
  ///
  /// In en, this message translates to:
  /// **'You recently refreshed this recap. Please wait {minutes, plural, =1{1 minute} other{{minutes} minutes}} before refreshing again.'**
  String aiRecapRegenCooldownMinutesMessage(int minutes);

  /// No description provided for @aiRecapRegenLimitMessage.
  ///
  /// In en, this message translates to:
  /// **'You\'ve reached the maximum refreshes ({max}) for this period.'**
  String aiRecapRegenLimitMessage(int max);

  /// No description provided for @aiRecapDailyLimitMessage.
  ///
  /// In en, this message translates to:
  /// **'Daily AI fair-use limit reached. Please try again tomorrow.'**
  String get aiRecapDailyLimitMessage;

  /// No description provided for @aiRecapGenericErrorMessage.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t generate your AI Recap right now. Please try again.'**
  String get aiRecapGenericErrorMessage;

  /// No description provided for @aiRecapRewardGrantedMessage.
  ///
  /// In en, this message translates to:
  /// **'Credits added! Ready to generate your AI Recap.'**
  String get aiRecapRewardGrantedMessage;

  /// No description provided for @aiRecapShareSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Share Recap Card'**
  String get aiRecapShareSheetTitle;

  /// No description provided for @aiRecapShareFormatPortrait.
  ///
  /// In en, this message translates to:
  /// **'Portrait 4:5'**
  String get aiRecapShareFormatPortrait;

  /// No description provided for @aiRecapShareFormatStory.
  ///
  /// In en, this message translates to:
  /// **'Story 9:16'**
  String get aiRecapShareFormatStory;

  /// No description provided for @aiRecapShareToggleSpotlight.
  ///
  /// In en, this message translates to:
  /// **'Unworn spotlight'**
  String get aiRecapShareToggleSpotlight;

  /// No description provided for @aiRecapShareToggleTip.
  ///
  /// In en, this message translates to:
  /// **'Rotation tip'**
  String get aiRecapShareToggleTip;

  /// No description provided for @aiRecapShareToggleLightTheme.
  ///
  /// In en, this message translates to:
  /// **'Light card'**
  String get aiRecapShareToggleLightTheme;

  /// No description provided for @aiRecapShareImageButton.
  ///
  /// In en, this message translates to:
  /// **'Share Image'**
  String get aiRecapShareImageButton;

  /// No description provided for @aiRecapShareSharingLabel.
  ///
  /// In en, this message translates to:
  /// **'Preparing image...'**
  String get aiRecapShareSharingLabel;

  /// No description provided for @aiRecapShareCopyTextButton.
  ///
  /// In en, this message translates to:
  /// **'Copy Summary Text'**
  String get aiRecapShareCopyTextButton;

  /// No description provided for @aiRecapShareErrorMessage.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t prepare the share image. Please try again.'**
  String get aiRecapShareErrorMessage;

  /// No description provided for @aiRecapShareCardHeaderSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{period} · Wrist Recap'**
  String aiRecapShareCardHeaderSubtitle(String period);

  /// No description provided for @aiRecapShareStatWears.
  ///
  /// In en, this message translates to:
  /// **'Wears'**
  String get aiRecapShareStatWears;

  /// No description provided for @aiRecapShareStatWatches.
  ///
  /// In en, this message translates to:
  /// **'Watches'**
  String get aiRecapShareStatWatches;

  /// No description provided for @aiRecapShareStatTopShare.
  ///
  /// In en, this message translates to:
  /// **'Top Watch'**
  String get aiRecapShareStatTopShare;

  /// No description provided for @aiRecapShareStatStreak.
  ///
  /// In en, this message translates to:
  /// **'Best Streak'**
  String get aiRecapShareStatStreak;

  /// No description provided for @aiRecapShareStatStreakDays.
  ///
  /// In en, this message translates to:
  /// **'{days}d'**
  String aiRecapShareStatStreakDays(int days);

  /// No description provided for @aiRecapShareOtherWatches.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get aiRecapShareOtherWatches;

  /// No description provided for @aiRecapShareTrackedWith.
  ///
  /// In en, this message translates to:
  /// **'Tracked with WristTrack'**
  String get aiRecapShareTrackedWith;

  /// No description provided for @aiRecapShareCaption.
  ///
  /// In en, this message translates to:
  /// **'My {period} Wrist Recap — tracked with WristTrack'**
  String aiRecapShareCaption(String period);

  /// No description provided for @aiRecapShareToggleAiInsights.
  ///
  /// In en, this message translates to:
  /// **'AI insights'**
  String get aiRecapShareToggleAiInsights;

  /// No description provided for @aiRecapShareCardTitleGeneric.
  ///
  /// In en, this message translates to:
  /// **'Wrist Recap'**
  String get aiRecapShareCardTitleGeneric;

  /// No description provided for @aiRecapShareBreakdownTitle.
  ///
  /// In en, this message translates to:
  /// **'Top Rotation'**
  String get aiRecapShareBreakdownTitle;

  /// No description provided for @aiRecapShareStatWearsPerDay.
  ///
  /// In en, this message translates to:
  /// **'Wears / Day'**
  String get aiRecapShareStatWearsPerDay;

  /// No description provided for @aiRecapShareStatTopBrand.
  ///
  /// In en, this message translates to:
  /// **'Top Brand'**
  String get aiRecapShareStatTopBrand;

  /// No description provided for @aiRecapShareStatTopCategory.
  ///
  /// In en, this message translates to:
  /// **'Top Style'**
  String get aiRecapShareStatTopCategory;

  /// No description provided for @aiRecapShareStatBought.
  ///
  /// In en, this message translates to:
  /// **'+{count} Bought'**
  String aiRecapShareStatBought(int count);

  /// No description provided for @aiRecapShareStatSold.
  ///
  /// In en, this message translates to:
  /// **'-{count} Sold'**
  String aiRecapShareStatSold(int count);

  /// No description provided for @aiRecapShareCopiedGenericMessage.
  ///
  /// In en, this message translates to:
  /// **'Wrist Recap copied to clipboard.'**
  String get aiRecapShareCopiedGenericMessage;

  /// No description provided for @aiRecapSharePhotoBackgroundChip.
  ///
  /// In en, this message translates to:
  /// **'Photo background'**
  String get aiRecapSharePhotoBackgroundChip;

  /// No description provided for @aiRecapShareRecropBackgroundChip.
  ///
  /// In en, this message translates to:
  /// **'Re-crop photo'**
  String get aiRecapShareRecropBackgroundChip;

  /// No description provided for @aiRecapSharePickPhotoErrorMessage.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the selected photo. Please try again.'**
  String get aiRecapSharePickPhotoErrorMessage;

  /// No description provided for @firstSyncAlertTitle.
  ///
  /// In en, this message translates to:
  /// **'Initial Cloud Sync'**
  String get firstSyncAlertTitle;

  /// No description provided for @firstSyncAlertBodyDownload.
  ///
  /// In en, this message translates to:
  /// **'Your watch records, accuracy measurements, and watch images are now being downloaded from the cloud. Depending on the size of your collection, this first sync can take a few minutes.'**
  String get firstSyncAlertBodyDownload;

  /// No description provided for @firstSyncAlertBodyUpload.
  ///
  /// In en, this message translates to:
  /// **'Your watch records, accuracy measurements, and watch images are now being uploaded to the cloud. Depending on the size of your collection, this first sync can take a few minutes.'**
  String get firstSyncAlertBodyUpload;

  /// No description provided for @firstSyncAlertBodyGeneral.
  ///
  /// In en, this message translates to:
  /// **'Your watch records, accuracy measurements, and watch images are now syncing with the cloud. Depending on the size of your collection, this first sync can take a few minutes.'**
  String get firstSyncAlertBodyGeneral;

  /// No description provided for @firstSyncKeepOpenTip.
  ///
  /// In en, this message translates to:
  /// **'Please keep WristTrack open and connected to the internet until syncing completes.'**
  String get firstSyncKeepOpenTip;

  /// No description provided for @firstSyncGotItButton.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get firstSyncGotItButton;

  /// No description provided for @firstSyncBannerTitle.
  ///
  /// In en, this message translates to:
  /// **'First sync in progress'**
  String get firstSyncBannerTitle;

  /// No description provided for @syncBannerTitle.
  ///
  /// In en, this message translates to:
  /// **'Syncing collection'**
  String get syncBannerTitle;

  /// No description provided for @syncBannerKeepOpen.
  ///
  /// In en, this message translates to:
  /// **'Keep app open & online'**
  String get syncBannerKeepOpen;

  /// No description provided for @syncOverallProgress.
  ///
  /// In en, this message translates to:
  /// **'Overall Progress'**
  String get syncOverallProgress;

  /// No description provided for @syncEtaEstimating.
  ///
  /// In en, this message translates to:
  /// **'Estimating time remaining...'**
  String get syncEtaEstimating;

  /// No description provided for @syncEtaAlmostDone.
  ///
  /// In en, this message translates to:
  /// **'Almost done...'**
  String get syncEtaAlmostDone;

  /// No description provided for @syncEtaLessThan15s.
  ///
  /// In en, this message translates to:
  /// **'Less than 15 seconds remaining'**
  String get syncEtaLessThan15s;

  /// No description provided for @syncEtaSeconds.
  ///
  /// In en, this message translates to:
  /// **'~{seconds} sec remaining'**
  String syncEtaSeconds(int seconds);

  /// No description provided for @syncEtaMinutes.
  ///
  /// In en, this message translates to:
  /// **'~{minutes} min remaining'**
  String syncEtaMinutes(int minutes);

  /// No description provided for @syncEtaHoursMinutes.
  ///
  /// In en, this message translates to:
  /// **'~{hours}h {minutes}m remaining'**
  String syncEtaHoursMinutes(int hours, int minutes);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'cs',
    'de',
    'en',
    'es',
    'fr',
    'it',
    'pl',
    'pt',
    'ru',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when language+country codes are specified.
  switch (locale.languageCode) {
    case 'pt':
      {
        switch (locale.countryCode) {
          case 'BR':
            return AppLocalizationsPtBr();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'cs':
      return AppLocalizationsCs();
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'it':
      return AppLocalizationsIt();
    case 'pl':
      return AppLocalizationsPl();
    case 'pt':
      return AppLocalizationsPt();
    case 'ru':
      return AppLocalizationsRu();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
