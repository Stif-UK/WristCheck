import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wristcheck/config.dart';
import 'package:wristcheck/controllers/ai_credit_controller.dart';
import 'package:wristcheck/controllers/watchview_controller.dart';
import 'package:wristcheck/controllers/wristcheck_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/ai_watch_candidate.dart';
import 'package:wristcheck/model/enums/stats_enums/wr_units_enum.dart';
import 'package:wristcheck/model/enums/watchviewEnum.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';
import 'package:wristcheck/ui/search/add_watch_option_sheet.dart';
import 'package:wristcheck/ui/search/ai_watch_results_sheet.dart';
import 'package:wristcheck/ui/search/ai_watch_search_sheet.dart';
import 'package:wristcheck/ui/watch/tabs/dates_tab.dart';
import 'package:wristcheck/ui/watch/tabs/info_tab.dart';
import 'package:wristcheck/ui/watch/tabs/pro_data_tab.dart';
import 'package:wristcheck/ui/watch/watchview.dart';
import 'package:wristcheck/ui/widgets/watch_formfield.dart';
import 'package:wristcheck/ui/widgets/wrist_reason_title.dart';
import 'package:wristcheck/ui/wristcheck_home.dart';

AiWatchCandidate _sampleCandidate({
  AiConfidence confidence = AiConfidence.high,
  String manufacturer = 'Omega',
  String model = 'Speedmaster Professional',
  String? referenceNumber = '310.30.42.50.01.001',
}) {
  return AiWatchCandidate(
    confidence: confidence,
    matchSummary: '42mm Black Dial, Calibre 3861',
    manufacturer: manufacturer,
    model: model,
    referenceNumber: referenceNumber,
    year: 2021,
    category: 'Chronograph',
    movement: 'Mechanical - Manual',
    caseMaterial: 'Steel',
    caseDiameter: 42.0,
    caseThickness: 13.18,
    lugWidth: 20,
    lug2lug: 47.5,
    waterResistance: 50,
    weight: 138,
    crystal: 'Sapphire',
    crown: 'Push-pull',
    dateComplication: 'No Date',
    primaryColour: 'Black',
    secondaryColour: 'Silver',
    powerReserve: 50,
    winderTPD: null,
    winderTPDmax: null,
    winderDirection: '',
  );
}

void main() {
  setUp(() async {
    Get.reset();
    SharedPreferences.setMockInitialValues({
      'appPurchased': false,
      'locale': 'en_US',
    });
    await WristCheckPreferences.init();
    WristCheckConfig.enableAiWatchSearch = true;
    WristCheckConfig.acknowledgePurchase = true;
  });

  Widget wrapWithApp(Widget child) {
    return GetMaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    );
  }

  group('AddWatchOptionSheet', () {
    testWidgets('returns selected AddWatchMethod on tap', (tester) async {
      AddWatchMethod? result;

      await tester.pumpWidget(
        wrapWithApp(
          Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                result = await showModalBottomSheet<AddWatchMethod>(
                  context: context,
                  builder: (_) => const AddWatchOptionSheet(),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Search by Photo'), findsOneWidget);
      expect(find.text('Search by Make & Model'), findsOneWidget);
      expect(find.text('Enter Manually'), findsOneWidget);

      await tester.tap(find.text('Search by Make & Model'));
      await tester.pumpAndSettle();
      expect(result, AddWatchMethod.aiText);

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search by Photo'));
      await tester.pumpAndSettle();
      expect(result, AddWatchMethod.aiPhoto);

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enter Manually'));
      await tester.pumpAndSettle();
      expect(result, AddWatchMethod.manual);
    });
  });

  group('AiWatchSearchSheet', () {
    testWidgets(
        'renders Wrist Reason Search title in RobotoSlab Bold + Roboto Regular at 80%',
        (tester) async {
      final semantics = tester.ensureSemantics();
      Get.put(WristCheckController());
      Get.put(AiCreditController());

      await tester.pumpWidget(
        wrapWithApp(
          const AiWatchSearchSheet(skipBackendInit: true),
        ),
      );
      await tester.pumpAndSettle();

      final titleFinder = find.byType(WristReasonTitle);
      expect(titleFinder, findsOneWidget);
      expect(find.bySemanticsLabel('Wrist Reason Search'), findsOneWidget);

      final richText = tester.widget<RichText>(
        find.descendant(of: titleFinder, matching: find.byType(RichText)),
      );
      final rootSpan = richText.text as TextSpan;
      final innerSpan =
          (rootSpan.children != null && rootSpan.children!.length == 1)
              ? rootSpan.children!.first as TextSpan
              : rootSpan;
      final spans = innerSpan.children!.whereType<TextSpan>().toList();
      expect(spans.length, 3);
      expect(spans[0].text, 'Wrist Reason');
      expect(spans[0].style?.fontFamily, 'RobotoSlab');
      expect(spans[0].style?.fontWeight, FontWeight.w700);
      expect(spans[0].style?.letterSpacing, lessThan(0));
      expect(spans[2].text, 'Search');
      expect(spans[2].style?.fontFamily, 'Roboto');
      expect(spans[2].style?.fontWeight, FontWeight.w400);
      expect(
        spans[2].style!.fontSize! / spans[0].style!.fontSize!,
        closeTo(0.80, 0.001),
      );
      semantics.dispose();
    });

    testWidgets('shows free credit bank, dynamic costs, and bank-full state',
        (tester) async {
      final wc = Get.put(WristCheckController());
      await wc.refreshAiSearchConfig(
        enabledOverride: true,
        rewardTierOverride: 'standard',
        creditsPerAdOverride: 1,
        maxCreditBankOverride: 10,
        textSearchCostOverride: 1,
        imageSearchCostOverride: 2,
      );
      final credit = Get.put(AiCreditController());
      credit.applyServerBalance(3);

      final fakeImage = File('${Directory.systemTemp.path}/fake_watch.jpg');
      var upgradeTapped = false;

      await tester.pumpWidget(
        wrapWithApp(
          AiWatchSearchSheet(
            skipBackendInit: true,
            pickImageHandler: (_) async => fakeImage,
            onUpgradeToPro: () => upgradeTapped = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('3 / 10 Credits'), findsOneWidget);
      expect(find.text('Watch Ad (+1)'), findsOneWidget);
      expect(
        find.text('...or upgrade to WristTrack Pro for unlimited free searches'),
        findsOneWidget,
      );
      expect(find.text('Upgrade to Pro'), findsOneWidget);
      expect(find.text('Search cost: 1 credit'), findsNWidgets(2));

      await tester.tap(find.text('Upgrade to Pro'));
      await tester.pumpAndSettle();
      expect(upgradeTapped, isTrue);

      // Tapping inline ? icon next to credit balance opens credits info dialog
      await tester.tap(find.byIcon(Icons.help_outline));
      await tester.pumpAndSettle();
      expect(find.text('Why WristTrack Uses AI Credits'), findsOneWidget);
      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();
      expect(find.text('Why WristTrack Uses AI Credits'), findsNothing);

      // Attaching a photo without reference number raises cost to 2 in Tier 3 config
      await tester.tap(find.text('Attach Photo'));
      await tester.pumpAndSettle();
      expect(find.text('Search cost: 2 credits'), findsNWidgets(2));

      // Entering a reference number drops cost back to 1 credit
      final refField = find.descendant(
        of: find.widgetWithText(WatchFormField, 'Reference Number (Optional):'),
        matching: find.byType(TextFormField),
      );
      await tester.ensureVisible(refField);
      await tester.enterText(refField, '310.30.42.50.01.001');
      await tester.pumpAndSettle();
      expect(find.text('Search cost: 1 credit'), findsNWidgets(2));

      // Bank full disables Watch Ad button and shows Bank Full chip
      credit.applyServerBalance(10);
      await tester.pumpAndSettle();
      expect(find.text('10 / 10 Credits'), findsOneWidget);
      expect(find.text('Bank Full'), findsOneWidget);
      expect(find.text('Watch Ad (+1)'), findsNothing);
    });

    testWidgets('shows Pro Unlimited state for WristTrack Pro users',
        (tester) async {
      final wc = Get.put(WristCheckController());
      wc.isAppPro(true);
      Get.put(AiCreditController());

      await tester.pumpWidget(
        wrapWithApp(const AiWatchSearchSheet(skipBackendInit: true)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pro Unlimited'), findsOneWidget);
      expect(find.text('Included with WristTrack Pro'), findsOneWidget);
      expect(find.text('Watch Ad (+1)'), findsNothing);
    });

    testWidgets('validates empty input and prompts when credits insufficient',
        (tester) async {
      final wc = Get.put(WristCheckController());
      await wc.refreshAiSearchConfig(
        enabledOverride: true,
        rewardTierOverride: 'standard',
        creditsPerAdOverride: 1,
        maxCreditBankOverride: 10,
        textSearchCostOverride: 1,
        imageSearchCostOverride: 1,
      );
      final credit = Get.put(AiCreditController());
      credit.applyServerBalance(0);

      bool enteredManually = false;

      await tester.pumpWidget(
        wrapWithApp(
          Builder(
            builder: (context) => ElevatedButton(
              onPressed: () {
                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => AiWatchSearchSheet(
                    skipBackendInit: true,
                    onEnterManually: () => enteredManually = true,
                  ),
                );
              },
              child: const Text('Open Search'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Search'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Find Watch Matches'));
      await tester.tap(find.text('Find Watch Matches'));
      await tester.pumpAndSettle();
      expect(
        find.text('Attach a photo or enter both manufacturer and model.'),
        findsOneWidget,
      );

      final makeField = find.descendant(
        of: find.widgetWithText(WatchFormField, 'Manufacturer'),
        matching: find.byType(TextFormField),
      );
      final modelField = find.descendant(
        of: find.widgetWithText(WatchFormField, 'Model'),
        matching: find.byType(TextFormField),
      );
      await tester.ensureVisible(makeField);
      await tester.enterText(makeField, 'Omega');
      await tester.ensureVisible(modelField);
      await tester.enterText(modelField, 'Speedmaster');
      await tester.ensureVisible(find.text('Find Watch Matches'));
      await tester.tap(find.text('Find Watch Matches'));
      await tester.pumpAndSettle();

      expect(find.text('More Credits Needed'), findsOneWidget);
      final dialogFinder = find.byType(AlertDialog);
      expect(
        find.descendant(
          of: dialogFinder,
          matching: find.text('Cancel'),
        ),
        findsNothing,
      );
      final manualTextButton = find.descendant(
        of: dialogFinder,
        matching: find.widgetWithText(TextButton, 'Enter Manually'),
      );
      expect(manualTextButton, findsOneWidget);
      expect(
        find.descendant(
          of: dialogFinder,
          matching: find.widgetWithText(ElevatedButton, 'Upgrade to Pro'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: dialogFinder,
          matching: find.widgetWithText(ElevatedButton, 'Watch Ad (+1)'),
        ),
        findsOneWidget,
      );
      final closeIconFinder = find.descendant(
        of: dialogFinder,
        matching: find.byIcon(Icons.close),
      );
      expect(closeIconFinder, findsOneWidget);

      final whyCreditsLink = find.descendant(
        of: dialogFinder,
        matching: find.text('Why credits?'),
      );
      expect(whyCreditsLink, findsOneWidget);

      await tester.tap(whyCreditsLink);
      await tester.pumpAndSettle();
      expect(find.text('More Credits Needed'), findsNothing);
      expect(find.text('Why WristTrack Uses AI Credits'), findsOneWidget);
      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);

      // Re-open More Credits Needed to verify Enter Manually flow
      await tester.ensureVisible(find.text('Find Watch Matches'));
      await tester.tap(find.text('Find Watch Matches'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(TextButton, 'Enter Manually'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(enteredManually, isTrue);
    });

    testWidgets('runs lookup, updates balance, and returns selected candidate',
        (tester) async {
      final wc = Get.put(WristCheckController());
      await wc.refreshAiSearchConfig(
        enabledOverride: true,
        rewardTierOverride: 'standard',
        creditsPerAdOverride: 1,
        maxCreditBankOverride: 10,
        textSearchCostOverride: 1,
        imageSearchCostOverride: 1,
      );
      final credit = Get.put(AiCreditController());
      credit.applyServerBalance(5);

      AiWatchCandidate? pickedCandidate;

      await tester.pumpWidget(
        wrapWithApp(
          Builder(
            builder: (context) => ElevatedButton(
              onPressed: () {
                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => AiWatchSearchSheet(
                    skipBackendInit: true,
                    lookupHandler: ({
                      make,
                      model,
                      referenceNumber,
                      extraDetails,
                      imageFile,
                    }) async {
                      return AiWatchLookupResponse(
                        candidates: [_sampleCandidate()],
                        remainingCredits: 4,
                        costCharged: 1,
                        cacheHit: false,
                        isPro: false,
                      );
                    },
                    onCandidateSelected: (candidate, frontImage) {
                      pickedCandidate = candidate;
                    },
                  ),
                );
              },
              child: const Text('Launch'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Launch'));
      await tester.pumpAndSettle();

      final makeField = find.descendant(
        of: find.widgetWithText(WatchFormField, 'Manufacturer'),
        matching: find.byType(TextFormField),
      );
      final modelField = find.descendant(
        of: find.widgetWithText(WatchFormField, 'Model'),
        matching: find.byType(TextFormField),
      );
      await tester.ensureVisible(makeField);
      await tester.enterText(makeField, 'Omega');
      await tester.ensureVisible(modelField);
      await tester.enterText(modelField, 'Speedmaster');
      await tester.ensureVisible(find.text('Find Watch Matches'));
      await tester.tap(find.text('Find Watch Matches'));
      await tester.pumpAndSettle();

      expect(credit.balance.value, 4);
      expect(find.text('Select a Match'), findsOneWidget);
      expect(find.text('Omega Speedmaster Professional'), findsOneWidget);
      expect(find.text('High match'), findsOneWidget);

      await tester.tap(find.text('Use This Match'));
      await tester.pumpAndSettle();

      expect(pickedCandidate, isNotNull);
      expect(pickedCandidate!.manufacturer, 'Omega');
      expect(pickedCandidate!.model, 'Speedmaster Professional');
    });
  });

  group('AiWatchResultsSheet', () {
    testWidgets('respects photo toggle when selecting candidate',
        (tester) async {
      final fakeImage = File('${Directory.systemTemp.path}/fake_watch_res.jpg');
      AiWatchResultSelection? selection;

      await tester.pumpWidget(
        wrapWithApp(
          Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                selection = await showModalBottomSheet<AiWatchResultSelection>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => AiWatchResultsSheet(
                    candidates: [
                      _sampleCandidate(confidence: AiConfidence.medium),
                    ],
                    attachedPhoto: fakeImage,
                  ),
                );
              },
              child: const Text('Open Results'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Results'));
      await tester.pumpAndSettle();

      expect(find.text('Medium match'), findsOneWidget);
      expect(find.text('Use attached photo as watch image'), findsOneWidget);

      // Toggle off photo reuse
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Use This Match'));
      await tester.pumpAndSettle();

      expect(selection?.candidate?.manufacturer, 'Omega');
      expect(selection?.useAttachedPhoto, isFalse);
    });
  });

  group('WatchView.applyPrefillFields', () {
    testWidgets(
        'populates controllers/observables and validates across Info, Dates, and ProData tabs',
        (tester) async {
      final wc = Get.put(WristCheckController());
      wc.locale.value = wc.locale.value; // ensure initialized
      final watchViewController = Get.put(WatchViewController());
      watchViewController.updateInEditState(true);
      watchViewController.updateViewState(WatchViewEnum.add);

      final formKey = GlobalKey<FormState>();
      final manufacturer = TextEditingController();
      final model = TextEditingController();
      final serial = TextEditingController();
      final reference = TextEditingController();
      final modelYear = TextEditingController();
      final movement = TextEditingController();
      final category = TextEditingController();
      final primaryColour = TextEditingController();
      final secondaryColour = TextEditingController();
      final caseDiameter = TextEditingController();
      final caseThickness = TextEditingController();
      final lug2lug = TextEditingController();
      final lugWidth = TextEditingController();
      final waterResistance = TextEditingController();
      final caseMaterial = TextEditingController();
      final winderTPD = TextEditingController();
      final winderDirection = TextEditingController();
      final dateComplication = TextEditingController();
      final powerReserve = TextEditingController();
      final deliveryDate = TextEditingController();
      final purchaseDate = TextEditingController();
      final soldDate = TextEditingController();
      final timeInCollection = TextEditingController();
      final serviceInterval = TextEditingController();
      final warrantyEndDate = TextEditingController();
      final lastServicedDate = TextEditingController();
      final nextServiceDue = TextEditingController();

      addTearDown(() {
        for (final c in [
          manufacturer,
          model,
          serial,
          reference,
          modelYear,
          movement,
          category,
          primaryColour,
          secondaryColour,
          caseDiameter,
          caseThickness,
          lug2lug,
          lugWidth,
          waterResistance,
          caseMaterial,
          winderTPD,
          winderDirection,
          dateComplication,
          powerReserve,
          deliveryDate,
          purchaseDate,
          soldDate,
          timeInCollection,
          serviceInterval,
          warrantyEndDate,
          lastServicedDate,
          nextServiceDue,
        ]) {
          c.dispose();
        }
      });

      final fakeImage = File('${Directory.systemTemp.path}/prefill_front.jpg');
      final candidate = _sampleCandidate();

      final extra = WatchView.applyPrefillFields(
        candidate: candidate,
        frontImage: fakeImage,
        watchViewController: watchViewController,
        waterResistanceUnit: WRUnitsEnum.feet,
        manufacturerFieldController: manufacturer,
        modelFieldController: model,
        referenceNumberFieldController: reference,
        modelYearFieldController: modelYear,
        movementFieldController: movement,
        categoryFieldController: category,
        caseMaterialFieldController: caseMaterial,
        winderDirectionFieldController: winderDirection,
        dateComplicationFieldController: dateComplication,
        primaryColourFieldController: primaryColour,
        secondaryColourFieldController: secondaryColour,
        caseDiameterFieldController: caseDiameter,
        caseThicknessFieldController: caseThickness,
        lug2lugFieldController: lug2lug,
        lugWidthFieldController: lugWidth,
        waterResistanceFieldController: waterResistance,
        powerReserveFieldController: powerReserve,
        winderTPDFieldController: winderTPD,
      );

      expect(manufacturer.text, 'Omega');
      expect(model.text, 'Speedmaster Professional');
      expect(reference.text, '310.30.42.50.01.001');
      expect(modelYear.text, '2021');
      expect(movement.text, 'Mechanical - Manual');
      expect(watchViewController.movement.value, 'Mechanical - Manual');
      expect(category.text, 'Chronograph');
      expect(watchViewController.category.value, 'Chronograph');
      expect(caseMaterial.text, 'Steel');
      expect(caseDiameter.text, '42');
      expect(caseThickness.text, '13.18');
      expect(lug2lug.text, '47.5');
      expect(lugWidth.text, '20');
      // 50m converted to feet = 164 ft
      expect(waterResistance.text, '164');
      expect(powerReserve.text, '50');
      expect(primaryColour.text, 'Black');
      expect(secondaryColour.text, 'Silver');
      expect(watchViewController.frontImage.value?.path, fakeImage.path);
      expect(extra.weight, 138);
      expect(extra.crystal, 'Sapphire');
      expect(extra.crown, 'Push-pull');

      await tester.pumpWidget(
        wrapWithApp(
          SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Builder(
                builder: (context) => Column(
                  children: [
                    InfoTab(
                      manufacturerFieldController: manufacturer,
                      modelFieldController: model,
                      serialNumberFieldController: serial,
                      referenceNumberFieldController: reference,
                      movementFieldController: movement,
                      categoryFieldController: category,
                      primaryColourFieldController: primaryColour,
                      secondaryColourFieldController: secondaryColour,
                      bodyLarge: Theme.of(context).textTheme.bodyLarge,
                      context: context,
                    ),
                    DatesTab(
                      modelYearFieldController: modelYear,
                      deliveryDateFieldController: deliveryDate,
                      purchaseDateFieldController: purchaseDate,
                      soldDateFieldController: soldDate,
                      timeInCollectionFieldController: timeInCollection,
                      serviceIntervalFieldController: serviceInterval,
                      warrantyEndDateFieldController: warrantyEndDate,
                      lastServicedDateFieldController: lastServicedDate,
                      nextServiceDueFieldController: nextServiceDue,
                      currentWatch: null,
                    ),
                    ProDataTab(
                      caseDiameterController: caseDiameter,
                      lugWidthController: lugWidth,
                      lug2lugController: lug2lug,
                      caseThicknessController: caseThickness,
                      waterResistanceController: waterResistance,
                      caseMaterialController: caseMaterial,
                      winderTPDController: winderTPD,
                      winderDirectionController: winderDirection,
                      dateComplicationController: dateComplication,
                      powerReserveController: powerReserve,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(formKey.currentState!.validate(), isTrue);
    });
  });

  group('WristCheckHome.openAddWatchFlow', () {
    testWidgets(
        'falls back directly to manual entry with snackbar when offline',
        (tester) async {
      bool openedManual = false;
      bool openedChooser = false;
      final events = <String>[];

      await tester.pumpWidget(
        wrapWithApp(
          Builder(
            builder: (context) => ElevatedButton(
              onPressed: () {
                WristCheckHome.openAddWatchFlow(
                  context: context,
                  isAiAvailable: true,
                  connectivityChecker: () async => false,
                  onOpenManual: () => openedManual = true,
                  logEvent: (name) async => events.add(name),
                  pickMethod: () async {
                    openedChooser = true;
                    return AddWatchMethod.manual;
                  },
                );
              },
              child: const Text('Add Watch'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Add Watch'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(openedManual, isTrue);
      expect(openedChooser, isFalse);
      expect(events, contains('add_watch_fab_pressed'));
      expect(events, contains('ai_search_offline_fallback'));
      expect(find.text('Offline Mode'), findsOneWidget);
      expect(
        find.text(
          'AI Watch Search requires an internet connection. Opening manual entry.',
        ),
        findsOneWidget,
      );

      // Drain Get.snackbar auto-dismiss timer cleanly.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    });

    testWidgets('shows AddWatchOptionSheet when online and AI is available',
        (tester) async {
      bool openedManual = false;

      await tester.pumpWidget(
        wrapWithApp(
          Builder(
            builder: (context) => ElevatedButton(
              onPressed: () {
                WristCheckHome.openAddWatchFlow(
                  context: context,
                  isAiAvailable: true,
                  connectivityChecker: () async => true,
                  onOpenManual: () => openedManual = true,
                  logEvent: (_) async {},
                );
              },
              child: const Text('Add Watch'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Add Watch'));
      await tester.pumpAndSettle();

      expect(find.text('Search by Photo'), findsOneWidget);
      expect(find.text('Enter Manually'), findsOneWidget);
      expect(openedManual, isFalse);

      await tester.tap(find.text('Enter Manually'));
      await tester.pumpAndSettle();
      expect(openedManual, isTrue);
    });
  });
}
