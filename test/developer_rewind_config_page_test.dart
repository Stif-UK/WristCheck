import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wristcheck/model/wristcheck_preferences.dart';
import 'package:wristcheck/ui/developer/developer_rewind_config_page.dart';
import 'package:wristcheck/ui/developer/developer_stats.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting();
  });

  setUp(() async {
    Get.reset();
    SharedPreferences.setMockInitialValues({
      'appPurchased': false,
      'locale': 'en_US',
    });
    await WristCheckPreferences.init();
  });

  testWidgets('DeveloperStats Info tab opens DeveloperRewindConfigPage', (tester) async {
    await tester.pumpWidget(
      const GetMaterialApp(
        home: DeveloperStats(
          initialTabIndex: 1,
          wristRewindEnabledOverride: false,
          wristRewindNotificationEnabledOverride: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final tile = find.text('Preview Annual Recap Animation');
    expect(tile, findsOneWidget);

    await tester.tap(tile);
    await tester.pumpAndSettle();

    expect(find.byType(DeveloperRewindConfigPage), findsOneWidget);
    expect(find.text('Use Current Watch Data'), findsOneWidget);
    expect(find.text('Launch with Custom Inputs'), findsOneWidget);
  });

  testWidgets('DeveloperRewindConfigPage switches presets and toggles clock inputs', (tester) async {
    await tester.pumpWidget(
      const GetMaterialApp(
        home: DeveloperRewindConfigPage(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('enoughData'), findsOneWidget);
    expect(find.text('categoryTracked'), findsOneWidget);

    await tester.tap(find.text('Preset: Empty / Low Data'));
    await tester.pumpAndSettle();

    final enoughSwitch = tester.widget<SwitchListTile>(
      find.widgetWithText(SwitchListTile, 'enoughData'),
    );
    final categorySwitch = tester.widget<SwitchListTile>(
      find.widgetWithText(SwitchListTile, 'categoryTracked'),
    );
    expect(enoughSwitch.value, isFalse);
    expect(categorySwitch.value, isFalse);

    await tester.scrollUntilVisible(
      find.text('Use Current Device Time'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Use Current Device Time'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('timeDate'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('timeSec'), findsOneWidget);
    expect(find.text('timeDate'), findsOneWidget);
  });

  testWidgets('DeveloperStats Database tab shows Regenerate Cloud UUIDs warning dialog', (tester) async {
    await tester.pumpWidget(
      const GetMaterialApp(
        home: DeveloperStats(
          initialTabIndex: 2,
          wristRewindEnabledOverride: false,
          wristRewindNotificationEnabledOverride: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final tile = find.text('Regenerate Cloud UUIDs (Clone Backup)');
    expect(tile, findsOneWidget);
    expect(
      find.textContaining('Warning: Mints brand-new UUIDs'),
      findsOneWidget,
    );

    await tester.tap(tile);
    await tester.pumpAndSettle();

    expect(find.text('Regenerate Cloud UUIDs?'), findsOneWidget);
    expect(
      find.textContaining('Do NOT run this on a live account'),
      findsOneWidget,
    );
    expect(find.text('Regenerate UUIDs'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Regenerate Cloud UUIDs?'), findsNothing);
  });
}
