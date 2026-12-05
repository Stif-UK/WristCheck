import 'package:flutter_test/flutter_test.dart';
import 'package:wristcheck/model/moonphase_methods.dart';

void main() {
  group('MoonPhaseMethods', () {
    test('getDaysSinceLastNewMoon on reference date is 0', () {
      final DateTime refNewMoon = DateTime.utc(2000, 1, 6, 18, 14);
      final days = MoonPhaseMethods.getDaysSinceLastNewMoon(refNewMoon);
      expect(days, equals(0));
    });

    test('getDaysSinceLastNewMoon on reference date + 10 days is 10', () {
      final DateTime date = DateTime.utc(2000, 1, 16, 18, 14);
      final days = MoonPhaseMethods.getDaysSinceLastNewMoon(date);
      expect(days, equals(10));
    });

    test('getDaysSinceLastNewMoon is always between 0 and 30', () {
      final days = MoonPhaseMethods.getDaysSinceLastNewMoon(DateTime.now());
      expect(days, greaterThanOrEqualTo(0));
      expect(days, lessThanOrEqualTo(30));
    });

    test('getDaysSinceLastFullMoon on reference new moon is 15', () {
      final DateTime refNewMoon = DateTime.utc(2000, 1, 6, 18, 14);
      final days = MoonPhaseMethods.getDaysSinceLastFullMoon(refNewMoon);
      expect(days, equals(15));
    });

    test('getDaysSinceLastFullMoon on full moon is 0', () {
      final DateTime refNewMoon = DateTime.utc(2000, 1, 6, 18, 14);
      const double synodicMonth = 29.530588853;
      final DateTime fullMoon = refNewMoon.add(
        Duration(milliseconds: (0.5 * synodicMonth * 24 * 60 * 60 * 1000).ceil()),
      );
      final days = MoonPhaseMethods.getDaysSinceLastFullMoon(fullMoon);
      expect(days, equals(0));
    });

    test('getDaysSinceLastFullMoon 10 days after full moon is 10', () {
      final DateTime refNewMoon = DateTime.utc(2000, 1, 6, 18, 14);
      const double synodicMonth = 29.530588853;
      final DateTime fullMoon = refNewMoon.add(
        Duration(milliseconds: (0.5 * synodicMonth * 24 * 60 * 60 * 1000).ceil()),
      );
      final days = MoonPhaseMethods.getDaysSinceLastFullMoon(
        fullMoon.add(const Duration(days: 10)),
      );
      expect(days, equals(10));
    });

    test('getDaysSinceLastFullMoon is always between 0 and 30', () {
      final days = MoonPhaseMethods.getDaysSinceLastFullMoon(DateTime.now());
      expect(days, greaterThanOrEqualTo(0));
      expect(days, lessThanOrEqualTo(30));
    });
  });
}
