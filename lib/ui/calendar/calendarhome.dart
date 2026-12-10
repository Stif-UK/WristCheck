import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:wristcheck/controllers/wristcheck_controller.dart';
import 'package:wristcheck/copy/dialogs.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/enums/calendar_view_enum.dart';
import 'package:wristcheck/ui/ServicingWidget.dart';
import 'package:wristcheck/ui/calendar/schedule_view.dart';

class CalendarHome extends StatefulWidget {
  CalendarHome({Key? key}) : super(key: key);
  final wristCheckController = Get.put(WristCheckController());

  @override
  State<CalendarHome> createState() => _CalendarHomeState();
}

class _CalendarHomeState extends State<CalendarHome> {
  FirebaseAnalytics? get _analytics =>
      Firebase.apps.isNotEmpty ? FirebaseAnalytics.instance : null;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;

    return Obx(() {
      final selectedView = widget.wristCheckController.selectedCalendarView.value;

      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 6.0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  const SizedBox(width: 48),
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Wrap(
                          spacing: 8.0,
                          alignment: WrapAlignment.center,
                          children: CalendarViewEnum.values.map((view) {
                            return ChoiceChip(
                              label: Text(view.toLocalizedString(context)),
                              selected: selectedView == view,
                              onSelected: (bool selected) {
                                if (selected) {
                                  widget.wristCheckController.updateSelectedCalendarView(view);
                                  _analytics?.logEvent(
                                    name: "change_cal_view",
                                    parameters: {"view": view.name},
                                  );
                                }
                              },
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 48,
                    child: selectedView == CalendarViewEnum.schedule
                        ? IconButton(
                            tooltip: l.helpTab,
                            icon: const Icon(Icons.help_outline),
                            onPressed: () {
                              WristCheckDialogs.getServiceScheduleHelpDialog(context: context);
                              _analytics?.logEvent(name: "servicing_help_opened");
                            },
                          )
                        : null,
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: _buildSelectedView(selectedView),
          ),
        ],
      );
    });
  }

  Widget _buildSelectedView(CalendarViewEnum selectedView) {
    switch (selectedView) {
      case CalendarViewEnum.calendar:
        return ScheduleView();
      case CalendarViewEnum.timeline:
        return const _CalendarTimelinePlaceholder();
      case CalendarViewEnum.schedule:
        return ServicingWidget();
    }
  }
}

class _CalendarTimelinePlaceholder extends StatelessWidget {
  const _CalendarTimelinePlaceholder();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.timeline,
              size: 48,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              l.timeline,
              style: Theme.of(context).textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              l.timelinePlaceholderText,
              style: Theme.of(context).textTheme.bodyLarge,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
