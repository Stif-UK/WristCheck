import 'dart:async';
import 'dart:io';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/material.dart';
import 'package:wristcheck/sync/sync_service.dart';
import 'package:wristcheck/controllers/sync_controller.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:provider/provider.dart';
import 'package:wristcheck/boxes.dart';
import 'package:wristcheck/controllers/watchview_controller.dart';
import 'package:wristcheck/controllers/wristcheck_controller.dart';
import 'package:wristcheck/copy/dialogs.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/adunits.dart';
import 'package:wristcheck/model/ai_watch_candidate.dart';
import 'package:wristcheck/model/enums/category.dart';
import 'package:wristcheck/model/enums/complication_enums/date_complication_enum.dart';
import 'package:wristcheck/model/enums/movement_enum.dart';
import 'package:wristcheck/model/enums/stats_enums/case_material_enum.dart';
import 'package:wristcheck/model/enums/stats_enums/winder_direction_enum.dart';
import 'package:wristcheck/model/enums/stats_enums/wr_units_enum.dart';
import 'package:wristcheck/model/enums/watch_status_enum.dart';
import 'package:wristcheck/model/enums/watchviewEnum.dart';
import 'package:wristcheck/model/watch_methods.dart';
import 'package:wristcheck/model/watches.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';
import 'package:wristcheck/provider/adstate.dart';
import 'package:wristcheck/ui/watch/header/accuracy_row.dart';
import 'package:wristcheck/ui/watch/header/watch_image_carousel.dart';
import 'package:wristcheck/ui/watch/header/wear_row.dart';
import 'package:wristcheck/ui/watch/tabs/info_tab.dart';
import 'package:wristcheck/ui/watch/tabs/notes_tab.dart';
import 'package:wristcheck/ui/watch/tabs/pro_data_tab.dart';
import 'package:wristcheck/ui/watch/tabs/dates_tab.dart';
import 'package:wristcheck/ui/watch/header/status_favourite_header.dart';
import 'package:wristcheck/ui/watch/tabs/value_tab.dart';
import 'package:wristcheck/ui/widgets/wrist_track_bottom_nav_bar.dart';
import 'package:wristcheck/util/ad_widget_helper.dart';
import 'package:wristcheck/util/images_util.dart';
import 'package:wristcheck/util/view_watch_helper.dart';
import 'package:wristcheck/util/wristcheck_formatter.dart';

class WatchView extends StatefulWidget {
  WatchView({
    Key? key,
    this.currentWatch,
    this.prefillCandidate,
    this.prefillFrontImage,
  }) : super(key: key);

  final wristCheckController = Get.put(WristCheckController());
  final watchViewController = Get.put(WatchViewController());
  final Watches? currentWatch;
  final AiWatchCandidate? prefillCandidate;
  final File? prefillFrontImage;

  static ({
    int? weight,
    String? crystal,
    String? crown,
    int? winderTPDmax,
  }) applyPrefillFields({
    required AiWatchCandidate? candidate,
    required File? frontImage,
    required WatchViewController watchViewController,
    required WRUnitsEnum waterResistanceUnit,
    required TextEditingController manufacturerFieldController,
    required TextEditingController modelFieldController,
    required TextEditingController referenceNumberFieldController,
    required TextEditingController modelYearFieldController,
    required TextEditingController movementFieldController,
    required TextEditingController categoryFieldController,
    required TextEditingController caseMaterialFieldController,
    required TextEditingController winderDirectionFieldController,
    required TextEditingController dateComplicationFieldController,
    required TextEditingController primaryColourFieldController,
    required TextEditingController secondaryColourFieldController,
    required TextEditingController caseDiameterFieldController,
    required TextEditingController caseThicknessFieldController,
    required TextEditingController lug2lugFieldController,
    required TextEditingController lugWidthFieldController,
    required TextEditingController waterResistanceFieldController,
    required TextEditingController powerReserveFieldController,
    required TextEditingController winderTPDFieldController,
  }) {
    watchViewController.updateTabIndex(0);

    int? weight;
    String? crystal;
    String? crown;
    int? winderTPDmax;

    if (candidate != null) {
      manufacturerFieldController.text = candidate.manufacturer;
      modelFieldController.text = candidate.model;
      referenceNumberFieldController.text = candidate.referenceNumber ?? "";
      modelYearFieldController.text =
          candidate.year != null ? "${candidate.year}" : "";

      watchViewController.updateMovement(candidate.movement);
      movementFieldController.text = candidate.movement;

      watchViewController.updateCategory(candidate.category);
      categoryFieldController.text = candidate.category;

      watchViewController.updateCaseMaterial(candidate.caseMaterial);
      caseMaterialFieldController.text = candidate.caseMaterial;

      watchViewController.updateWinderDirection(candidate.winderDirection);
      winderDirectionFieldController.text = candidate.winderDirection;

      watchViewController.updateDateComplication(candidate.dateComplication);
      dateComplicationFieldController.text = candidate.dateComplication;

      primaryColourFieldController.text = candidate.primaryColour ?? "";
      secondaryColourFieldController.text = candidate.secondaryColour ?? "";

      caseDiameterFieldController.text =
          WristCheckFormatter.getLocalizedDecimal(candidate.caseDiameter);
      caseThicknessFieldController.text =
          WristCheckFormatter.getLocalizedDecimal(candidate.caseThickness);
      lug2lugFieldController.text =
          WristCheckFormatter.getLocalizedDecimal(candidate.lug2lug);
      lugWidthFieldController.text =
          candidate.lugWidth != null ? "${candidate.lugWidth}" : "";

      if (candidate.waterResistance != null) {
        final wrValue = waterResistanceUnit == WRUnitsEnum.feet
            ? (candidate.waterResistance! * 3.28084).round()
            : candidate.waterResistance!;
        waterResistanceFieldController.text = "$wrValue";
      }

      powerReserveFieldController.text =
          candidate.powerReserve != null ? "${candidate.powerReserve}" : "";
      winderTPDFieldController.text =
          candidate.winderTPD != null ? "${candidate.winderTPD}" : "";

      weight = candidate.weight;
      crystal = candidate.crystal;
      crown = candidate.crown;
      winderTPDmax = candidate.winderTPDmax;
    }

    if (frontImage != null) {
      watchViewController.updateFrontImage(frontImage);
    }

    return (
      weight: weight,
      crystal: crystal,
      crown: crown,
      winderTPDmax: winderTPDmax,
    );
  }

  @override
  State<WatchView> createState() => _WatchViewState();
}

class _WatchViewState extends State<WatchView> {

  final FirebaseAnalytics analytics = FirebaseAnalytics.instance;

  bool _isWatchFieldsInitialized = false;
  List<String> _initialFieldValues = [];
  String _initialSelectedStatus = "";
  final List<Worker> _workers = [];

  List<TextEditingController> get _editableControllers => [
    manufacturerFieldController,
    modelFieldController,
    serialNumberFieldController,
    referenceNumberFieldController,
    serviceIntervalFieldController,
    modelYearFieldController,
    notesFieldController,
    purchaseDateFieldController,
    lastServicedDateFieldController,
    movementFieldController,
    categoryFieldController,
    purchasedFromFieldController,
    soldToFieldController,
    purchasePriceFieldController,
    soldPriceFieldController,
    currentValueFieldController,
    soldDateFieldController,
    deliveryDateFieldController,
    warrantyEndDateFieldController,
    caseDiameterFieldController,
    lugWidthFieldController,
    lug2lugFieldController,
    caseThicknessFieldController,
    waterResistanceFieldController,
    caseMaterialFieldController,
    winderTPDFieldController,
    winderDirectionFieldController,
    dateComplicationFieldController,
    primaryColourFieldController,
    secondaryColourFieldController,
    powerReserveFieldController,
  ];

  void _captureInitialSnapshot() {
    _initialFieldValues = _editableControllers.map((c) => c.text).toList(growable: false);
    _initialSelectedStatus = widget.watchViewController.selectedStatus.value;
  }

  bool _hasFieldChanges() {
    if (_initialFieldValues.length != _editableControllers.length) return false;
    if (_initialSelectedStatus != widget.watchViewController.selectedStatus.value) {
      return true;
    }
    for (int i = 0; i < _editableControllers.length; i++) {
      if (_editableControllers[i].text != _initialFieldValues[i]) {
        return true;
      }
    }
    return false;
  }

  void _updateDirtyState() {
    if (!_isWatchFieldsInitialized) return;
    if (widget.watchViewController.skipBackCheck.value) {
      if (widget.watchViewController.isDirty.value) {
        widget.watchViewController.updateIsDirty(false);
      }
      return;
    }

    final state = widget.watchViewController.watchViewState.value;
    final bool dirty;
    if (state == WatchViewEnum.edit) {
      dirty = _hasFieldChanges();
    } else if (state == WatchViewEnum.add) {
      dirty = newDataInput();
    } else {
      dirty = false;
    }

    if (widget.watchViewController.isDirty.value != dirty) {
      widget.watchViewController.updateIsDirty(dirty);
    }
  }

  void _initWatchFields() {
    if (_isWatchFieldsInitialized) return;

    widget.watchViewController.updateOverrideBacknav(false);
    widget.watchViewController.updateInEditState(widget.currentWatch == null);
    widget.watchViewController.updateShowdays(false);
    widget.watchViewController.updateSkipBackCheck(false);
    widget.watchViewController.updateIsDirty(false);
    widget.watchViewController.updateViewState(ViewWatchHelper.getWatchViewState(
        widget.currentWatch, widget.watchViewController.inEditState.value));

    if (widget.currentWatch != null) {
      final w = widget.currentWatch!;
      final l10n = AppLocalizations.of(context)!;

      _manufacturer = w.manufacturer;
      _model = w.model;
      _serviceInterval = w.serviceInterval;
      _purchasedFrom = w.purchasedFrom;
      _soldTo = w.soldTo;
      _powerReserve = w.powerReserve;

      widget.watchViewController.updateSelectedStatus(w.status ?? "");
      widget.watchViewController.updateFavourite(w.favourite);
      widget.watchViewController.updatePurchasePrice(w.purchasePrice ?? 0);
      widget.watchViewController.updateSoldPrice(w.soldPrice ?? 0);
      widget.watchViewController.updateCurrentValue(w.value ?? 0);
      widget.watchViewController.updateMovement(w.movement);
      widget.watchViewController.updateCategory(w.category);
      widget.watchViewController.updateCaseMaterial(w.caseMaterial);
      widget.watchViewController.updateWinderDirection(w.winderDirection);
      widget.watchViewController.updateDateComplication(w.dateComplication);

      manufacturerFieldController.text = w.manufacturer;
      modelFieldController.text = w.model;
      serialNumberFieldController.text = w.serialNumber ?? "";
      referenceNumberFieldController.text = w.referenceNumber ?? "";
      serviceIntervalFieldController.text = w.serviceInterval.toString();

      purchaseDateFieldController.text = w.purchaseDate != null ? WristCheckFormatter.getFormattedDate(w.purchaseDate!) : l10n.notRecorded;
      soldDateFieldController.text = w.soldDate != null ? WristCheckFormatter.getFormattedDate(w.soldDate!) : l10n.notRecorded;
      deliveryDateFieldController.text = w.deliveryDate != null ? WristCheckFormatter.getFormattedDate(w.deliveryDate!) : l10n.notRecorded;
      lastServicedDateFieldController.text = w.lastServicedDate != null ? WristCheckFormatter.getFormattedDate(w.lastServicedDate!) : l10n.na;
      warrantyEndDateFieldController.text = w.warrantyEndDate != null ? WristCheckFormatter.getFormattedDate(w.warrantyEndDate!) : l10n.notRecorded;

      widget.watchViewController.updateNextServiceDue(
        WatchMethods.calculateNextService(w.purchaseDate, w.lastServicedDate, w.serviceInterval)
      );
      nextServiceDueFieldController.text = widget.watchViewController.nextServiceDue.value;

      final timeInCollectionText = WatchMethods.calculateTimeInCollection(w, widget.watchViewController.showDays.value);
      widget.watchViewController.updateTimeInCollection(timeInCollectionText);
      timeInCollectionFieldController.text = timeInCollectionText;

      notesFieldController.text = w.notes ?? "";

      movementFieldController.text = w.movement ?? WristCheckFormatter.getMovementText(MovementEnum.blank);
      categoryFieldController.text = w.category ?? WristCheckFormatter.getCategoryText(CategoryEnum.blank);
      purchasedFromFieldController.text = w.purchasedFrom ?? "";
      soldToFieldController.text = w.soldTo ?? "";

      var purchasePriceValue = w.purchasePrice;
      purchasePriceFieldController.text = purchasePriceValue != null ? purchasePriceValue.toString() : "";
      var soldPriceValue = w.soldPrice;
      soldPriceFieldController.text = soldPriceValue != null ? soldPriceValue.toString() : "";
      var currentValueValue = w.value;
      currentValueFieldController.text = currentValueValue != null ? currentValueValue.toString() : "";

      caseDiameterFieldController.text = WristCheckFormatter.getLocalizedDecimal(w.caseDiameter);
      lugWidthFieldController.text = w.lugWidth != null ? w.lugWidth.toString() : "";
      lug2lugFieldController.text = WristCheckFormatter.getLocalizedDecimal(w.lug2lug);
      caseThicknessFieldController.text = WristCheckFormatter.getLocalizedDecimal(w.caseThickness);
      waterResistanceFieldController.text = w.waterResistance != null ? "${w.waterResistance}" : "";
      caseMaterialFieldController.text = w.caseMaterial ?? WristCheckFormatter.getCaseMaterialText(CaseMaterialEnum.blank);
      winderTPDFieldController.text = w.winderTPD != null ? "${w.winderTPD}" : "";
      winderDirectionFieldController.text = w.winderDirection ?? WristCheckFormatter.getWinderDirectionText(WinderDirectionEnum.blank);
      dateComplicationFieldController.text = w.dateComplication ?? WristCheckFormatter.getDateComplicationName(DateComplicationEnum.blank);
      modelYearFieldController.text = w.year != null ? "${w.year}" : "";
      primaryColourFieldController.text = w.primaryColour ?? "";
      secondaryColourFieldController.text = w.secondaryColour ?? "";
      powerReserveFieldController.text = w.powerReserve != null ? "${w.powerReserve}" : "";
    } else {
      widget.watchViewController.updateSelectedStatus(WatchStatusEnum.inCollection.toDbString());
      widget.watchViewController.updateFrontImage(null);
      widget.watchViewController.updateBackImage(null);
      widget.watchViewController.updateLumeImage(null);
      widget.watchViewController.updatePurchasePrice(0);
      widget.watchViewController.updateSoldPrice(0);
      widget.watchViewController.updateCurrentValue(0);
      widget.watchViewController.updateMovement("");
      widget.watchViewController.updateCategory("");
      widget.watchViewController.updateFavourite(false);
      widget.watchViewController.updateCaseMaterial("");
      widget.watchViewController.updateWinderDirection("");
      widget.watchViewController.updateDateComplication("");
    }

    _captureInitialSnapshot();
    _isWatchFieldsInitialized = true;

    if (widget.currentWatch == null &&
        (widget.prefillCandidate != null || widget.prefillFrontImage != null)) {
      _applyAiPrefill();
      _updateDirtyState();
    } else {
      widget.watchViewController.updateIsDirty(false);
    }
  }

  void _applyAiPrefill() {
    final extra = WatchView.applyPrefillFields(
      candidate: widget.prefillCandidate,
      frontImage: widget.prefillFrontImage,
      watchViewController: widget.watchViewController,
      waterResistanceUnit: widget.wristCheckController.waterResistanceUnit.value,
      manufacturerFieldController: manufacturerFieldController,
      modelFieldController: modelFieldController,
      referenceNumberFieldController: referenceNumberFieldController,
      modelYearFieldController: modelYearFieldController,
      movementFieldController: movementFieldController,
      categoryFieldController: categoryFieldController,
      caseMaterialFieldController: caseMaterialFieldController,
      winderDirectionFieldController: winderDirectionFieldController,
      dateComplicationFieldController: dateComplicationFieldController,
      primaryColourFieldController: primaryColourFieldController,
      secondaryColourFieldController: secondaryColourFieldController,
      caseDiameterFieldController: caseDiameterFieldController,
      caseThicknessFieldController: caseThicknessFieldController,
      lug2lugFieldController: lug2lugFieldController,
      lugWidthFieldController: lugWidthFieldController,
      waterResistanceFieldController: waterResistanceFieldController,
      powerReserveFieldController: powerReserveFieldController,
      winderTPDFieldController: winderTPDFieldController,
    );
    _prefillWeight = extra.weight;
    _prefillCrystal = extra.crystal;
    _prefillCrown = extra.crown;
    _prefillWinderTPDmax = extra.winderTPDmax;
  }

  @override
  void initState() {
    analytics.setAnalyticsCollectionEnabled(true);
    super.initState();
    for (final controller in _editableControllers) {
      controller.addListener(_updateDirtyState);
    }
    _workers.addAll([
      ever(widget.watchViewController.watchViewState, (_) => _updateDirtyState()),
      ever(widget.watchViewController.selectedStatus, (_) => _updateDirtyState()),
      ever(widget.watchViewController.frontImage, (_) => _updateDirtyState()),
      ever(widget.watchViewController.backImage, (_) => _updateDirtyState()),
      ever(widget.watchViewController.lumeImage, (_) => _updateDirtyState()),
      ever(widget.watchViewController.skipBackCheck, (_) => _updateDirtyState()),
    ]);
  }

  //Setup Ads
  BannerAd? banner;
  bool purchaseStatus = WristCheckPreferences.getAppPurchasedStatus() ?? false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _initWatchFields();

    if (!purchaseStatus && banner == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final adState = Provider.of<AdState>(context, listen: false);
        adState.initialization.then((status) {
          if (!mounted) return;
          setState(() {
            banner = BannerAd(
                adUnitId: AdUnits.viewWatchBannerAdUnitId,
                //If the device screen is large enough display a larger ad on this screen
                size: AdSize.banner,
                request: const AdRequest(),
                listener: adState.adListener)
              ..load();
          });
        });
      });
    }
  }


  //Instance Variables
  final Set<int> _visitedTabs = {0};
  final watchBox = Boxes.getWatches();
  String _manufacturer = "";
  String _model = "";
  bool favourite = false;
  DateTime? _purchaseDate;
  DateTime? _lastServicedDate;
  int _serviceInterval = 0;
  int? watchKey; //Used to save images to newly added watches
  String? _purchasedFrom = "";
  String? _soldTo = "";
  DateTime? _soldDate;
  DateTime? _deliveryDate;
  DateTime? _warrantyEndDate;
  double? _caseDiameter;
  int? _lugWidth;
  double? _lug2lug;
  double? _caseThickness;
  int? _waterResistance;
  int? _winderTPD;
  int? _powerReserve;
  int? _prefillWeight;
  String? _prefillCrystal;
  String? _prefillCrown;
  int? _prefillWinderTPDmax;
  String? _dateComplication;
  String? _primaryColour = "";
  String? _secondaryColour = "";

  //Form Key
  final _formKey = GlobalKey<FormState>();
  final manufacturerFieldController = TextEditingController();
  final modelFieldController = TextEditingController();
  final serialNumberFieldController = TextEditingController();
  final referenceNumberFieldController = TextEditingController();
  final serviceIntervalFieldController = TextEditingController();
  final modelYearFieldController = TextEditingController();
  final notesFieldController = TextEditingController();
  final purchaseDateFieldController = TextEditingController();
  final lastServicedDateFieldController = TextEditingController();
  final nextServiceDueFieldController = TextEditingController();
  final movementFieldController = TextEditingController();
  final categoryFieldController = TextEditingController();
  final purchasedFromFieldController = TextEditingController();
  final soldToFieldController = TextEditingController();
  final purchasePriceFieldController = TextEditingController();
  final soldPriceFieldController = TextEditingController();
  final currentValueFieldController = TextEditingController();
  final timeInCollectionFieldController = TextEditingController();
  final soldDateFieldController = TextEditingController();
  final deliveryDateFieldController = TextEditingController();
  final warrantyEndDateFieldController = TextEditingController();
  final caseDiameterFieldController = TextEditingController();
  final lugWidthFieldController = TextEditingController();
  final lug2lugFieldController = TextEditingController();
  final caseThicknessFieldController = TextEditingController();
  final waterResistanceFieldController = TextEditingController();
  final caseMaterialFieldController = TextEditingController();
  final winderTPDFieldController = TextEditingController();
  final winderDirectionFieldController = TextEditingController();
  final dateComplicationFieldController = TextEditingController();
  final primaryColourFieldController = TextEditingController();
  final secondaryColourFieldController = TextEditingController();
  final powerReserveFieldController = TextEditingController();

  @override
  void dispose(){
    for (final worker in _workers) {
      worker.dispose();
    }
    for (final controller in _editableControllers) {
      controller.removeListener(_updateDirtyState);
    }
    //clean up the controller when the widget is disposed
    manufacturerFieldController.dispose();
    modelFieldController.dispose();
    serialNumberFieldController.dispose();
    referenceNumberFieldController.dispose();
    serviceIntervalFieldController.dispose();
    modelYearFieldController.dispose();
    purchaseDateFieldController.dispose();
    notesFieldController.dispose();
    lastServicedDateFieldController.dispose();
    nextServiceDueFieldController.dispose();
    movementFieldController.dispose();
    categoryFieldController.dispose();
    purchasedFromFieldController.dispose();
    soldToFieldController.dispose();
    purchasePriceFieldController.dispose();
    soldPriceFieldController.dispose();
    currentValueFieldController.dispose();
    timeInCollectionFieldController.dispose();
    soldDateFieldController.dispose();
    deliveryDateFieldController.dispose();
    warrantyEndDateFieldController.dispose();
    caseDiameterFieldController.dispose();
    lugWidthFieldController.dispose();
    lug2lugFieldController.dispose();
    caseThicknessFieldController.dispose();
    waterResistanceFieldController.dispose();
    caseMaterialFieldController.dispose();
    winderTPDFieldController.dispose();
    winderDirectionFieldController.dispose();
    dateComplicationFieldController.dispose();
    primaryColourFieldController.dispose();
    secondaryColourFieldController.dispose();
    powerReserveFieldController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    //Variable for the final tab index, to ensure next tab button shows on the correct screens when app is pro
    int finalTabIndex = widget.wristCheckController.isAppPro.value ? 4 : 3;

    String locale = WristCheckFormatter.getLocaleString(widget.wristCheckController.locale.value);

    //TODO: This method should be split - whilst form validation can happen here, the update to the watch itself should be externalised to WatchMethods
    void saveAndUpdate(){
      //Validate the form
      if (_formKey.currentState!.validate()) {
        //Ensure watch is not null
        if(widget.currentWatch != null) {
          //check if data has changed
          if(hasDataChanged()) {
            _manufacturer = manufacturerFieldController.value.text;
            _model = modelFieldController.value.text;
            //convert service interval field to int
            _serviceInterval =
                ViewWatchHelper.getIntInputValue(serviceIntervalFieldController.value.text);
            _purchaseDate =
                ViewWatchHelper.getDateFromFieldString(purchaseDateFieldController.value.text);
            _lastServicedDate = ViewWatchHelper.getDateFromFieldString(
                lastServicedDateFieldController.value.text);
            _soldDate = ViewWatchHelper.getDateFromFieldString(soldDateFieldController.value.text);
            _deliveryDate = ViewWatchHelper.getDateFromFieldString(deliveryDateFieldController.value.text);
            widget.watchViewController.updateMovement(movementFieldController.value.text);
            widget.watchViewController.updateCategory(categoryFieldController.value.text);
            _purchasedFrom = purchasedFromFieldController.value.text;
            _soldTo = soldToFieldController.value.text;
            widget.watchViewController.updatePurchasePrice(ViewWatchHelper.getPrice(purchasePriceFieldController.value.text));
            widget.watchViewController.updateSoldPrice(ViewWatchHelper.getPrice(soldPriceFieldController.value.text));
            widget.watchViewController.updateCurrentValue(ViewWatchHelper.getPrice(currentValueFieldController.value.text));
            _warrantyEndDate = ViewWatchHelper.getDateFromFieldString(warrantyEndDateFieldController.value.text);
            _caseDiameter = ViewWatchHelper.getDoubleFromStringInput(caseDiameterFieldController.value.text);
            _lugWidth = ViewWatchHelper.getIntInputValue(lugWidthFieldController.value.text);
            _lug2lug = ViewWatchHelper.getDoubleFromStringInput(lug2lugFieldController.value.text);
            _caseThickness = ViewWatchHelper.getDoubleFromStringInput(caseThicknessFieldController.value.text);
            _waterResistance = ViewWatchHelper.getIntInputValue(waterResistanceFieldController.value.text);
            widget.watchViewController.updateCaseMaterial(caseMaterialFieldController.value.text);
            _winderTPD = ViewWatchHelper.getIntInputValue(winderTPDFieldController.value.text);
            _powerReserve = powerReserveFieldController.value.text.isEmpty
                ? null
                : int.tryParse(powerReserveFieldController.value.text);
            widget.watchViewController.updateWinderDirection(winderDirectionFieldController.value.text);
            widget.watchViewController.updateDateComplication(dateComplicationFieldController.value.text);
            _primaryColour = primaryColourFieldController.value.text;
            _secondaryColour = secondaryColourFieldController.value.text;

            widget.currentWatch!.manufacturer = _manufacturer;
            widget.currentWatch!.model = _model;
            widget.currentWatch!.status = widget.watchViewController.selectedStatus.value;
            widget.currentWatch!.serialNumber =
                serialNumberFieldController.value.text;
            widget.currentWatch!.referenceNumber =
                referenceNumberFieldController.value.text;
            widget.currentWatch!.serviceInterval = _serviceInterval;
            widget.currentWatch!.purchaseDate = _purchaseDate;
            widget.currentWatch!.lastServicedDate = _lastServicedDate;
            widget.currentWatch!.nextServiceDue =
                WatchMethods.calculateNextService(
                    _purchaseDate, _lastServicedDate, _serviceInterval);
            widget.currentWatch!.notes = notesFieldController.value.text;
            widget.currentWatch!.movement = widget.watchViewController.movement.value;
            widget.currentWatch!.category = widget.watchViewController.category.value;
            widget.currentWatch!.purchasedFrom = _purchasedFrom;
            widget.currentWatch!.soldTo = _soldTo;
            widget.currentWatch!.purchasePrice = widget.watchViewController.purchasePrice.value;
            widget.currentWatch!.soldPrice = widget.watchViewController.soldPrice.value;
            widget.currentWatch!.value = widget.watchViewController.currentValue.value;
            widget.currentWatch!.soldDate = _soldDate;
            widget.currentWatch!.deliveryDate = _deliveryDate;
            widget.currentWatch!.warrantyEndDate = _warrantyEndDate;
            widget.currentWatch!.caseDiameter = _caseDiameter;
            widget.currentWatch!.lugWidth = _lugWidth;
            widget.currentWatch!.lug2lug = _lug2lug;
            widget.currentWatch!.caseThickness = _caseThickness;
            widget.currentWatch!.waterResistance = _waterResistance;
            widget.currentWatch!.caseMaterial = widget.watchViewController.caseMaterial.value;
            widget.currentWatch!.winderTPD = _winderTPD;
            widget.currentWatch!.powerReserve = _powerReserve;
            widget.currentWatch!.winderDirection = widget.watchViewController.winderDirection.value;
            widget.currentWatch!.dateComplication = widget.watchViewController.dateComplication.value;
            widget.currentWatch!.primaryColour = _primaryColour;
            widget.currentWatch!.secondaryColour = _secondaryColour;
            widget.currentWatch!.year = modelYearFieldController.value.text.isEmpty
                ? null
                : int.tryParse(modelYearFieldController.value.text);
            widget.currentWatch!.ensureInitialized();
            widget.currentWatch!.isDirty = true;
            widget.currentWatch!.updatedAt = DateTime.now().toUtc();
            widget.currentWatch!.save();
            unawaited(SyncService.syncData());
            //Update next service due in controller to refresh view
            widget.watchViewController.updateNextServiceDue(WatchMethods.calculateNextService(widget.currentWatch!.purchaseDate, widget.currentWatch!.lastServicedDate, widget.currentWatch!.serviceInterval));
          }
          Get.snackbar("$_manufacturer $_model",
              AppLocalizations.of(Get.context!)!.updatesSaved,
            snackPosition: SnackPosition.BOTTOM
          );

        }
        _captureInitialSnapshot();
        widget.watchViewController.updateInEditState(false);
        widget.watchViewController.updateViewState(WatchViewEnum.view);
        widget.watchViewController.updateIsDirty(false);

      }
    }

    Widget _saveWatchUpdateButton(){
      return Padding(
        padding: const EdgeInsets.all(10.0),
        child: Center(
            child: ElevatedButton(
                onPressed: () async {
                  await analytics.logEvent(name: "main_save_btn_press");
                  saveAndUpdate();
                },
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: EdgeInsets.all(8.0),
                      child: Icon(Icons.save),
                    ),
                    Text(AppLocalizations.of(Get.context!)!.saveUpdates),
                  ],
                )
            )
        ),
      );
    }

    //Wrap page in PopScope to give control of back navigation, in the event changes have been made but not saved
    return Obx(() {
      final isDirty = widget.watchViewController.isDirty.value;
      final overrideBackNav = widget.watchViewController.overrideBackNav.value;
      return PopScope(
        canPop: !isDirty || overrideBackNav,
        onPopInvokedWithResult: (bool didPop, dynamic result) async {
          if (didPop) return;

          // Check if changes have been made to the data on the page
          final backNavigationAllowed = await isBackNavigationAllowed();

          if (backNavigationAllowed) {
            widget.watchViewController.updateIsDirty(false);
            widget.watchViewController.updateOverrideBacknav(true);
            // Use a microtask to allow the Obx/PopScope to rebuild with canPop: true
            // before the next pop attempt. This fixes the issue where back navigation
            // would fail on the first attempt after a state change.
            Future.microtask(() {
              if (mounted) Navigator.of(context).pop();
            });
          } else {
            Get.defaultDialog(
                title: AppLocalizations.of(Get.context!)!.editWatchUnsavedChangesTitle,
                content: Text(AppLocalizations.of(Get.context!)!.editWatchUnsavedChangesCopy),
                textConfirm: AppLocalizations.of(Get.context!)!.editWatchUnsavedChangesExitOption,
                textCancel: AppLocalizations.of(Get.context!)!.editWatchUnsavedChangesContinueEditingOption,
                onConfirm: (){
                  widget.watchViewController.updateIsDirty(false);
                  widget.watchViewController.updateOverrideBacknav(true);
                  Get.back(); // Close dialog
                  Future.microtask(() {
                    if (mounted) Navigator.of(context).pop(); // Close page
                  });
                },
                onCancel: (){}
            );
          }
        },
        child: Builder(
          builder: (context) {
            final bool showRightRail =
                WristTrackBottomNavBar.isRightCutoutPortraitDevice(context);
            final List<BottomNavigationBarItem> navItems = [
              BottomNavigationBarItem(
                icon: const Icon(Icons.watch),
                label: AppLocalizations.of(Get.context!)!.infoTabLabel,
              ),
              BottomNavigationBarItem(
                icon: const FaIcon(FontAwesomeIcons.calendar),
                label: AppLocalizations.of(Get.context!)!.scheduleTabLabel,
              ),
              BottomNavigationBarItem(
                icon: const FaIcon(FontAwesomeIcons.dollarSign),
                label: AppLocalizations.of(Get.context!)!.valueTabLabel,
              ),
              if (widget.wristCheckController.isAppPro.value)
                BottomNavigationBarItem(
                  icon: const FaIcon(FontAwesomeIcons.glasses),
                  label: AppLocalizations.of(Get.context!)!.proDataTabLabel,
                ),
              BottomNavigationBarItem(
                icon: const FaIcon(FontAwesomeIcons.book),
                label: AppLocalizations.of(Get.context!)!.notesTabLabel,
              ),
            ];

            void onNavItemTap(int index) {
              if (_formKey.currentState!.validate()) {
                widget.watchViewController.updateTabIndex(index);
              }
            }

            final double leftSafePadding = MediaQuery.paddingOf(context).left;
            final double rightRailReservedWidth =
                showRightRail ? WristTrackRightNavRail.reservedContentRightWidth(context) : 0.0;

            Widget withSafeHorizontalPadding(Widget child) {
              if (showRightRail) {
                return Padding(
                  padding: EdgeInsets.only(
                    left: leftSafePadding,
                    right: rightRailReservedWidth,
                  ),
                  child: MediaQuery.removePadding(
                    context: context,
                    removeLeft: true,
                    removeRight: true,
                    child: child,
                  ),
                );
              }
              return SafeArea(
                top: false,
                bottom: false,
                child: child,
              );
            }

            final Widget watchBodyContent = Column(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                widget.wristCheckController.isAppPro.value
                    ? const SizedBox(height: 0)
                    : withSafeHorizontalPadding(
                        AdWidgetHelper.buildSmallAdSpace(banner, context),
                      ),
                Expanded(
                  child: Form(
                    key: _formKey,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final bool isLandscapeTwoPane =
                            MediaQuery.orientationOf(context) == Orientation.landscape &&
                                MediaQuery.sizeOf(context).width >= 900.0;

                        if (isLandscapeTwoPane) {
                          return withSafeHorizontalPadding(
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  flex: 4,
                                  child: SingleChildScrollView(
                                    padding: const EdgeInsets.only(bottom: 100.0),
                                    child: _buildOverviewSection(),
                                  ),
                                ),
                                const VerticalDivider(width: 1, thickness: 1),
                                Expanded(
                                  flex: 6,
                                  child: SingleChildScrollView(
                                    padding: const EdgeInsets.symmetric(horizontal: 12.0),
                                    child: _buildDetailsSection(
                                      context,
                                      locale: locale,
                                      finalTabIndex: finalTabIndex,
                                      saveWatchUpdateButton: _saveWatchUpdateButton,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        return SingleChildScrollView(
                          child: Column(
                            children: [
                              _buildOverviewSection(
                                horizontalSafePaddingWrapper: withSafeHorizontalPadding,
                              ),
                              withSafeHorizontalPadding(const Divider(thickness: 2)),
                              withSafeHorizontalPadding(
                                ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 960.0),
                                  child: _buildDetailsSection(
                                    context,
                                    locale: locale,
                                    finalTabIndex: finalTabIndex,
                                    saveWatchUpdateButton: _saveWatchUpdateButton,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            );

            return Scaffold(
                extendBody: !showRightRail,
                appBar: AppBar(
                    title: Obx(()=> ViewWatchHelper.getTitle(
                        widget.watchViewController.watchViewState.value, widget.currentWatch)),


                    actions: [
                          widget.watchViewController.watchViewState.value != WatchViewEnum.view?
                          const SizedBox.shrink() :
                          Obx(() {
                            final currentUser = Supabase.instance.client.auth.currentUser;
                            final isLoggedIn = currentUser != null && !currentUser.isAnonymous;
                            final isSyncing = SyncController.to.status.value == SyncStatusState.inProgress;
                            final isFailure = SyncController.to.status.value == SyncStatusState.syncFailure;
                            final isDirty = widget.currentWatch?.isDirty == true;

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
                            } else if (isDirty) {
                              iconData = Icons.cloud_upload;
                              iconColor = Colors.orange;
                              tooltip = "Unsynced changes";
                            } else {
                              iconData = Icons.cloud_done;
                              iconColor = Colors.green;
                              tooltip = "Up to date";
                            }

                            return Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: Tooltip(
                                message: tooltip,
                                child: Icon(iconData, color: iconColor),
                              ),
                            );
                          }),
                          Obx(()=> Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: IconButton(
                                  icon: widget.watchViewController.inEditState.value?
                                      const FaIcon(FontAwesomeIcons.floppyDisk) : const FaIcon(FontAwesomeIcons.penToSquare),
                                onPressed: () async {
                                    if(widget.watchViewController.inEditState.value){
                                      await analytics.logEvent(name: "save_edit_top_pressed");
                                      if (widget.watchViewController.watchViewState.value == WatchViewEnum.add || widget.currentWatch == null) {
                                        await _executeAddWatch();
                                      } else {
                                        saveAndUpdate();
                                      }
                                    } else
                                    {
                                      await analytics.logEvent(name: "edit_watch_pressed");
                                      widget.watchViewController.updateInEditState(true);
                                      widget.watchViewController.updateViewState(WatchViewEnum.edit);
                                    }
                                },
                              ),
                          ),
                          ),
                      Obx(()=> Padding(
                          padding: const EdgeInsets.all(0.0),
                          child: widget.watchViewController.watchViewState.value == WatchViewEnum.edit?
                              IconButton(
                                icon: FaIcon(FontAwesomeIcons.trash, color: Colors.red,),
                                  onPressed: ()=> WristCheckDialogs.showDeleteWatchDialog(context, widget.currentWatch!), )
                              :const SizedBox(height: 0,),
                        ),
                      )
                    ],

                ),
                bottomNavigationBar: showRightRail
                    ? null
                    : Obx(() => WristTrackBottomNavBar(
                          currentIndex: widget.watchViewController.tabIndex.value,
                          navBarAlignment: widget.wristCheckController.navBarAlignment.value,
                          onTap: onNavItemTap,
                          items: navItems,
                        )),
                body: showRightRail
                    ? WristTrackRightRailBody(
                        applyHorizontalPadding: false,
                        rightRail: Obx(() => WristTrackRightNavRail(
                              currentIndex: widget.watchViewController.tabIndex.value,
                              onTap: onNavItemTap,
                              items: navItems,
                            )),
                        child: watchBodyContent,
                      )
                    : watchBodyContent,
              );
          },
        ),
      );
    });
  }

  Widget _buildOverviewSection({
    Widget Function(Widget child)? horizontalSafePaddingWrapper,
  }) {
    Widget wrap(Widget child) =>
        horizontalSafePaddingWrapper != null ? horizontalSafePaddingWrapper(child) : child;

    return Obx(
      () => Column(
        children: [
          SafeArea(
            top: false,
            bottom: false,
            right: false,
            child: WatchImageCarousel(currentWatch: widget.currentWatch),
          ),
          widget.watchViewController.watchViewState.value == WatchViewEnum.view
              ? wrap(WearRow(currentWatch: widget.currentWatch))
              : const SizedBox(height: 0),
          wrap(const Divider(thickness: 2)),
          widget.watchViewController.watchViewState.value == WatchViewEnum.view
              ? wrap(AccuracyRow(currentWatch: widget.currentWatch))
              : const SizedBox(height: 0),
          wrap(const Divider(thickness: 2)),
          wrap(WatchStatusHeader(currentWatch: widget.currentWatch)),
        ],
      ),
    );
  }

  Widget _buildDetailsSection(
    BuildContext context, {
    required String locale,
    required int finalTabIndex,
    required Widget Function() saveWatchUpdateButton,
  }) {
    return Obx(() {
      int index = widget.wristCheckController.isAppPro.value
          ? widget.watchViewController.tabIndex.value
          : (widget.watchViewController.tabIndex.value > 2 ? 3 : widget.watchViewController.tabIndex.value);

      _visitedTabs.add(index);
      if (widget.watchViewController.inEditState.value) {
        _visitedTabs.addAll([0, 1, 2, 3, 4]);
      }

      return Column(
        children: [
          if (widget.prefillCandidate != null &&
              widget.watchViewController.watchViewState.value == WatchViewEnum.add)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
              child: Card(
                elevation: 1,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
                child: ListTile(
                  leading: const Icon(Icons.auto_awesome),
                  title: Text(AppLocalizations.of(context)!.aiPrefilledBannerTitle),
                  subtitle: Text(
                    AppLocalizations.of(context)!.aiPrefilledBannerSubtitle,
                  ),
                ),
              ),
            ),
          if (_visitedTabs.contains(0))
            Offstage(
              offstage: index != 0,
              child: InfoTab(
                manufacturerFieldController: manufacturerFieldController,
                modelFieldController: modelFieldController,
                serialNumberFieldController: serialNumberFieldController,
                referenceNumberFieldController: referenceNumberFieldController,
                movementFieldController: movementFieldController,
                categoryFieldController: categoryFieldController,
                primaryColourFieldController: primaryColourFieldController,
                secondaryColourFieldController: secondaryColourFieldController,
                bodyLarge: Theme.of(context).textTheme.bodyLarge,
                context: context,
              ),
            ),
          if (_visitedTabs.contains(1))
            Offstage(
              offstage: index != 1,
              child: DatesTab(
                modelYearFieldController: modelYearFieldController,
                deliveryDateFieldController: deliveryDateFieldController,
                purchaseDateFieldController: purchaseDateFieldController,
                soldDateFieldController: soldDateFieldController,
                timeInCollectionFieldController: timeInCollectionFieldController,
                serviceIntervalFieldController: serviceIntervalFieldController,
                warrantyEndDateFieldController: warrantyEndDateFieldController,
                lastServicedDateFieldController: lastServicedDateFieldController,
                nextServiceDueFieldController: nextServiceDueFieldController,
                currentWatch: widget.currentWatch,
              ),
            ),
          if (_visitedTabs.contains(2))
            Offstage(
              offstage: index != 2,
              child: ValueTab(
                purchasePriceFieldController: purchasePriceFieldController,
                purchasedFromFieldController: purchasedFromFieldController,
                soldPriceFieldController: soldPriceFieldController,
                soldToFieldController: soldToFieldController,
                currentValueFieldController: currentValueFieldController,
                currentWatch: widget.currentWatch,
                bodyLarge: Theme.of(context).textTheme.bodyLarge,
                headlineSmall: Theme.of(context).textTheme.headlineSmall,
                locale: locale,
              ),
            ),
          // Index 3: Pro Data OR Notes (if non-pro)
          if (_visitedTabs.contains(3))
            Offstage(
              offstage: index != 3,
              child: widget.wristCheckController.isAppPro.value
                  ? ProDataTab(
                      caseDiameterController: caseDiameterFieldController,
                      lugWidthController: lugWidthFieldController,
                      lug2lugController: lug2lugFieldController,
                      caseThicknessController: caseThicknessFieldController,
                      waterResistanceController: waterResistanceFieldController,
                      caseMaterialController: caseMaterialFieldController,
                      winderTPDController: winderTPDFieldController,
                      winderDirectionController: winderDirectionFieldController,
                      dateComplicationController: dateComplicationFieldController,
                      powerReserveController: powerReserveFieldController,
                    )
                  : NotesTab(notesFieldController: notesFieldController),
            ),
          // Index 4: Notes (only if pro)
          if (widget.wristCheckController.isAppPro.value && _visitedTabs.contains(4))
            Offstage(
              offstage: index != 4,
              child: NotesTab(notesFieldController: notesFieldController),
            ),

          const Divider(thickness: 2),

          // Actions Column directly beneath the active tab
          Column(
            children: [
              widget.watchViewController.watchViewState.value == WatchViewEnum.add &&
                      widget.watchViewController.tabIndex.value < finalTabIndex
                  ? _nextTabButton()
                  : const SizedBox(height: 10),
              widget.watchViewController.watchViewState.value == WatchViewEnum.add
                  ? _addWatchButton()
                  : const SizedBox(height: 0),

              widget.watchViewController.watchViewState.value == WatchViewEnum.edit
                  ? saveWatchUpdateButton()
                  : const SizedBox(height: 0),

              // Responsive bottom spacing
              widget.watchViewController.watchViewState.value == WatchViewEnum.view
                  ? const SizedBox(height: 90)
                  : const SizedBox(height: 110),
            ],
          ),
        ],
      );
    });
  }

  Widget _nextTabButton(){
    return Center(
      child: ElevatedButton(
        onPressed: () async {
          await analytics.logEvent(name: "next_tab_btn",
              parameters: {
                "current_tab": widget.watchViewController.tabIndex.value
              });
          if(_formKey.currentState!.validate()) {
            await analytics.logEvent(name: "next_tab_btn_success",
            parameters: {
              "current_tab": widget.watchViewController.tabIndex.value
            });
            widget.watchViewController.incrementTabIndex();
        }
      },
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(AppLocalizations.of(Get.context!)!.addOptionalDetails),
            Padding(
              padding: EdgeInsets.all(8.0),
              child: Icon(Icons.navigate_next),
            ),

          ],
        ),

      )
    );
  }

  Future<void> _executeAddWatch() async {
    Watches? tempWatch;
    if (_formKey.currentState!.validate()) {
      var snackTitle = "${manufacturerFieldController.value.text} ${modelFieldController.value.text}";

      _purchaseDate = ViewWatchHelper.getDateFromFieldString(purchaseDateFieldController.value.text);
      _soldDate = ViewWatchHelper.getDateFromFieldString(soldDateFieldController.value.text);
      _deliveryDate = ViewWatchHelper.getDateFromFieldString(deliveryDateFieldController.value.text);
      _lastServicedDate = ViewWatchHelper.getDateFromFieldString(lastServicedDateFieldController.value.text);
      _warrantyEndDate = ViewWatchHelper.getDateFromFieldString(warrantyEndDateFieldController.value.text);
      _serviceInterval = ViewWatchHelper.getIntInputValue(serviceIntervalFieldController.value.text);
      _caseDiameter = ViewWatchHelper.getDoubleFromStringInput(caseDiameterFieldController.value.text);
      _lugWidth = ViewWatchHelper.getIntInputValue(lugWidthFieldController.value.text);
      _lug2lug = ViewWatchHelper.getDoubleFromStringInput(lug2lugFieldController.value.text);
      _caseThickness = ViewWatchHelper.getDoubleFromStringInput(caseThicknessFieldController.value.text);
      _waterResistance = ViewWatchHelper.getIntInputValue(waterResistanceFieldController.value.text);
      _winderTPD = ViewWatchHelper.getIntInputValue(winderTPDFieldController.value.text);
      _powerReserve = powerReserveFieldController.value.text.isEmpty
          ? null
          : int.tryParse(powerReserveFieldController.value.text);
      widget.watchViewController.updatePurchasePrice(ViewWatchHelper.getPrice(purchasePriceFieldController.value.text));
      widget.watchViewController.updateSoldPrice(ViewWatchHelper.getPrice(soldPriceFieldController.value.text));
      widget.watchViewController.updateCurrentValue(ViewWatchHelper.getPrice(currentValueFieldController.value.text));

      final bool hasPendingImages =
          widget.watchViewController.frontImage.value != null ||
          widget.watchViewController.backImage.value != null ||
          widget.watchViewController.lumeImage.value != null;

      watchKey = await WatchMethods.addWatch(
        manufacturerFieldController.value.text,
        modelFieldController.value.text,
        serialNumber: serialNumberFieldController.value.text,
        favourite: favourite,
        status: widget.watchViewController.selectedStatus.value,
        purchaseDate: _purchaseDate,
        lastServicedDate: _lastServicedDate,
        serviceInterval: _serviceInterval,
        notes: notesFieldController.value.text,
        referenceNumber: referenceNumberFieldController.value.text,
        movement: movementFieldController.value.text,
        category: categoryFieldController.value.text,
        purchasedFrom: purchasedFromFieldController.value.text,
        soldTo: soldToFieldController.value.text,
        purchasePrice: widget.watchViewController.purchasePrice.value,
        soldPrice: widget.watchViewController.soldPrice.value,
        value: widget.watchViewController.currentValue.value,
        soldDate: _soldDate,
        deliveryDate: _deliveryDate,
        warrantyEndDate: _warrantyEndDate,
        caseDiameter: _caseDiameter,
        lugWidth: _lugWidth,
        lug2lug: _lug2lug,
        caseThickness: _caseThickness,
        waterResistance: _waterResistance,
        caseMaterial: caseMaterialFieldController.value.text,
        winderTPD: _winderTPD,
        winderDirection: winderDirectionFieldController.value.text,
        dateComplication: dateComplicationFieldController.value.text,
        primaryColour: primaryColourFieldController.value.text,
        secondaryColour: secondaryColourFieldController.value.text,
        powerReserve: _powerReserve,
        weight: _prefillWeight,
        crystal: _prefillCrystal,
        crown: _prefillCrown,
        winderTPDmax: _prefillWinderTPDmax,
        year: modelYearFieldController.value.text.isEmpty
            ? null
            : int.tryParse(modelYearFieldController.value.text),
        triggerSync: !hasPendingImages,
      );

      if (widget.prefillCandidate != null) {
        unawaited(
          analytics.logEvent(
            name: 'ai_search_saved',
            parameters: {
              'manufacturer': manufacturerFieldController.value.text.trim(),
            },
          ),
        );
      }

      // Save all selected images to disk before triggering sync so none are skipped
      if (widget.watchViewController.frontImage.value != null) {
        tempWatch = watchBox.get(watchKey);
        await ImagesUtil.saveImage(
          widget.watchViewController.frontImage.value!.path,
          tempWatch!,
          0,
          triggerSync: false,
        );
      }
      if (widget.watchViewController.backImage.value != null) {
        tempWatch = watchBox.get(watchKey);
        await ImagesUtil.saveImage(
          widget.watchViewController.backImage.value!.path,
          tempWatch!,
          1,
          triggerSync: false,
        );
      }
      if (widget.watchViewController.lumeImage.value != null) {
        tempWatch = watchBox.get(watchKey);
        await ImagesUtil.saveImage(
          widget.watchViewController.lumeImage.value!.path,
          tempWatch!,
          2,
          triggerSync: false,
        );
      }
      if (hasPendingImages) {
        unawaited(SyncService.syncData());
      }
      //Before Navigating back, clear the form, to prevent the back navigation being stopped
      _formKey.currentState!.reset();
      widget.watchViewController.updateFrontImage(null);
      widget.watchViewController.updateBackImage(null);
      widget.watchViewController.updateLumeImage(null);
      widget.watchViewController.updateSkipBackCheck(true);
      widget.watchViewController.updateIsDirty(false);
      widget.watchViewController.updateOverrideBacknav(true);

      Get.snackbar(
          snackTitle,
          AppLocalizations.of(Get.context!)!.addedToWatchbox,
          snackPosition: SnackPosition.BOTTOM,
          icon: const Icon(Icons.watch));

      Navigator.of(context).pop();
    }
  }

  Widget _addWatchButton(){
    return Padding(
      padding: const EdgeInsets.all(12.0),
      child: Center(
        child: ElevatedButton(
          onPressed: () async {
            await analytics.logEvent(name: "add_watch_pressed");
            await _executeAddWatch();
          },
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(8.0),
                child: Icon(Icons.save),
              ),
              Text(AppLocalizations.of(Get.context!)!.addWatch),
            ],
          ),
        ),
      ),
    );
  }

  Future<bool> isBackNavigationAllowed() async {
    bool allowed = true;
    bool editChanges = (widget.watchViewController.watchViewState.value == WatchViewEnum.edit && _hasFieldChanges());
    bool addChanges = (widget.watchViewController.watchViewState.value == WatchViewEnum.add && newDataInput());

    if (!widget.watchViewController.skipBackCheck.value) {
      if(editChanges || addChanges){
        await analytics.logEvent(name: "edit_pop_dialog",
            parameters: {
              "adding_watch": addChanges.toString(),
              "editing_watch": editChanges.toString()
            });
        allowed = false;
      }
    }

    return allowed;
  }

  bool hasDataChanged(){
    bool returnValue = false;
    
    if (widget.currentWatch == null) return false;

    if(widget.currentWatch!.status != widget.watchViewController.selectedStatus.value ||
      widget.currentWatch!.manufacturer != manufacturerFieldController.value.text ||
      widget.currentWatch!.model != modelFieldController.value.text ||
      widget.currentWatch!.soldPrice != ViewWatchHelper.getPrice(soldPriceFieldController.value.text) ||
      widget.currentWatch!.purchasePrice != ViewWatchHelper.getPrice(purchasePriceFieldController.value.text) ||
      widget.currentWatch!.value != ViewWatchHelper.getPrice(currentValueFieldController.value.text) ||
      widget.currentWatch!.category != categoryFieldController.value.text ||
      widget.currentWatch!.soldTo != soldToFieldController.value.text ||
      widget.currentWatch!.purchasedFrom != purchasedFromFieldController.value.text ||
      widget.currentWatch!.movement != movementFieldController.value.text ||
      widget.currentWatch!.lastServicedDate != ViewWatchHelper.getDateFromFieldString(lastServicedDateFieldController.value.text) ||
      widget.currentWatch!.purchaseDate != ViewWatchHelper.getDateFromFieldString(purchaseDateFieldController.value.text) ||
      widget.currentWatch!.serviceInterval != ViewWatchHelper.getIntInputValue(serviceIntervalFieldController.value.text) ||
      widget.currentWatch!.notes != notesFieldController.value.text ||
      widget.currentWatch!.referenceNumber != referenceNumberFieldController.value.text ||
      widget.currentWatch!.serialNumber != serialNumberFieldController.value.text ||
      widget.currentWatch!.soldDate != ViewWatchHelper.getDateFromFieldString(soldDateFieldController.value.text) ||
      widget.currentWatch!.deliveryDate != ViewWatchHelper.getDateFromFieldString(deliveryDateFieldController.value.text) ||
      widget.currentWatch!.warrantyEndDate != ViewWatchHelper.getDateFromFieldString(warrantyEndDateFieldController.value.text) ||
      widget.currentWatch!.caseDiameter != ViewWatchHelper.getDoubleFromStringInput(caseDiameterFieldController.value.text) ||
      widget.currentWatch!.lugWidth != ViewWatchHelper.getIntInputValue(lugWidthFieldController.value.text) ||
      widget.currentWatch!.lug2lug != ViewWatchHelper.getDoubleFromStringInput(lug2lugFieldController.value.text) ||
      widget.currentWatch!.caseThickness != ViewWatchHelper.getDoubleFromStringInput(caseThicknessFieldController.value.text) ||
      widget.currentWatch!.waterResistance != ViewWatchHelper.getIntInputValue(waterResistanceFieldController.value.text) ||
      widget.currentWatch!.caseMaterial != caseMaterialFieldController.value.text ||
      widget.currentWatch!.winderTPD != ViewWatchHelper.getIntInputValue(winderTPDFieldController.value.text) ||
      widget.currentWatch!.winderDirection != winderDirectionFieldController.value.text ||
      widget.currentWatch!.dateComplication != dateComplicationFieldController.value.text ||
      widget.currentWatch!.primaryColour != primaryColourFieldController.value.text ||
      widget.currentWatch!.secondaryColour != secondaryColourFieldController.value.text ||
      widget.currentWatch!.powerReserve != (powerReserveFieldController.value.text.isEmpty ? null : int.tryParse(powerReserveFieldController.value.text)) ||
      widget.currentWatch!.year != (modelYearFieldController.value.text.isEmpty ? null : int.tryParse(modelYearFieldController.value.text))
    ){
      returnValue = true;
    }
    return returnValue;
  }

  bool newDataInput(){
    bool returnValue = false;
    if(widget.watchViewController.frontImage.value != null ||
        widget.watchViewController.backImage.value != null ||
        widget.watchViewController.lumeImage.value != null ||
        _hasFieldChanges()
    ){
      returnValue = true;
    }

    return returnValue;
  }
}
