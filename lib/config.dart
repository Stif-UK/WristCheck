import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class WristCheckConfig{
  /*
  prodBuild can be used to determine if the app is in prod or test mode for builds
  for example, this can be set to false and then checked by the app to show test
  ads rather than using the prod ad units.
   */
  static bool prodBuild = true;
  /*
  To enable quickly and safely toggling between ad supported and Pro views in dev, this boolean can be toggled.
  When True the app acts as a prod app, acknowledging the set purchase status. If false the app is in a constant 'pro' state.
  In Prod builds (non-debug builds), this is always true.
   */
  static bool _acknowledgePurchase = true;
  static bool get acknowledgePurchase => kDebugMode ? _acknowledgePurchase : true;
  static set acknowledgePurchase(bool value) => _acknowledgePurchase = value;

  /*
  Time Override settings for debug builds (useful e.g. for taking screenshots):
  When enableTimeOverride is set to true (only effective in debug builds),
  the app will use customTime on the time setting page and throughout the app
  rather than NTP or system time.
   */
  static bool _enableTimeOverride = false;
  static bool get enableTimeOverride => kDebugMode ? _enableTimeOverride : false;
  static set enableTimeOverride(bool value) => _enableTimeOverride = value;

  static DateTime customTime = DateTime(2026, 10, 26, 10, 10, 10);

  /// Returns current DateTime, respecting the custom debug time override if set.
  static DateTime getNow() {
    if (enableTimeOverride) {
      return customTime;
    }
    return DateTime.now();
  }

  /*
  Feature Flags: Setting to false disables the features for potential build/testing across multiple releases
   */
  static bool enableCSVUploads = true; //CSV Uploading
  static bool enableMultiDateWatchCalendar = true; //Multi-date picker on watch calendar view
  static bool enableLanguagePicker = true; //Language selection in Settings
  static bool enableMonthlyRecap = true; //Enable the monthly view for Wrist Recap
  static bool useAnimations = false; //Enable animations within the app
  static bool enableLoginScreen = true; //Enable the login screen
  static bool enableAiWatchSearch = true; //AI-powered watch search & pre-population
  static bool enableAiRecapInsights = true; //AI-generated monthly/annual WristRecap insights


  /*
  getWCColour returns the shade of teal used in the WristTrack logo, to make it easily available throughout the app.
   */
  static Color getWCColour(){
    return const Color(0xff39a5c0);
  }
}