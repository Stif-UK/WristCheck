import 'dart:async';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wristcheck/services/sntp_service.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:provider/provider.dart';
import 'package:wristcheck/boxes.dart';
import 'package:wristcheck/config.dart';
import 'package:wristcheck/controllers/accuracy_controller.dart';
import 'package:wristcheck/controllers/wristcheck_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/adunits.dart';
import 'package:wristcheck/model/enums/accuracy_enums/rate_unit.dart';
import 'package:wristcheck/model/measurement.dart';
import 'package:wristcheck/model/measurement_methods.dart';
import 'package:wristcheck/model/watches.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';
import 'package:wristcheck/provider/adstate.dart';
import 'package:wristcheck/ui/widgets/bottomsheets/accuracy_help_bottomsheet.dart';
import 'package:wristcheck/util/accuracty_helper.dart';
import 'package:wristcheck/util/ad_widget_helper.dart';
import 'package:wristcheck/util/wristcheck_formatter.dart';

class Accuracy extends StatefulWidget {
  Accuracy({super.key, required this.currentWatch});

  final Watches currentWatch;
  final accuracyController = Get.put(AccuracyController());
  final wristCheckController = Get.put(WristCheckController());


  @override
  State<Accuracy> createState() => _AccuracyState();
}

class _AccuracyState extends State<Accuracy> {
  FirebaseAnalytics? get _analytics =>
      Firebase.apps.isNotEmpty ? FirebaseAnalytics.instance : null;

  BannerAd? banner;
  bool purchaseStatus = WristCheckPreferences.getAppPurchasedStatus() ?? false;
  Future<void>? _ntpSyncFuture;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if(!purchaseStatus)
    {
      final adState = Provider.of<AdState>(context);
      adState.initialization.then((status) {
        if (!mounted) return;
        setState(() {
          banner = BannerAd(
              adUnitId: WristCheckConfig.prodBuild == false? adState.getTestAds : AdUnits.accuracyAdUnitID,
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
    _analytics?.setAnalyticsCollectionEnabled(true);
    _initializeWatchState();
    _ntpSyncFuture = initPlatformState();
    super.initState();
    //After the page is loaded, check and show the help overlay if first use
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showHelpOverlayOnFirstUse();
    });
  }

  @override
  void didUpdateWidget(covariant Accuracy oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentWatch.key != widget.currentWatch.key) {
      _initializeWatchState();
    }
  }

  void _initializeWatchState() {
    //Reset transient record/saving state so previous sessions don't leave the button stuck on "Saved!"
    widget.accuracyController.updateValueRecorded(false);
    widget.accuracyController.updateIsSaving(false);

    //Set the value of watch time to 1 minute ahead (ignore seconds)
    var now = WristCheckConfig.getNow();
    var nowPlus = now.add(const Duration(minutes: 1));
    widget.accuracyController.updateWatchDateTime(DateTime(
        nowPlus.year, nowPlus.month, nowPlus.day, nowPlus.hour,
        nowPlus.minute));

    _refreshData();
    //If there are no records for the watch, set baseline to true; otherwise default to false
    widget.accuracyController.updateBaseline(widget.accuracyController.data.isEmpty);
  }

  // Platform messages are asynchronous, so we initialize in an async method.
  Future<void> initPlatformState() async {
    if (WristCheckConfig.enableTimeOverride) {
      widget.accuracyController.updateSyncTimestamp(WristCheckConfig.getNow());
      if (!mounted) return;
      return;
    }

    // Platform messages may fail, so we use a try/catch PlatformException.
    try {
      final bool synced = await SntpService.sync();
      if (!mounted) return;
      widget.accuracyController.updateSyncTimestamp(synced ? SntpService.now : null);
    } on PlatformException {
      if (!mounted) return;
      widget.accuracyController.updateSyncTimestamp(null);
    }
  }
  @override
  Widget build(BuildContext context) {
    _analytics?.logScreenView(screenName: "accuracy");
    final l = AppLocalizations.of(context);

    //Selectable values for the time offset
    final List<int> _chipValues = [00, 15, 30, 45];

    return Scaffold(
      appBar: AppBar(title: Text(l!.accuracyTracker),
      actions: [Padding(
        padding: const EdgeInsets.all(8.0),
        child: IconButton(icon: FaIcon(FontAwesomeIcons.circleQuestion),
        onPressed: ()=> showAccuracyHelpBottomSheet(),),
      )],),
      body: SingleChildScrollView(
        child: Obx(()=> Column(
            children: [
              //Insert Ad unit into tree
              widget.wristCheckController.isAppPro.value? const SizedBox(height: 0,) : AdWidgetHelper.buildSmallAdSpace(banner, context),

              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Text(widget.currentWatch.toString(),
                  style: Theme.of(context).textTheme.headlineSmall ,
                textAlign: TextAlign.center,),
              ),
              Obx(()=> Card(
                child: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Container(
                      width: MediaQuery.of(context).size.width,
                      child: Text(l.timeSynced(_getLastSyncTime()), textAlign: TextAlign.center,)),
                ),
              )),
              const Divider(thickness: 2,),
              Text(l.showAccuracyResultsOptions),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Wrap(
              spacing: 8.0, // Horizontal space between chips
              runSpacing: 4.0, // Vertical space between lines
              children: RateUnit.values.map((unit) {

                return Obx(()=>ChoiceChip(
                    label: Text(WristCheckFormatter.getAccuracyPeriodText(unit)),
                    selected: widget.accuracyController.scale.value == unit,
                    onSelected: (bool selected) => widget.accuracyController.updateScale(unit),
                    selectedColor: Colors.red,
                  ),
                );
              }).toList(), // Don't forget .toList()!
            ),
          ),

              Obx(() =>
                  Card(
                    child: SwitchListTile(
                        title: Text(l.timeFormat),
                        value: widget.accuracyController.militaryTime.value,
                        onChanged: (value) =>
                            widget.accuracyController.updateMilitaryTime(value)),
                  )),
              Obx(() =>
                  Card(
                    child: SwitchListTile(
                        title: Text(l.baseLineMeasurement),
                        subtitle: Text(l.setBaseLineGuide),
                        value: widget.accuracyController.baseLine.value,
                        onChanged: (value) =>
                            widget.accuracyController.updateBaseline(value)),
                  )),
              Obx(()=> widget.accuracyController.lastBaseline.value == null? const SizedBox(height: 0,):
                  Text(l.lastBaseLine(WristCheckFormatter.getFormattedDateAndTime(widget.accuracyController.lastBaseline.value!.atomicTime))) ),
              const Divider(thickness: 2,),
                  Text(l.addCheckPoint, style: Theme.of(context).textTheme.headlineSmall,),
                  IconButton(
                    icon: FaIcon(FontAwesomeIcons.caretUp),
                    onPressed: () => widget.accuracyController.addAMinute(),
                  ),
                  Obx(() =>
                      Text(WristCheckFormatter.getShortTime(
                          widget.accuracyController.watchDateTime.value,
                          widget.accuracyController.militaryTime.value),
                        style: Theme
                            .of(context)
                            .textTheme
                            .headlineLarge,)),
                  IconButton(
                    icon: FaIcon(FontAwesomeIcons.caretDown),
                    onPressed: () => widget.accuracyController.subtractAMinute(),
                  ),
              const Divider(thickness: 2,),
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Text(l.seconds),
              ),
              //Select the time offset
              Wrap(
                spacing: 15.0,
                //mainAxisAlignment: MainAxisAlignment.center,
                children: _chipValues.map((value) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4.0),
                    child: Obx(()=> ChoiceChip(
                        label: Container(
                            width: 45,
                            child: Text(value.toString(), textAlign: TextAlign.center,)),
                        selected: widget.accuracyController.selectedOffset == value,
                        selectedColor: Colors.red,
                        onSelected: (bool selected) =>
                          widget.accuracyController.updateSelectedOffset(
                              value)
                      ),
                    ),
                  );
                }).toList(),
              ),

              const Divider(thickness: 2,),
              Padding(
                padding: const EdgeInsets.all(15.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Expanded(
                      flex: 2,
                        child: const SizedBox(width: 20,)),
                    Obx(() {
                      final bool isSaving = widget.accuracyController.isSaving.value;
                      final bool valueRecorded = widget.accuracyController.valueRecorded.value;
                      return ElevatedButton(
                        onPressed: (isSaving || valueRecorded)
                            ? null
                            : () async {
                                await _handleRecordPressed();
                              },
                        child: Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: isSaving
                              ? const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : Text(
                                  valueRecorded ? l.saved : l.record,
                                  style: TextStyle(
                                    fontSize: Theme.of(context).textTheme.headlineSmall?.fontSize,
                                  ),
                                ),
                        ),
                      );
                    }),
                    Expanded(
                      flex: 2,
                      child: Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: IconButton(
                          icon: FaIcon(FontAwesomeIcons.arrowsRotate,
                          ), onPressed: () {
                            if (!widget.accuracyController.isSaving.value) {
                              widget.accuracyController.updateValueRecorded(false);
                            }
                        },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(thickness: 2,),
              Text(l.records, style: Theme
                      .of(context)
                      .textTheme
                      .headlineSmall, textAlign: TextAlign.center,),
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Row(
                  mainAxisSize: MainAxisSize.max,
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Expanded(child: Text(l.baseLine, textAlign: TextAlign.start,)),
                    Expanded(child: Text(l.time, textAlign: TextAlign.center,)),
                    Expanded(child: Text(l.result, textAlign: TextAlign.end,)),
                  ],
                ),
              ),
              Obx(() =>
                  ListView.builder(
                      physics: BouncingScrollPhysics(),
                      //reverse: true,//widget.accuracyController.dataLastFirst.value,
                      shrinkWrap: true,
                      itemCount: widget.accuracyController.data.length,
                      itemBuilder: (BuildContext context, int index) {
                        return Dismissible(

                          key: Key(widget.accuracyController.data[index].key.toString()),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            color: Colors.red,
                            alignment: Alignment.centerRight,
                            padding: EdgeInsets.symmetric(horizontal: 20),
                            child: FaIcon(FontAwesomeIcons.trash, color: Colors.white),
                          ),
                          confirmDismiss: (direction) async {
                            final formattedTime = WristCheckFormatter.getFormattedDateAndTime(
                              widget.accuracyController.data[index].watchTime,
                            );
                            return await showDialog<bool>(
                              context: context,
                              builder: (dialogContext) => AlertDialog(
                                title: Text(l.archiveDeleteDialogConfirmTitle),
                                content: Text(l.archiveDeleteDialogConfirmText(formattedTime)),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.of(dialogContext).pop(false),
                                    child: Text(l.cancel),
                                  ),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                                    onPressed: () => Navigator.of(dialogContext).pop(true),
                                    child: Text(l.delete),
                                  ),
                                ],
                              ),
                            ) ?? false;
                          },
                          onDismissed: (direction) async {
                            var result = await MeasurementMethods.deleteRecord(widget.accuracyController.data[index].key);
                            if(result) _refreshData();
                          },
                          child: Card(
                            child: ListTile(
                              leading: widget.accuracyController.data[index].baseLine ? FaIcon(FontAwesomeIcons.thumbtack) : FaIcon(FontAwesomeIcons.thumbtackSlash) ,
                              title: Text(
                                  "${WristCheckFormatter.getFormattedDateAndTime(widget.accuracyController.data[index]
                                      .watchTime)}"),
                              trailing: Obx(()=> Text(_getDisplayRate(index))),

                            ),
                          ),
                        );
                      }),
              )
            ],
          ),
        ),
      ),
    );
  }

  /*
  refreshData() calls the controller and updates the stored version of the measurement database for the watch
   */
  void _refreshData() {
    //Refresh data list (excluding pending soft-deletes)
    widget.accuracyController.updateData(
        Boxes.getMeasurementsForWatch(widget.currentWatch)
            .where((record) => record.isDeleted != true)
            .toList());
    //Refresh last baseline value
    widget.accuracyController.updateLastBaseline(
        MeasurementMethods.getLastBaseLineForWatch(widget.currentWatch));
    //Add latest measurement record to controller
    widget.accuracyController.updateLastMeasurement(
      MeasurementMethods.getLatestMeasurementForWatch(widget.currentWatch)
    );
  }

  Future<void> _handleRecordPressed() async {
    if (widget.accuracyController.valueRecorded.value ||
        widget.accuracyController.isSaving.value) {
      return;
    }
    widget.accuracyController.updateIsSaving(true);
    try {
      await _addMeasurement(widget.accuracyController.selectedOffset.value);
      widget.accuracyController.updateValueRecorded(true);
    } finally {
      widget.accuracyController.updateIsSaving(false);
    }
  }

  Future<void> _addMeasurement(int offset) async {
    unawaited(
      _analytics?.logEvent(name: "accuracy_tracked").catchError((_) {}) ??
          Future<void>.value(),
    );
    double? rate;

    //Add the seconds offset
    DateTime record = widget.accuracyController.watchDateTime.value.add(Duration(seconds: offset));

    //1. Get the last baseline value - if no baseline, this MUST be treated as a baseline and no calculation
    //should be completed.
    Measurement? baseline = MeasurementMethods.getLastBaseLineForWatch(widget.currentWatch);
    final bool isBaseline = baseline == null || widget.accuracyController.baseLine.value;
    if (baseline == null) {
      widget.accuracyController.updateBaseline(true);
    }
    final bool calculateRate = !isBaseline;

    //2. Get the atomic time from the server (waiting briefly if initial NTP sync is still in flight),
    //or default to system time if not synced
    if (!WristCheckConfig.enableTimeOverride && !SntpService.isSynced) {
      await _ntpSyncFuture?.timeout(const Duration(seconds: 3), onTimeout: () {});
    }
    DateTime timestamp = WristCheckConfig.enableTimeOverride
        ? WristCheckConfig.getNow()
        : SntpService.now;

    //3. Save the record (at this point rate is null)
    final int index = await MeasurementMethods.addMeasurement(
      widget.currentWatch.key,
      isBaseline,
      timestamp,
      record,
      rate,
    );

    //4. If this is not a baseline calculate the rate
    if (calculateRate && timestamp.isAfter(baseline.atomicTime)) {
      final savedRecord = MeasurementMethods.getMeasurementByIndex(index);
      if (savedRecord != null) {
        rate = AccuracyHelper.calculateRate(baseline, savedRecord);
        await MeasurementMethods.addRateToRecord(index, rate);
      }
    }
    _refreshData();
    //Once a measurement is made, set baseline to false ready for the next measurement
    widget.accuracyController.updateBaseline(false);
  }

  String _getDisplayRate(int index) {
    String returnText = " - ";
    //Wrap in if - if the record is a baseline, don't show a value
    if (!widget.accuracyController.data[index].baseLine) {
      double? rate;
      String unit = WristCheckFormatter.getAccuracyPeriodText(widget.accuracyController.scale.value).toLowerCase();
      // /unit = unit.substring(0,1).toUpperCase();

      rate = widget.accuracyController.data[index].rawAccuracy == null? null :
      AccuracyHelper.getScaledRate(widget.accuracyController.data[index].rawAccuracy!,widget.accuracyController.scale.value);

      if(rate != null) returnText = rate.toStringAsFixed(1);
      returnText = "$returnText\ns/$unit";
    }
    return returnText;

  }

  _getLastSyncTime() {
    return widget.accuracyController.syncTimestamp.value != null?
    WristCheckFormatter.getFormattedDateAndTime(widget.accuracyController.syncTimestamp.value!)
        : AppLocalizations.of(context)!.systemTimeInUse;
  }

  Future showAccuracyHelpBottomSheet() {
    return showModalBottomSheet(
      isScrollControlled: true,
        context: context,
        builder: (context){
          return Container(
            height: MediaQuery.of(context).size.height*0.8,
          child: AccuracyHelpBottomsheet());
        });
  }

  void _showHelpOverlayOnFirstUse() {
    //Check if this is the first time the user has used the accuracy check - if so, open the help dialog
    if(WristCheckPreferences.getShowAccuracyHelp()){
      //show help overlay on first use
      showAccuracyHelpBottomSheet();
      //Hide on future openings
      WristCheckPreferences.setShowAccuracyHelp(false);
    }
  }
}
