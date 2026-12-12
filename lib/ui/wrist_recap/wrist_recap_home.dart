import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:wristcheck/boxes.dart';
import 'package:wristcheck/controllers/ai_recap_insight_controller.dart';
import 'package:wristcheck/controllers/language_controller.dart';
import 'package:wristcheck/controllers/wrist_recap_controller.dart';
import 'package:wristcheck/controllers/wristcheck_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/ai_recap_insight.dart';
import 'package:wristcheck/model/enums/wrist_recap_enums.dart';
import 'package:wristcheck/ui/widgets/bottomsheets/wrist_recap_bottomsheet.dart';
import 'package:wristcheck/ui/widgets/responsive_two_column_grid.dart';
import 'package:wristcheck/ui/widgets/wrist_track_bottom_nav_bar.dart';
import 'package:wristcheck/ui/wrist_recap/wrist_recap_segments/ai_recap_insight_card.dart';
import 'package:wristcheck/ui/wrist_recap/wrist_recap_segments/annual_segments/top_brand_monthly.dart';
import 'package:wristcheck/ui/wrist_recap/wrist_recap_segments/annual_segments/top_category_monthly.dart';
import 'package:wristcheck/ui/wrist_recap/wrist_recap_segments/annual_segments/top_watch_monthly.dart';
import 'package:wristcheck/ui/wrist_recap/wrist_recap_segments/collection_movement.dart';
import 'package:wristcheck/ui/wrist_recap/wrist_recap_segments/brand_chart.dart';
import 'package:wristcheck/ui/wrist_recap/wrist_recap_segments/category_chart.dart';
import 'package:wristcheck/ui/wrist_recap/wrist_recap_segments/colour_chart.dart';
import 'package:wristcheck/ui/wrist_recap/wrist_recap_segments/wear_chart.dart';
import 'package:wristcheck/ui/wrist_recap/wrist_recap_segments/status_wear_chart.dart';
import 'package:wristcheck/ui/wrist_recap/wrist_recap_segments/watches_worn_carousel.dart';
import 'package:wristcheck/ui/wrist_recap/wrist_recap_segments/wrist_recap_insights.dart';
import 'package:wristcheck/ui/wrist_recap/wrist_recap_widgets/ai_recap_share_sheet.dart';
import 'package:wristcheck/ui/wrist_recap/wrist_recap_widgets/empty_data.dart';
import 'package:wristcheck/util/helper_classes.dart';
import 'package:wristcheck/util/recap_insight_payload_builder.dart';

class WristRecapHome extends StatefulWidget {
  const WristRecapHome({
    super.key,
    this.month,
    this.year,
    this.selectedOption = WristRecapEnums.monthly,
  });

  final int? month;
  final int? year;
  final WristRecapEnums selectedOption;

  @override
  State<WristRecapHome> createState() => _WristRecapHomeState();
}

class _WristRecapHomeState extends State<WristRecapHome> {
  late final WristRecapController recapController;
  late final WristCheckController wristCheckController;
  late final AiRecapInsightController aiRecapController;
  Worker? _aiRecapSyncWorker;
  bool _isActive = true;
  String _localeTag = 'en';

  @override
  void initState() {
    super.initState();
    recapController = Get.isRegistered<WristRecapController>()
        ? Get.find<WristRecapController>()
        : Get.put(WristRecapController());
    wristCheckController = Get.isRegistered<WristCheckController>()
        ? Get.find<WristCheckController>()
        : Get.put(WristCheckController());
    aiRecapController = Get.isRegistered<AiRecapInsightController>()
        ? Get.find<AiRecapInsightController>()
        : Get.put(AiRecapInsightController());

    try {
      FirebaseAnalytics.instance.logScreenView(screenName: "wrist_recap_v2");
    } catch (_) {}

    if (widget.month != null) recapController.updateMonth(widget.month!);
    if (widget.year != null) recapController.updateYear(widget.year!);
    recapController.setRecapOption(widget.selectedOption);
    recapController.refresh();

    _attachAiRecapSyncWorker();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _isActive) {
        _syncAiRecapInsight();
      }
    });
  }

  void _attachAiRecapSyncWorker() {
    _aiRecapSyncWorker?.dispose();
    final List<RxInterface<dynamic>> triggers = [
      recapController.month,
      recapController.year,
      recapController.selectedRecapOption,
      wristCheckController.aiRecapConfig,
      wristCheckController.isAppPro,
    ];
    if (Get.isRegistered<LanguageController>()) {
      triggers.add(Get.find<LanguageController>().language);
    }
    _aiRecapSyncWorker = everAll(triggers, (_) => _syncAiRecapInsight());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _localeTag = Localizations.maybeLocaleOf(context)?.toLanguageTag() ??
        (Get.isRegistered<LanguageController>()
            ? Get.find<LanguageController>().language.value.toLanguageTag()
            : 'en');
  }

  @override
  void deactivate() {
    _isActive = false;
    _aiRecapSyncWorker?.dispose();
    _aiRecapSyncWorker = null;
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _isActive = true;
    _attachAiRecapSyncWorker();
  }

  @override
  void dispose() {
    _isActive = false;
    _aiRecapSyncWorker?.dispose();
    _aiRecapSyncWorker = null;
    super.dispose();
  }

  void _syncAiRecapInsight() {
    if (!mounted || !_isActive) return;
    final String localeTag = Get.isRegistered<LanguageController>()
        ? Get.find<LanguageController>().language.value.toLanguageTag()
        : _localeTag;
    aiRecapController.syncForPeriod(
      allWatches: Boxes.getAllNonArchivedWatches(),
      periodType: recapController.selectedRecapOption.value,
      month: recapController.month.value,
      year: recapController.year.value,
      locale: localeTag,
    );
  }

  void _openShareSheet(
    BuildContext context, {
    AiRecapInsight? insightOverride,
  }) {
    final l10n = AppLocalizations.of(context);
    final selectedOpt = recapController.selectedRecapOption.value;
    final periodHeaderText = recapController.getRecapHeaderText(context);
    final wornList = List<WornWatchesClass>.from(recapController.watchesWorn);
    final totalWears =
        wornList.fold<int>(0, (sum, item) => sum + item.count);
    final daysInPeriod = recapController.getDaysInPeriod();
    final double? wearsPerDay =
        daysInPeriod > 0 && totalWears > 0 ? totalWears / daysInPeriod : null;
    final topBrand = recapController.brandsWorn.isNotEmpty
        ? recapController.brandsWorn.first.manufacturer
        : null;
    final rawTopCategory = recapController.categoriesWorn.isNotEmpty
        ? recapController.categoriesWorn.first.category
        : null;
    final topCategory = (rawTopCategory != null &&
            (l10n == null || rawTopCategory != l10n.unknown))
        ? rawTopCategory
        : null;
    final isAiSupported =
        RecapInsightPayloadBuilder.isSupportedPeriod(selectedOpt);
    final insight = insightOverride ??
        (isAiSupported ? aiRecapController.currentInsight.value : null);

    AiRecapShareSheet.show(
      context,
      insight: insight,
      periodType: selectedOpt,
      periodHeaderText: periodHeaderText,
      watchesWorn: wornList,
      payload: isAiSupported ? aiRecapController.currentPayload.value : null,
      month: recapController.month.value,
      year: recapController.year.value,
      startDate: recapController.startDate.value,
      endDate: recapController.endDate.value,
      topBrand: topBrand,
      topCategory: topCategory,
      wearsPerDay: wearsPerDay,
      boughtCount: recapController.watchesBought.length,
      soldCount: recapController.watchesSold.length,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Wrist Recap"),
        actions: [
          Obx(() {
            final hasData = _dataExists(
              recapController.watchesWorn.isNotEmpty,
              recapController.watchesBought.isNotEmpty,
              recapController.watchesSold.isNotEmpty,
            );
            if (!hasData) return const SizedBox.shrink();
            return IconButton(
              icon: const Icon(Icons.share_outlined),
              tooltip: AppLocalizations.of(context)?.aiRecapShareTooltip,
              onPressed: () => _openShareSheet(context),
            );
          }),
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: IconButton(
              icon: const FaIcon(FontAwesomeIcons.sliders),
              onPressed: () {
                showModalBottomSheet(
                  isScrollControlled: true,
                  context: context,
                  builder: (context) {
                    return WristRecapBottomsheet();
                  },
                );
              },
            ),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SafeArea(
            top: false,
            bottom: false,
            child: Obx(() {
              bool showNavigation =
                  recapController.selectedRecapOption.value ==
                          WristRecapEnums.monthly ||
                      recapController.selectedRecapOption.value ==
                          WristRecapEnums.annually;
              return Row(
                children: [
                  if (showNavigation)
                    IconButton(
                      icon: const FaIcon(FontAwesomeIcons.chevronLeft),
                      onPressed: () => recapController.decrementMonth(),
                    ),
                  Expanded(
                    child: Card(
                      elevation: 4,
                      margin: const EdgeInsets.all(8.0),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Obx(() => Padding(
                                padding: const EdgeInsets.all(8.0),
                                child: Text(
                                  recapController.getRecapHeaderText(context),
                                  style:
                                      Theme.of(context).textTheme.headlineSmall,
                                  textAlign: TextAlign.center,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              )),
                        ],
                      ),
                    ),
                  ),
                  if (showNavigation)
                    IconButton(
                      icon: const FaIcon(FontAwesomeIcons.chevronRight),
                      onPressed: () => recapController.incrementMonth(),
                    ),
                ],
              );
            }),
          ),
          const Divider(
            thickness: 2,
          ),
          Expanded(
            child: SafeArea(
              top: false,
              right: false,
              child: Obx(() {
                final hasWorn = recapController.watchesWorn.isNotEmpty;
                final hasMovement = recapController.watchesBought.isNotEmpty ||
                    recapController.watchesSold.isNotEmpty;

                if (!_dataExists(
                  hasWorn,
                  recapController.watchesBought.isNotEmpty,
                  recapController.watchesSold.isNotEmpty,
                )) {
                  return WristRecapEmptyData();
                }

                final selectedOpt = recapController.selectedRecapOption.value;
                final bool isAnnual = selectedOpt == WristRecapEnums.annually;
                final bool showTopWatchMonthly = isAnnual &&
                    recapController.topWatchMonthly
                        .any((element) => element.count > 0);
                final bool showBrandChart =
                    recapController.duplicateBrand.value;
                final bool showTopBrandMonthly = isAnnual &&
                    showBrandChart &&
                    recapController.topBrandMonthly
                        .any((element) => element.count > 0);
                final bool showCategoryChart =
                    recapController.categoriesWorn.length > 1;
                final bool showTopCategoryMonthly = isAnnual &&
                    showCategoryChart &&
                    recapController.topCategoryMonthly
                        .any((element) => element.count > 0);
                final bool showStatusChart =
                    recapController.statusWorn.length > 1;
                final bool showColourChart =
                    recapController.coloursWorn.isNotEmpty;

                final bool showAiInsightBanner =
                    wristCheckController.isAiRecapInsightsAvailable &&
                        RecapInsightPayloadBuilder.isSupportedPeriod(
                          selectedOpt,
                        );
                final periodHeaderText =
                    recapController.getRecapHeaderText(context);
                final Widget? aiInsightBanner = showAiInsightBanner
                    ? AiRecapInsightCard(
                        periodType: selectedOpt,
                        month: recapController.month.value,
                        year: recapController.year.value,
                        periodHeaderText: periodHeaderText,
                        onSharePressed: (insight) => _openShareSheet(
                          context,
                          insightOverride: insight,
                        ),
                      )
                    : null;

                final List<Widget> cards = [
                  if (hasWorn) WearChart(),
                  if (hasWorn) WristRecapInsights(),
                  if (showTopWatchMonthly) const TopWatchMonthly(),
                  if (hasMovement) CollectionMovement(),
                  if (showBrandChart) const BrandChart(),
                  if (showTopBrandMonthly) const TopBrandMonthly(),
                  if (showCategoryChart) CategoryChart(),
                  if (showTopCategoryMonthly) const TopCategoryMonthly(),
                  if (showStatusChart) StatusWearChart(),
                  if (showColourChart) const WristRecapColourChart(),
                ];

                return ResponsiveWristRecapBody(
                  aiInsightBanner: aiInsightBanner,
                  watchesWornCarousel: hasWorn ? WatchesWornCarousel() : null,
                  cards: cards,
                  packColumns: recapController.packCharts.value,
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  bool _dataExists(bool watchesWorn, bool watchesBought, bool watchesSold) {
    return watchesWorn || watchesBought || watchesSold;
  }
}

class ResponsiveWristRecapBody extends StatelessWidget {
  const ResponsiveWristRecapBody({
    super.key,
    this.aiInsightBanner,
    this.watchesWornCarousel,
    required this.cards,
    this.breakpoint = WristTrackBottomNavBar.largeScreenBreakpoint,
    this.maxWidth = 1200.0,
    this.packColumns = true,
  });

  final Widget? aiInsightBanner;
  final Widget? watchesWornCarousel;
  final List<Widget> cards;
  final double breakpoint;
  final double maxWidth;
  final bool packColumns;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (aiInsightBanner != null) aiInsightBanner!,
              if (watchesWornCarousel != null) watchesWornCarousel!,
              if (cards.isNotEmpty)
                ResponsiveTwoColumnGrid(
                  breakpoint: breakpoint,
                  horizontalSpacing: 0.0,
                  maxWidth: maxWidth,
                  packColumns: packColumns,
                  children: cards,
                ),
              const SizedBox(height: 50),
            ],
          ),
        ),
      ),
    );
  }
}
