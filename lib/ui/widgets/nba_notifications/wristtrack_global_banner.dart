import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:wristcheck/controllers/wristcheck_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/ui/widgets/icons/wt_static_icon.dart';
import 'package:wristcheck/util/global_notification_helper.dart';

class WristtrackGlobalBanner extends StatefulWidget {
  const WristtrackGlobalBanner({
    super.key,
    this.onAnalyticsEvent,
    this.onHandleBannerTap,
  });

  final void Function(String name, Map<String, Object> parameters)?
      onAnalyticsEvent;
  final void Function(BuildContext context, String actionUrl)?
      onHandleBannerTap;

  @override
  State<WristtrackGlobalBanner> createState() => _WristtrackGlobalBannerState();
}

class _WristtrackGlobalBannerState extends State<WristtrackGlobalBanner> {
  final wristCheckController = Get.find<WristCheckController>();

  FirebaseAnalytics? get _analytics {
    try {
      return FirebaseAnalytics.instance;
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    _logBannerShownIfNeeded();
  }

  String _truncateParam(String value) {
    return value.length > 100 ? value.substring(0, 100) : value;
  }

  void _logEvent(String name, Map<String, Object> parameters) {
    if (widget.onAnalyticsEvent != null) {
      widget.onAnalyticsEvent!(name, parameters);
      return;
    }
    _analytics?.logEvent(name: name, parameters: parameters);
  }

  void _logBannerShownIfNeeded() {
    final String bannerId = wristCheckController.globalBannerId.value;
    final String title = wristCheckController.globalBannerTitle.value;
    final String message = wristCheckController.globalBannerMessage.value;
    final String actionUrl = wristCheckController.globalBannerActionUrl.value;
    final String bannerType =
        wristCheckController.globalBannerType.value.toLowerCase();

    final String bannerKey =
        bannerId.isNotEmpty ? bannerId : '$title|$message|$actionUrl';
    if (!wristCheckController.markGlobalBannerShownLogged(bannerKey)) {
      return;
    }

    _logEvent('global_banner_shown', {
      'banner_id': _truncateParam(bannerId),
      'banner_type': _truncateParam(bannerType),
      'has_action_url': actionUrl.isNotEmpty.toString(),
      if (actionUrl.isNotEmpty) 'url': _truncateParam(actionUrl),
    });
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 4,
      margin: const EdgeInsets.all(8.0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: () => _handleTap(context),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.max,
          children: [
            if (wristCheckController.globalBannerDismissible.value)
              SizedBox(
                height: 80,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  mainAxisSize: MainAxisSize.max,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4.0, 4.0, 0.0, 0.0),
                      child: IconButton(
                        icon: const FaIcon(FontAwesomeIcons.xmark),
                        onPressed: _handleDismiss,
                      ),
                    )
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(0.0, 8.0, 4.0, 8.0),
              child: SizedBox(
                width: 40,
                height: 40,
                child: _buildBannerIcon(),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Text(
                        wristCheckController.globalBannerTitle.value,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ),
                    const SizedBox(height: 5,),
                    Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Text(
                        wristCheckController.globalBannerMessage.value,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                    Obx(() => wristCheckController.globalBannerExpanded.value
                        ? Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: Text(wristCheckController.globalBannerExtendedMessage.value),
                          )
                        : const SizedBox.shrink()),
                    if (wristCheckController.globalBannerShowMore.value)
                      Obx(
                        () => TextButton(
                          onPressed: _handleToggleShowMore,
                          child: Text(
                            wristCheckController.globalBannerExpanded.value
                                ? (AppLocalizations.of(context)?.showLess ?? 'Show Less')
                                : (AppLocalizations.of(context)?.showMore ?? 'Show More'),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(4.0, 16.0, 12.0, 16.0),
              child: Center(
                child: FaIcon(FontAwesomeIcons.chevronRight),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBannerIcon() {
    String type = wristCheckController.globalBannerType.value.toLowerCase();
    switch (type) {
      case 'warning':
        return const Center(
          child: FaIcon(
            FontAwesomeIcons.triangleExclamation,
            color: Colors.red,
            size: 24,
          ),
        );
      case 'info':
        return const Center(
          child: FaIcon(
            FontAwesomeIcons.circleInfo,
            color: Colors.blue,
            size: 24,
          ),
        );
      case 'announcement':
      default:
        return const WtStaticIcon(dimensions: 40);
    }
  }

  void _handleDismiss() {
    final String bannerId = wristCheckController.globalBannerId.value;
    final String bannerType =
        wristCheckController.globalBannerType.value.toLowerCase();
    final String actionUrl = wristCheckController.globalBannerActionUrl.value;

    _logEvent('global_banner_dismissed', {
      'banner_id': _truncateParam(bannerId),
      'banner_type': _truncateParam(bannerType),
      'has_action_url': actionUrl.isNotEmpty.toString(),
    });

    wristCheckController.dismissGlobalBannerNotification(bannerId);
  }

  void _handleToggleShowMore() {
    final String bannerId = wristCheckController.globalBannerId.value;
    final bool nextExpanded = !wristCheckController.globalBannerExpanded.value;

    _logEvent('global_banner_show_more_toggled', {
      'banner_id': _truncateParam(bannerId),
      'expanded': nextExpanded.toString(),
    });

    wristCheckController.toggleGlobalBannerShowMore();
  }

  void _handleTap(BuildContext context) {
    final String bannerId = wristCheckController.globalBannerId.value;
    final String bannerType =
        wristCheckController.globalBannerType.value.toLowerCase();
    final String actionUrl = wristCheckController.globalBannerActionUrl.value;

    _logEvent('global_banner_clicked', {
      'banner_id': _truncateParam(bannerId),
      'banner_type': _truncateParam(bannerType),
      'has_action_url': actionUrl.isNotEmpty.toString(),
      if (actionUrl.isNotEmpty) 'url': _truncateParam(actionUrl),
    });

    if (actionUrl.isNotEmpty) {
      _logEvent('global_banner_link_clicked', {
        'url': _truncateParam(actionUrl),
        'banner_id': _truncateParam(bannerId),
        'banner_type': _truncateParam(bannerType),
        'link_type': GlobalNotificationHelper.classifyActionUrl(actionUrl),
      });

      final tapHandler =
          widget.onHandleBannerTap ?? GlobalNotificationHelper.handleBannerTap;
      tapHandler(context, actionUrl);
    }

    wristCheckController.dismissGlobalBannerNotification(bannerId);
  }
}
