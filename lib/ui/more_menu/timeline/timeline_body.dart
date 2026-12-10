import 'package:flutter/material.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/ui/more_menu/timeline/wristcheck_timeline_tile.dart';
import 'package:wristcheck/util/timeline_helper.dart';

class TimelineBody extends StatelessWidget {
  const TimelineBody({
    super.key,
    required this.showPurchases,
    required this.showSold,
    required this.showServiced,
    required this.showWarranty,
    required this.orderAscending,
    required this.showNextService,
    required this.showPreOrders,
    this.onEventTap,
  });

  final bool orderAscending;
  final bool showPurchases;
  final bool showSold;
  final bool showServiced;
  final bool showNextService;
  final bool showWarranty;
  final bool showPreOrders;
  final void Function(TimeLineEvent event)? onEventTap;


  @override
  Widget build(BuildContext context) {
    //Get Data
    List<TimeLineEvent> data = TimeLineHelper.getTimeLineData(
      orderAscending,
      showPurchases,
      showSold,
      showServiced,
      showNextService,
      showWarranty,
      showPreOrders,
      context: context,
    );

    return Container(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 50.0),
        child: data.isEmpty? _getEmptyDataPage(context) : ListView.builder(
          itemCount: data.length,
          itemBuilder: (context, index){
            final event = data[index];
            return WristCheckTimelineTile(
              isFirst: index == 0,
              isLast: index == data.length-1,
              event: event,
              onTap: onEventTap != null ? () => onEventTap!(event) : null,
            );
          },
        ),
      ),
    );
  }

  //Handle empty data
  Widget _getEmptyDataPage(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          const SizedBox(height: 100,),
          Center(
            child: Text(
              AppLocalizations.of(context)!.timelineEmptyData,
              style: Theme.of(context).textTheme.bodyLarge,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}
