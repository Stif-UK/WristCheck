import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:provider/provider.dart';
import 'package:wristcheck/config.dart';
import 'package:wristcheck/controllers/wristcheck_controller.dart';
import 'package:wristcheck/copy/dialogs.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/adunits.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';
import 'package:wristcheck/provider/adstate.dart';
import 'package:wristcheck/services/local_notification_service.dart';
import 'package:wristcheck/model/enums/notification_time_options.dart';
import 'package:wristcheck/copy/snackbars.dart';
import 'package:wristcheck/util/ad_widget_helper.dart';

// enum NotificationTimeOptions {morning, afternoon, evening, custom}

class Notifications extends StatefulWidget {
  Notifications({Key? key}) : super(key: key);
  final wristCheckController = Get.put(WristCheckController());


  @override
  State<Notifications> createState() => _NotificationsState();
}

class _NotificationsState extends State<Notifications> {
  final FirebaseAnalytics analytics = FirebaseAnalytics.instance;
  late final WristCheckLocalNotificationService notificationService;
  BannerAd? banner;
  bool purchaseStatus = WristCheckPreferences.getAppPurchasedStatus() ?? false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if(!purchaseStatus)
    {
      final adState = Provider.of<AdState>(context);
      adState.initialization.then((status) {
        setState(() {
          banner = BannerAd(
              adUnitId: WristCheckConfig.prodBuild == false? adState.getTestAds : AdUnits.notificationsPageBannerAdUnitId,
              //If the device screen is large enough display a larger ad on this screen
              size: AdSize.banner,
              request: const AdRequest(),
              listener: adState.adListener)
            ..load();
        });
      });
    }
  }


  @override
  void initState() {
    notificationService = WristCheckLocalNotificationService();
    notificationService.initialize();
    analytics.setAnalyticsCollectionEnabled(true);
    super.initState();
  }

  bool _notificationsEnabled = WristCheckPreferences.getDailyNotificationStatus() ?? false;
  bool _secondNotificationEnabled = WristCheckPreferences.getSecondNotificationStatus() ?? false;
  NotificationTimeOptions _notificationTime = WristCheckPreferences.getNotificationTimeOption() ??NotificationTimeOptions.morning;
  String? _selectedTime;
  String? _secondTime;

  @override
  Widget build(BuildContext context) {

    analytics.logScreenView(screenName: "notification_options");
    _selectedTime = _notificationsEnabled? WristCheckPreferences.getDailyNotificationTime() : null;
    _secondTime = _secondNotificationEnabled? WristCheckPreferences.getSecondNotificationTime() : null;
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)!.notificationSettingsHelpDialogTitle),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Get.back(closeOverlays: true),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline),
            onPressed: (){
              WristCheckDialogs.getNotificationSettingsHelpDialog();
            },
          )
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                SwitchListTile(
                  title: Text(AppLocalizations.of(context)!.enableDailyWearReminder),
                    secondary: const Icon(Icons.notifications_active),
                    value: _notificationsEnabled,
                    onChanged: (bool value) async {
                      await analytics.logEvent(
                          name: "setup_notifications",
                          parameters: {
                            "enabled" : value.toString()
                          });
                      WristCheckPreferences.setDailyNotificationStatus(value);
                    if(value == true){
                      _notificationTime = NotificationTimeOptions.morning;
                      await WristCheckPreferences.setNotificationTimeOption(_notificationTime);
                      await _setNotification(_notificationTime, const TimeOfDay(hour: 8, minute: 00));
                    } else{
                      _selectedTime = null;
                      await notificationService.cancelNotification(1);
                    }
                      setState(() {
                      _notificationsEnabled = value;
                    });

                    }
                ),
                const Divider(thickness: 2,),




                //If notifications have been enabled, show time picker
                _notificationsEnabled? Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    ListTile(
                      title: Text(AppLocalizations.of(context)!.morning),
                      leading: Radio<NotificationTimeOptions>(
                        value: NotificationTimeOptions.morning,
                        groupValue: _notificationTime ,
                        onChanged: (NotificationTimeOptions? value) async {
                          await WristCheckPreferences.setNotificationTimeOption(value!);
                          await _setNotification(_notificationTime, const TimeOfDay(hour: 8, minute: 00));
                          setState(() {
                            _notificationTime = value!;
                          });

                        },
                      ),
                    ),
                    ListTile(
                      title: Text(AppLocalizations.of(context)!.afternoon),
                      leading: Radio<NotificationTimeOptions>(
                        value: NotificationTimeOptions.afternoon,
                        groupValue: _notificationTime ,
                        onChanged: (NotificationTimeOptions? value) async {
                          await WristCheckPreferences.setNotificationTimeOption(value!);
                          await _setNotification(_notificationTime, const TimeOfDay(hour: 12, minute: 00));
                          setState(() {
                            _notificationTime = value!;
                          });

                        },
                      ),
                    ),
                    ListTile(
                      title: Text(AppLocalizations.of(context)!.evening),
                      leading: Radio<NotificationTimeOptions>(
                        value: NotificationTimeOptions.evening,
                        groupValue: _notificationTime ,
                        onChanged: (NotificationTimeOptions? value) async {
                          await WristCheckPreferences.setNotificationTimeOption(value!);
                          await _setNotification(_notificationTime, const TimeOfDay(hour: 18, minute: 00));
                          setState(() {
                            _notificationTime = value!;
                          });

                        },
                      ),
                    ),
                    ListTile(
                      title: Text(AppLocalizations.of(context)!.customTime),
                      leading: Radio<NotificationTimeOptions>(
                        value: NotificationTimeOptions.custom,
                        groupValue: _notificationTime ,
                        onChanged: (NotificationTimeOptions? value) async {
                          TimeOfDay? selectedTime = await showTimePicker(context: context, initialTime: TimeOfDay.now()) ?? const TimeOfDay(hour: 12, minute: 00);
                          await WristCheckPreferences.setNotificationTimeOption(value!);
                          await _setNotification(_notificationTime, selectedTime);
                          setState(() {
                            _notificationTime = value!;
                          });

                        },

                      ),
                    ),
                    const Divider(thickness: 2,),
                  ],
                ):
                    //If notifications are off, just show a blank space
                    const SizedBox(height: 0,),
                _selectedTime == null? const SizedBox(height: 0,):
                Text(AppLocalizations.of(context)!.yourReminderIsSetForTime(_selectedTime!),//.substring(10,_selectedTime!.length-1)),
                //Text("Your daily reminder is scheduled for ${_selectedTime!.substring(10,_selectedTime!.length-1)}",
                style: const TextStyle(fontSize: 16,fontWeight: FontWeight.bold ),),
                _selectedTime == null? const SizedBox(height: 0,): const Divider(thickness: 2,),
                //2nd Daily Reminder for Pro users
                Obx(() => _getSecondNotificationListTile(widget.wristCheckController.isAppPro.value)),
                const Divider(thickness: 2,),
                _secondNotificationEnabled ?
                Text(AppLocalizations.of(context)!.yourSecondReminderIsSetFor(_secondTime!),//.substring(10, _secondTime!.length-1)),
                // Text("Your second reminder is set for ${_secondTime!.substring(10, _secondTime!.length-1)}",
                style: const TextStyle(fontSize: 16,fontWeight: FontWeight.bold )) : const SizedBox(height: 0,),
                _secondNotificationEnabled? const Divider(thickness: 2,) : const SizedBox(height: 0,),

              ],
            ),
          ),
          Obx(()=> widget.wristCheckController.isAppPro.value? const SizedBox(height: 0,) : AdWidgetHelper.buildSmallAdSpace(banner, context)),
          const SizedBox(height: 50,)
        ],
      ),
    );
  }

  //_setNotification takes the enum input (plus an optional custom time) and passes this to the local notification service to set up the scheduled message
  Future<void> _setNotification(NotificationTimeOptions selectedTime, TimeOfDay? customTime) async {
    final l10n = AppLocalizations.of(context)!;
    _selectedTime = customTime!.format(context);//customTime.toString();
    await WristCheckPreferences.setDailyNotificationTime(_selectedTime!);
    final String timeString = _selectedTime!;//_selectedTime!.substring(10, _selectedTime!.length-1);
    try {
      await notificationService.showScheduledNotification(
        id: 1,
        title: l10n.notificationTitle,
        body: l10n.notificationOneBody,
        time: customTime,
      );
      await notificationService.showNotification(
        id: 0,
        title: l10n.notificationTitle,
        body: l10n.notificationConfirmationBody(timeString),
      );
    } catch (e, stack) {
      debugPrint('Failed to schedule daily notification: $e');
      FirebaseCrashlytics.instance.recordError(e, stack, fatal: false);
    }
  }

    //Duplication of _setNotification for a second reminder
    Future<void> _setSecondNotification(TimeOfDay? customTime) async {
    final l10n = AppLocalizations.of(context)!;
    _secondTime = customTime!.format(context);//customTime.toString();
    await WristCheckPreferences.setSecondNotificationTime(_secondTime!);
    final String timeString = _secondTime!;//.substring(10, _secondTime!.length-1);
    try {
      await notificationService.showScheduledNotification(
        id: 2,
        title: l10n.notificationTitle,
        body: l10n.notificationTwoBody,
        time: customTime,
      );
      await notificationService.showNotification(
        id: 0,
        title: l10n.notificationTitle,
        body: l10n.notificationTwoConfirmationBody(timeString),
      );
    } catch (e, stack) {
      debugPrint('Failed to schedule second daily notification: $e');
      FirebaseCrashlytics.instance.recordError(e, stack, fatal: false);
    }
  }

  Widget _getSecondNotificationListTile(bool isAppPro){

    Icon tileIcon = Icon(Icons.notification_add);
    Text tileTitle = Text(AppLocalizations.of(context)!.enableSecondDailyWearReminder);
    return isAppPro? SwitchListTile(
      title: tileTitle,
      secondary: tileIcon,
      value: _secondNotificationEnabled ,
      onChanged: (bool value) async {
        await analytics.logEvent(
            name: "pro_notifications",
            parameters: {
              "enabled": value.toString()
            });
        WristCheckPreferences.setSecondNotificationStatus(value);
        if (value == true) {
          TimeOfDay? selectedTime = await showTimePicker(context: context, initialTime: TimeOfDay.now()) ?? const TimeOfDay(hour: 12, minute: 00);

          await _setSecondNotification(
              selectedTime);
        } else {
          _secondTime = null;
          await notificationService.cancelNotification(2);
        }
        setState(() {
          _secondNotificationEnabled = value;
        });
      })


        :
    ListTile(
        leading: tileIcon,
        title: tileTitle,
        trailing: Image.asset('assets/customicons/pro_icon.png',scale:1.0,height:30.0,width:30.0,color: Theme.of(context).hintColor),
        onTap: () => WristCheckDialogs.getProUpgradeMessage(context)
    );
  }
}
