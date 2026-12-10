import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:wristcheck/boxes.dart';
import 'package:wristcheck/config.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/enums/timeline_type_enum.dart';
import 'package:wristcheck/model/watches.dart';
import 'package:wristcheck/ui/decoration/decoration_helper.dart';

import 'package:wristcheck/model/enums/watch_status_enum.dart';

class TimeLineHelper{
  static bool isDateInPast(DateTime date, {DateTime? nowOverride}) {
    final now = nowOverride ?? WristCheckConfig.getNow();
    final today = DateTime(now.year, now.month, now.day);
    final eventDay = DateTime(date.year, date.month, date.day);
    return eventDay.isBefore(today);
  }

  static List<TimeLineEvent>getTimeLineData(bool orderAscending, bool showPurchases, bool showSold, bool showServiced, bool showNextService, bool showWarranty, bool showPreOrders, {BuildContext? context, DateTime? nowOverride}){
    final l = AppLocalizations.of(context ?? Get.context!);
    if (l == null) return [];
    List<TimeLineEvent> returnList = [];
    Set<int> years = {};
    List<Watches> initialList = Boxes.getAllNonArchivedWatches();
    //Populate purchase and sale dates
    for(Watches watch in initialList){
      if(showPurchases && watch.purchaseDate != null){
        returnList.add(TimeLineEvent(TimeLineEventType.purchase, watch.purchaseDate!, l.watchNamePurchased(watch.toString()), watch: watch));
        years.add(watch.purchaseDate!.year);
      }
      if(showSold && watch.soldDate != null){
        returnList.add(TimeLineEvent(TimeLineEventType.sold, watch.soldDate!, l.watchNameSold(watch.toString()), watch: watch));
        years.add(watch.soldDate!.year);
      }
      if(showPreOrders && watch.status == WatchStatusEnum.preOrder.toDbString() && watch.deliveryDate != null){
        final deliveryDate = watch.deliveryDate!;
        final description = isDateInPast(deliveryDate, nowOverride: nowOverride)
            ? l.watchNamePreOrderWasDue(watch.toString())
            : l.watchNamePreOrderDue(watch.toString());
        returnList.add(TimeLineEvent(TimeLineEventType.preorder, deliveryDate, description, watch: watch));
      }
      if(showServiced && watch.lastServicedDate != null && watch.status == WatchStatusEnum.inCollection.toDbString()){
        returnList.add(TimeLineEvent(TimeLineEventType.lastService, watch.lastServicedDate!, l.watchNameLastServiced(watch.toString()), watch: watch));
        years.add(watch.lastServicedDate!.year);
      }
      if(showNextService && watch.nextServiceDue != null && watch.status == WatchStatusEnum.inCollection.toDbString()){
        final nextServiceDue = watch.nextServiceDue!;
        final description = isDateInPast(nextServiceDue, nowOverride: nowOverride)
            ? l.watchNameServiceWasDue(watch.toString())
            : l.watchNameNextService(watch.toString());
        returnList.add(TimeLineEvent(TimeLineEventType.nextService, nextServiceDue, description, watch: watch));
        years.add(nextServiceDue.year);
      }
      if(showWarranty && watch.warrantyEndDate != null && watch.status == WatchStatusEnum.inCollection.toDbString()){
        final warrantyEndDate = watch.warrantyEndDate!;
        final description = isDateInPast(warrantyEndDate, nowOverride: nowOverride)
            ? l.watchNameWarrantyExpired(watch.toString())
            : l.watchNameWarrantyExpires(watch.toString());
        returnList.add(TimeLineEvent(TimeLineEventType.warranty, warrantyEndDate, description, watch: watch));
        years.add(warrantyEndDate.year);
      }
    }
    
    //For each year add an event
    for(int year in years){
      DateTime trackedYear = orderAscending? DateTime(year) : DateTime(year, 12, 31, 23, 59, 59);
      returnList.add(TimeLineEvent(TimeLineEventType.year, trackedYear, year.toString()));
    }
    

    //Sort the list by date, keeping year headers before same-timestamp events
    returnList.sort((a, b) {
      final cmp = a.date.compareTo(b.date);
      if (cmp != 0) return cmp;
      if (a.type == b.type) return 0;
      if (a.type == TimeLineEventType.year) return orderAscending ? -1 : 1;
      if (b.type == TimeLineEventType.year) return orderAscending ? 1 : -1;
      return 0;
    });
    if(!orderAscending) returnList = returnList.reversed.toList();
    return returnList;

  }

  static IconData? getTimeLineIcon(TimeLineEventType? type){
    IconData? returnIcon;

    switch(type) {
      case TimeLineEventType.purchase:
        returnIcon = Icons.attach_money_outlined;// FontAwesomeIcons.dollarSign;
        break;
      case TimeLineEventType.sold:
        returnIcon = Icons.local_grocery_store; //FontAwesomeIcons.handHoldingDollar;
        break;
      case null:
        returnIcon;
        break;
      case TimeLineEventType.year:
        returnIcon = Icons.calendar_month_outlined;
        break;
      case TimeLineEventType.lastService:
        returnIcon = Icons.build_rounded;
        break;
      case TimeLineEventType.warranty:
        returnIcon = Icons.construction_outlined;
        break;
      case TimeLineEventType.nextService:
        returnIcon = Icons.handyman;
        break;
      case TimeLineEventType.preorder:
        returnIcon = Icons.mail;
        break;
    }

    return returnIcon;
  }

  static Color getTimeLineIndicatorColour(TimeLineEvent event){
    Color returnColour = Colors.grey;
    TimeLineEventType type = event.type;

    switch(type) {
      case TimeLineEventType.purchase:
        returnColour = Colors.green;
        break;
      case TimeLineEventType.sold:
        returnColour = Colors.redAccent;
        break;
      case TimeLineEventType.year:
        returnColour = Colors.grey;
        break;
      case TimeLineEventType.lastService:
        returnColour = Colors.blueAccent;
        break;
      case TimeLineEventType.warranty:
        returnColour = Colors.purpleAccent;
        break;
      case TimeLineEventType.nextService:
        returnColour = Colors.amber;
        break;
      case TimeLineEventType.preorder:
        returnColour = Colors.teal;
        break;
    }

    if(event.date.isAfter(DateTime.now())){
      returnColour = DecorationHelper.lightenColour(returnColour, 0.2);
    }

    return returnColour;
  }

  static Color getCardColour(TimeLineEvent event) {
    Color returnColour = DecorationHelper.lightenColour(TimeLineHelper.getTimeLineIndicatorColour(event), 0.2);
    if(event.date.isAfter(DateTime.now())){
      returnColour = DecorationHelper.lightenColour(returnColour, 0.2);
    }
    return returnColour;
  }
}

class TimeLineEvent{
  TimeLineEvent(
      this.type,
      this.date,
      this.description, {
      this.watch,
  });

  final TimeLineEventType type;
  final DateTime date;
  final String description;
  final Watches? watch;
}