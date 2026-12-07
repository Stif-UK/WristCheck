import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:wristcheck/boxes.dart';
import 'package:wristcheck/controllers/accuracy_controller.dart';
import 'package:wristcheck/controllers/watchview_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/enums/accuracy_enums/rate_unit.dart';
import 'package:wristcheck/model/measurement.dart';
import 'package:wristcheck/model/measurement_methods.dart';
import 'package:wristcheck/model/watches.dart';
import 'package:get/get.dart';
import 'package:wristcheck/ui/Accuracy.dart';
import 'package:wristcheck/util/accuracty_helper.dart';
import 'package:wristcheck/util/wristcheck_formatter.dart';

class AccuracyRow extends StatelessWidget {
  AccuracyRow({super.key,
     this.currentWatch});

  final watchViewController = Get.put(WatchViewController());
  final accuracyController = Get.put(AccuracyController());
  final Watches? currentWatch;

  @override
  Widget build(BuildContext context) {
    if (currentWatch == null) {
      return const SizedBox.shrink();
    }
    return ValueListenableBuilder<Box<Measurement>>(
      valueListenable: Boxes.getMeasurements().listenable(),
      builder: (context, _, __) {
        return Padding(
          padding: const EdgeInsets.all(8.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(0.0, 0.0, 8.0, 0.0),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                    child: Text(AppLocalizations.of(context)!.accuracyRowTitle, textAlign: TextAlign.start, style: Theme.of(context).textTheme.bodyLarge,)),
              ),
              Expanded(flex: 3, child: Text(_getAccuracyResult(context), style: Theme.of(context).textTheme.bodyLarge, textAlign: TextAlign.start,)),
              ElevatedButton(
                  child: FaIcon(FontAwesomeIcons.plus),
              onPressed: ()=> Get.to(()=> Accuracy(currentWatch: currentWatch!,)))
            ],
          ),
        );
      },
    );
  }

  String _getAccuracyResult(BuildContext context) {
    final latest = MeasurementMethods.getLatestMeasurementForWatch(currentWatch!);
    if (latest == null) return AppLocalizations.of(context)!.noRecordsTracked;
    return latest.baseLine == true
        ? AppLocalizations.of(context)!.measurementInProgress
        : _getRateText(context, latest, RateUnit.day);
  }

  String _getRateText(BuildContext context, Measurement latest, RateUnit suffix) {

    if(latest.baseLine){
      return AppLocalizations.of(context)!.measurementInProgress;
    }
    String rate = AppLocalizations.of(context)!.noRateFound;
    String prefix = "";
    if(latest.rawAccuracy != null){
      rate = WristCheckFormatter.getLocalizedDecimal(AccuracyHelper.getScaledRate(latest.rawAccuracy!, suffix), 1);
      if(latest.rawAccuracy! >= 0) prefix = "+";
    }


    String units = AppLocalizations.of(context)!.secondsPerUnit(WristCheckFormatter.getAccuracyPeriodText(suffix));
    return "$prefix$rate $units";
  }
}
