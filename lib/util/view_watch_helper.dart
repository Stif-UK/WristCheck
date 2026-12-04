import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:wristcheck/controllers/language_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/enums/watchviewEnum.dart';
import 'package:wristcheck/model/watches.dart';
import 'package:intl/intl.dart';
import 'package:wristcheck/util/wristcheck_formatter.dart';

class ViewWatchHelper{

  static WatchViewEnum getWatchViewState(Watches? watch, bool canEdit){
    if(watch == null){
      //State 1: Add note
      return WatchViewEnum.add;
    } else if(canEdit){
      //State 2: Edit Note
      return WatchViewEnum.edit;
    }
    //State 3(default): View Note
    return WatchViewEnum.view;
  }

  static Widget getTitle(WatchViewEnum watchviewState, Watches? currentWatch){
    String title = currentWatch == null? "" : "${currentWatch.toString()}";
    String returnText = title;
    switch(watchviewState){
      case WatchViewEnum.edit:
        returnText = AppLocalizations.of(Get.context!)!.editTitle(currentWatch!);
        break;
      case WatchViewEnum.add:
        returnText = AppLocalizations.of(Get.context!)!.addWatch;
        break;
      case WatchViewEnum.view:
        returnText = title;
        break;
    }

    return Text(returnText);
  }

  static Icon getEditIcon(bool editable){
    return !editable ? const Icon(Icons.edit) : const Icon(Icons.save);

  }

  static String getPurchaseDateToDisplay(Watches currentWatch, DateTime? purchaseDate, bool canEditPurchaseDate){
    if(canEditPurchaseDate){
      return purchaseDate != null ?  DateFormat
          .yMMMd().format(purchaseDate) : AppLocalizations.of(Get.context!)!.notRecorded;
    }else {
      return currentWatch.purchaseDate != null ? DateFormat
          .yMMMd().format(currentWatch.purchaseDate!) : AppLocalizations.of(Get.context!)!.notRecorded;
    }
  }

  static String getServiceDateToDisplay(Watches currentWatch, DateTime? lastServiceDate, bool canEditServiceDate){
    if(canEditServiceDate){
      return lastServiceDate != null ?  DateFormat
          .yMMMd().format(lastServiceDate) : AppLocalizations.of(Get.context!)!.na;
    }else {
      return currentWatch.lastServicedDate != null ? DateFormat
          .yMMMd().format(currentWatch.lastServicedDate!) : AppLocalizations.of(Get.context!)!.na;
    }
  }

  static String getLastWearDate(Watches currentWatch){
    if(currentWatch.wearList == null || currentWatch.wearList.isEmpty){
      return AppLocalizations.of(Get.context!)!.na;
    }else {
      var wearList = currentWatch.wearList;
      wearList.sort();
      return ViewWatchHelper.isDateToday(wearList.last)? AppLocalizations.of(Get.context!)!.today : WristCheckFormatter.getFormattedDate(wearList.last);
    }
  }
  
  static bool isDateToday(DateTime submittedDate){
    final now = DateTime.now();
    return now.day == submittedDate.day &&
    now.month == submittedDate.month &&
    now.year == submittedDate.year;
  }

  static DateTime? getDateFromFieldString(String dateField){
    final langController = Get.put(LanguageController());
    final l10n = AppLocalizations.of(Get.context!)!;

    if(dateField.isEmpty || dateField == l10n.notRecorded || dateField == l10n.na || dateField == "Not Recorded" || dateField == "N/A"){
      return null;
    } else {
      DateTime? parsed;
      try {
        final dateFormat = DateFormat('yMMMd', langController.language.value.toString());
        parsed = dateFormat.parse(dateField);
      } on Exception catch (_) {
        try {
          final dateFormatAlt = DateFormat('MMM d, yyyy', langController.language.value.countryCode);
          parsed = dateFormatAlt.parse(dateField);
        } on Exception catch (_) {
          try {
            final dateFormatDefault = DateFormat.yMMMd();
            parsed = dateFormatDefault.parse(dateField);
          } on Exception catch (_) {
            return null;
          }
        }
      }
      if (!Watches.isValidInputDate(parsed)) {
        return null;
      }
      return parsed;
    }
  }

  /**
   * getPrice takes a String as input and, if this is empty returns 0, otherwise it parses the string to return an integer value
   */
  static int getPrice(String price){
    return price.length == 0? 0: int.parse(price);
  }

  /**
   * getServiceInterval takes a String as input and if this is empty returns 0, otherwise it parses an integer value from the string to return
   */
  static int getIntInputValue(String serviceIntervalString){
    return serviceIntervalString.length == 0? 0: int.parse(serviceIntervalString);
  }

  static double? getDoubleFromStringInput(String inputString){
    if (inputString.isEmpty) return null;
    // Replace commas with dots to support European decimal formats during parsing
    String normalizedInput = inputString.replaceAll(',', '.');
    return double.parse(normalizedInput);
  }

  static String getWearButtonText(Watches watch){
    String returnString = AppLocalizations.of(Get.context!)!.wearToday;
    if(watch.wearList.isNotEmpty) {
      if (ViewWatchHelper.isDateToday(watch.wearList.last)) {
        returnString = AppLocalizations.of(Get.context!)!.wornToday;
      }
    }

    return returnString;
  }

  static double getWearFrequency(Watches watch) {
    if (watch.wearList.isEmpty) return 0.0;

    List<DateTime> wearList = List<DateTime>.from(watch.wearList)..sort();
    DateTime firstWorn = wearList.first;
    DateTime now = DateTime.now();

    DateTime firstWornDate = DateTime(firstWorn.year, firstWorn.month, firstWorn.day);
    DateTime nowDate = DateTime(now.year, now.month, now.day);
    int daysSinceFirstWear = nowDate.difference(firstWornDate).inDays + 1;

    return ((watch.wearList.length / daysSinceFirstWear) * 100).clamp(0.0, 100.0);
  }

}