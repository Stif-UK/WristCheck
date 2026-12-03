import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:wristcheck/controllers/watchview_controller.dart';
import 'package:wristcheck/l10n/app_localizations.dart';
import 'package:wristcheck/model/enums/watchviewEnum.dart';
import 'package:wristcheck/ui/watch/header/watch_image_carousel.dart';
import 'package:wristcheck/ui/widgets/images/image_card_widget.dart';

void main() {
  setUp(() {
    Get.reset();
  });

  group('WatchViewController.updateImageListIndex', () {
    test('pads empty imageList instead of throwing RangeError', () {
      final controller = WatchViewController();
      expect(controller.imageList, isEmpty);

      final newCard = ImageCardWidget(image: File('/tmp/test_back.jpg'));
      controller.updateImageListIndex(newCard, 1);

      expect(controller.imageList.length, 2);
      expect(controller.imageList[0].image, isNull);
      expect(controller.imageList[1].image?.path, '/tmp/test_back.jpg');
    });

    test('updates existing slot without altering other slots', () {
      final controller = WatchViewController();
      controller.imageList.assignAll([
        ImageCardWidget(image: File('/tmp/front.jpg')),
        const ImageCardWidget(image: null),
        ImageCardWidget(image: File('/tmp/lume.jpg')),
      ]);

      final updatedCard = ImageCardWidget(image: File('/tmp/back.jpg'));
      controller.updateImageListIndex(updatedCard, 1);

      expect(controller.imageList.length, 3);
      expect(controller.imageList[0].image?.path, '/tmp/front.jpg');
      expect(controller.imageList[1].image?.path, '/tmp/back.jpg');
      expect(controller.imageList[2].image?.path, '/tmp/lume.jpg');
    });

    test('ignores negative index safely', () {
      final controller = WatchViewController();
      controller.updateImageListIndex(const ImageCardWidget(image: null), -1);

      expect(controller.imageList, isEmpty);
    });
  });

  group('WatchImageCarousel imageList & add mode reactivity', () {
    testWidgets('populates imageList on tap and rebuilds when add-mode image changes',
        (tester) async {
      final controller = Get.put(WatchViewController());
      controller.updateViewState(WatchViewEnum.add);
      expect(controller.imageList, isEmpty);

      await tester.pumpWidget(
        GetMaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: WatchImageCarousel(currentWatch: null),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tapping an empty slot should populate imageList and open source picker without RangeError.
      await tester.tap(find.byType(ImageCardWidget).first, warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(controller.imageList.length, 3);
      expect(find.byType(BottomSheet), findsOneWidget);

      // Dismiss bottom sheet
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // Updating frontImage in add mode should reactively rebuild carousel to show Image.file
      controller.updateFrontImage(File('/tmp/non_existent_front.jpg'));
      await tester.pump();

      expect(find.byType(Image), findsOneWidget);
      expect(find.byIcon(Icons.add_a_photo_outlined), findsNWidgets(2));
    });
  });
}
