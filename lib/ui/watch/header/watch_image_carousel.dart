import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:wristcheck/boxes.dart';
import 'package:wristcheck/controllers/watchview_controller.dart';
import 'package:wristcheck/model/enums/watchviewEnum.dart';
import 'package:wristcheck/model/watches.dart';
import 'package:wristcheck/ui/watch/header/watch_image_gallery.dart';
import 'package:wristcheck/ui/widgets/images/image_card_widget.dart';
import 'package:wristcheck/util/images_util.dart';

class WatchImageCarousel extends StatefulWidget {
  WatchImageCarousel({super.key, required this.currentWatch});
  final watchViewController = Get.put(WatchViewController());
  final Watches? currentWatch;

  @override
  State<WatchImageCarousel> createState() => _WatchImageCarouselState();
}

class _WatchImageCarouselState extends State<WatchImageCarousel> {
  late CarouselController _watchCarouselController;
  int _currentPage = 0;

  @override
  void initState() {
    try {
      _currentPage = widget.currentWatch?.primaryImageIndex ?? 0;
    } catch (_) {
      _currentPage = 0;
    }
    _watchCarouselController = CarouselController(initialItem: _currentPage);
    super.initState();
  }


  @override
  void dispose() {
    _watchCarouselController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (widget.currentWatch == null ||
          widget.watchViewController.watchViewState.value == WatchViewEnum.add) {
        return _buildCarousel(widget.currentWatch);
      }

      return ValueListenableBuilder<Box<Watches>>(
        valueListenable: Boxes.getWatches().listenable(keys: [widget.currentWatch!.key]),
        builder: (context, box, _) {
          final currentWatch = box.get(widget.currentWatch!.key) ?? widget.currentWatch!;
          return _buildCarousel(currentWatch);
        },
      );
    });
  }

  Widget _buildCarousel(Watches? currentWatch) {
    List<File?> images;
    if (widget.watchViewController.watchViewState.value != WatchViewEnum.add && currentWatch != null) {
      images = ImagesUtil.getAllImagesSync(currentWatch);
    } else {
      images = <File?>[
        widget.watchViewController.frontImage.value,
        widget.watchViewController.backImage.value,
        widget.watchViewController.lumeImage.value,
      ];
    }

    final cardWidgets = images.map((image) => ImageCardWidget(image: image)).toList();
    final Size screenSize = MediaQuery.sizeOf(context);
    final bool isLandscape = MediaQuery.orientationOf(context) == Orientation.landscape;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double availableWidth =
            constraints.hasBoundedWidth ? constraints.maxWidth : screenSize.width;
        final double defaultDimension = availableWidth * 0.8;
        final double carouselHeight = isLandscape
            ? math.min(defaultDimension, screenSize.height * 0.5)
            : defaultDimension;
        final double carouselWidth = math.min(
          availableWidth * 0.95,
          carouselHeight * cardWidgets.length,
        );

        return Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Column(
              children: [
                SizedBox(
                  width: carouselWidth,
                  height: carouselHeight,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0.0, 10.0, 0.0, 10.0),
                    child: Hero(
                      tag: "ImageCarousel",
                      child: CarouselView(
                        itemExtent: carouselHeight,
                        controller: _watchCarouselController,
                        itemSnapping: true,
                        onTap: (index) async {
                          widget.watchViewController.imageList.assignAll(cardWidgets);
                          if (cardWidgets[index].image == null ||
                              widget.watchViewController.watchViewState.value == WatchViewEnum.add) {
                            await ImagesUtil.addImageViaController(index, context, currentWatch);
                          } else {
                            Get.to(() => WatchImageGallery(watch: currentWatch!, index: index));
                          }
                        },
                        children: cardWidgets,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

/*
When in an add state, get values for temporary images from the controller (will be null if not yet added)
 */
  Future<List<File?>>addWatchImageList() async {
    return <File?>[widget.watchViewController.frontImage.value, widget.watchViewController.backImage.value, widget.watchViewController.lumeImage.value];
  }

  /*
Get the data to show on the page - this is either a list of File? objects (including null) where the page is in view/edit state, or a series of 'Add Watch' images in the case of new watch records.
 */
  Future <List<File?>> getPageData(){
    return widget.watchViewController.watchViewState.value != WatchViewEnum.add? ImagesUtil.getAllImages(widget.currentWatch!): addWatchImageList();
  }

  /*
  Prep the data - use the returned images and nulls to generate a series of either images or icons
   */
  void _prepDataList(List<File?> images) {
    widget.watchViewController.imageList.assignAll(
      images.map((image) => ImageCardWidget(image: image)).toList(),
    );
  }

}