import 'package:flutter/material.dart';
import 'package:wristcheck/l10n/app_localizations.dart';

enum CalendarViewEnum { calendar, timeline, schedule }

extension CalendarViewEnumExtension on CalendarViewEnum {
  String toLocalizedString(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    switch (this) {
      case CalendarViewEnum.calendar:
        return l.calendar;
      case CalendarViewEnum.timeline:
        return l.timeline;
      case CalendarViewEnum.schedule:
        return l.scheduleViewTitle;
    }
  }
}
