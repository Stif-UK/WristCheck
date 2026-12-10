import 'package:flutter/material.dart';
import 'package:wristcheck/model/enums/timeline_type_enum.dart';
import 'package:wristcheck/util/timeline_helper.dart';
import 'package:wristcheck/util/wristcheck_formatter.dart';

class WristCheckTimelineCard extends StatelessWidget {
  WristCheckTimelineCard({super.key, required this.event, this.onTap});

  final TimeLineEvent event;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bool isYear = event.type == TimeLineEventType.year;
    final Color? cardColor = isYear
        ? null
        : _lightenColour(TimeLineHelper.getTimeLineIndicatorColour(event), 0.2);

    return Padding(
      padding: const EdgeInsets.all(25),
      child: Material(
        color: cardColor ?? Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: isYear ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.all(25),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: isYear
                  ? [_getSectionText(context, event.description)]
                  : [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _getStyledText(WristCheckFormatter.getFormattedDate(event.date)),
                      ),
                      _getStyledText(event.description)
                    ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget _getSectionText(BuildContext context, String text){
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return Text(text, style: TextStyle(
    color: isDark ? Colors.white : Colors.black,
    fontSize: Theme.of(context).textTheme.headlineSmall?.fontSize,
    fontWeight: FontWeight.bold
  ),
  textAlign: TextAlign.center,);
}

Widget _getStyledText(String text){
  return Text(text, style: const TextStyle(color: Colors.black), textAlign: TextAlign.start,);
}

Color _lightenColour(Color givenColour, double amount){

    assert(amount >= 0 && amount <= 1);
    final hslColor = HSLColor.fromColor(givenColour);
    final lightenedHslColor = hslColor.withLightness((hslColor.lightness + amount).clamp(0.0, 1.0));
    return lightenedHslColor.toColor();
  }
