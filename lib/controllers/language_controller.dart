import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';


class LanguageController extends GetxController{
  final language = parseLocale(WristCheckPreferences.getLanguage()).obs;

  static Locale parseLocale(String languageTag) {
    final parts = languageTag.split(RegExp(r'[-_]'));
    if (parts.length >= 2 && parts[1].isNotEmpty) {
      return Locale(parts[0], parts[1]);
    }
    return Locale(parts[0]);
  }

  updateLocalePref(Locale value){
    WristCheckPreferences.setLanguage(value.toLanguageTag());
    language(value);
    Get.updateLocale(value);
  }


}
