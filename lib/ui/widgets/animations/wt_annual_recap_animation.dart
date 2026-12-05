import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:rive/rive.dart';
import 'package:wristcheck/ui/widgets/icons/wt_static_icon.dart';
import 'package:wristcheck/config.dart';

class WTAnnualRecapAnimation extends StatefulWidget {
  const WTAnnualRecapAnimation({
    super.key,
    required this.fallbackIconDimensions,
    this.artboardName = 'MAIN',
    this.enoughData,
    this.daysTracked,
    this.totalWearsTracked,
    this.watchesWorn,
    this.totalBought,
    this.totalSold,
    this.topWatchStyle,
    this.topStyleCount,
    this.topStyleICON,
    this.categoryTracked,
    this.top1Watch,
    this.top1WatchWorn,
    this.topWatch1ICON,
    this.top2Watch,
    this.top2WatchWorn,
    this.topWatch2ICON,
    this.top3Watch,
    this.top3WatchWorn,
    this.topWatch3ICON,
    this.springWatchTEXT,
    this.springWatch,
    this.summerWatchTEXT,
    this.summerWatch,
    this.autumnWatchTEXT,
    this.autumnWatch,
    this.winterWatchTEXT,
    this.winterWatch,
    // Legacy / optional inputs
    this.watchStyle,
    this.timeSec,
    this.timeMin,
    this.timeHour,
    this.timeHourDIG,
    this.timeDay,
    this.timeDate,
    this.onControllerReady,
    this.onScreenshotTrigger,
    this.onFinalSlide,
    this.fit,
    this.layoutScaleFactor,
  });

  static const Size defaultDesignSize = Size(1080, 2400);
  static const double tallPhoneMaxAspectRatio = 0.50;
  static const double standardPhoneMaxAspectRatio = 0.60;
  static const Color tabletBackdropColor = Color(0xFF1C1C1C);

  /// Chooses an adaptive [Fit] and whether to render inside a centered
  /// phone-proportioned story frame based on the viewport aspect ratio.
  ///
  /// - Tall phones (`aspectRatio <= 0.50`, e.g. Pixel 4, modern iPhones):
  ///   `Fit.cover` for full-bleed playback with minimal vertical crop.
  /// - Standard `16:9` phones (`0.50 < aspectRatio <= 0.60`, e.g. iPhone SE):
  ///   `Fit.fill` so no slide edges are cropped and no side bars appear.
  /// - Tablets / iPad (`aspectRatio > 0.60`):
  ///   `Fit.contain` inside a centered story frame so proportions stay intact.
  static ({Fit fit, bool useStoryFrame}) resolveAdaptiveLayout(
    Size viewportSize,
  ) {
    if (viewportSize.width <= 0 || viewportSize.height <= 0) {
      return (fit: Fit.contain, useStoryFrame: false);
    }
    final aspectRatio = viewportSize.width / viewportSize.height;
    if (aspectRatio <= tallPhoneMaxAspectRatio) {
      return (fit: Fit.cover, useStoryFrame: false);
    }
    if (aspectRatio <= standardPhoneMaxAspectRatio) {
      return (fit: Fit.fill, useStoryFrame: false);
    }
    return (fit: Fit.contain, useStoryFrame: true);
  }

  /// Computes a `layoutScaleFactor` for [Fit.layout] so the resized artboard
  /// matches the widget's aspect ratio while remaining at least as large as
  /// [artboardSize] in both dimensions (`>= 1080x2400` for `MAIN`).
  static double computeLayoutScaleFactor({
    required Size viewportSize,
    Size artboardSize = defaultDesignSize,
  }) {
    if (viewportSize.width <= 0 ||
        viewportSize.height <= 0 ||
        artboardSize.width <= 0 ||
        artboardSize.height <= 0) {
      return 1.0;
    }
    return math.min(
      viewportSize.width / artboardSize.width,
      viewportSize.height / artboardSize.height,
    );
  }

  final double fallbackIconDimensions;
  final String artboardName;
  final bool? enoughData;
  final double? daysTracked;
  final double? totalWearsTracked;
  final double? watchesWorn;
  final double? totalBought;
  final double? totalSold;
  final String? topWatchStyle;
  final double? topStyleCount;
  final String? topStyleICON;
  final bool? categoryTracked;
  final String? top1Watch;
  final double? top1WatchWorn;
  final String? topWatch1ICON;
  final String? top2Watch;
  final double? top2WatchWorn;
  final String? topWatch2ICON;
  final String? top3Watch;
  final double? top3WatchWorn;
  final String? topWatch3ICON;
  final String? springWatchTEXT;
  final String? springWatch;
  final String? summerWatchTEXT;
  final String? summerWatch;
  final String? autumnWatchTEXT;
  final String? autumnWatch;
  final String? winterWatchTEXT;
  final String? winterWatch;

  // Legacy / optional inputs
  final String? watchStyle;
  final double? timeSec;
  final double? timeMin;
  final double? timeHour;
  final double? timeHourDIG;
  final String? timeDay;
  final double? timeDate;
  final ValueChanged<WTAnnualRecapAnimationController?>? onControllerReady;
  final VoidCallback? onScreenshotTrigger;
  final VoidCallback? onFinalSlide;
  final Fit? fit;
  final double? layoutScaleFactor;

  @override
  State<WTAnnualRecapAnimation> createState() => WTAnnualRecapAnimationState();
}

class WTAnnualRecapAnimationController {
  final RiveWidgetController controller;
  ViewModelInstance? _vmi;

  WTAnnualRecapAnimationController(this.controller) {
    _vmi = controller.viewModelInstance;
    if (_vmi == null) {
      debugPrint("WTAnnualRecapAnimation: Default viewModelInstance was null. Trying DataBind.byName('ViewModel1')...");
      try {
        controller.bind(main: DataBind.byName('ViewModel1'));
        _vmi = controller.viewModelInstance;
      } catch (e2) {
        debugPrint("WTAnnualRecapAnimation: DataBind.byName failed ($e2). Trying DataBind.byIndex(0)...");
        try {
          controller.bind(main: DataBind.byIndex(0));
          _vmi = controller.viewModelInstance;
        } catch (e3) {
          debugPrint("WTAnnualRecapAnimation: DataBind.byIndex failed ($e3). Trying DataBind.empty()...");
          try {
            controller.bind(main: DataBind.empty());
            _vmi = controller.viewModelInstance;
          } catch (e4) {
            debugPrint("WTAnnualRecapAnimation: All bind attempts failed: $e4");
          }
        }
      }
    }
  }

  void setNumber(String name, double value) {
    try {
      _vmi?.number(name)?.value = value;
    } catch (e) {
      debugPrint("Error setting number '$name': $e");
    }
  }

  void setString(String name, String value) {
    try {
      _vmi?.string(name)?.value = value;
    } catch (e) {
      debugPrint("Error setting string '$name': $e");
    }
  }

  void setEnum(String name, String value) {
    try {
      _vmi?.enumerator(name)?.value = value;
    } catch (e) {
      debugPrint("Error setting enum '$name': $e");
    }
  }

  void setBoolean(String name, bool value) {
    try {
      _vmi?.boolean(name)?.value = value;
    } catch (e) {
      debugPrint("Error setting boolean '$name': $e");
    }
  }

  void fireTrigger(String name) {
    try {
      _vmi?.trigger(name)?.trigger();
    } catch (e) {
      debugPrint("Error firing trigger '$name': $e");
    }
  }

  final List<(ViewModelInstanceObservableValue<bool>, void Function(bool))> _boolSubscriptions = [];

  void addTriggerListener(String name, void Function(bool) listener) {
    try {
      final triggerProp = _vmi?.trigger(name);
      if (triggerProp == null) {
        debugPrint("WTAnnualRecapAnimation: trigger '$name' not found on ViewModel");
        return;
      }
      triggerProp.addListener(listener);
      _boolSubscriptions.add((triggerProp, listener));
    } catch (e) {
      debugPrint("Error adding trigger listener '$name': $e");
    }
  }

  void addBooleanListener(
    String name,
    void Function(bool) listener, {
    bool notifyInitial = false,
  }) {
    try {
      final boolProp = _vmi?.boolean(name);
      if (boolProp == null) {
        debugPrint("WTAnnualRecapAnimation: boolean '$name' not found on ViewModel");
        return;
      }
      boolProp.addListener(listener);
      _boolSubscriptions.add((boolProp, listener));
      if (notifyInitial) {
        listener(boolProp.value);
      }
    } catch (e) {
      debugPrint("Error adding boolean listener '$name': $e");
    }
  }

  void dispose() {
    for (final (prop, listener) in _boolSubscriptions) {
      prop.removeListener(listener);
      prop.dispose();
    }
    _boolSubscriptions.clear();
  }
}

class WTAnnualRecapAnimationState extends State<WTAnnualRecapAnimation> {
  late final _fileLoader = FileLoader.fromAsset(
    'assets/animation/wristtrack_rewind 03_12.riv',
    riveFactory: Factory.flutter,
  );
  WTAnnualRecapAnimationController? _animController;
  Size? _originalArtboardSize;

  void _onScreenshotTrigger(bool _) {
    widget.onScreenshotTrigger?.call();
  }

  void _onFinalSlideChanged(bool isFinalSlide) {
    if (isFinalSlide) {
      widget.onFinalSlide?.call();
    }
  }

  @override
  void dispose() {
    _animController?.dispose();
    _fileLoader.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant WTAnnualRecapAnimation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_animController != null) {
      _applyInputs(widget, _animController!);
    }
  }

  void _applyInputs(WTAnnualRecapAnimation w, WTAnnualRecapAnimationController ctrl) {
    if (w.enoughData != null) ctrl.setBoolean('enoughData', w.enoughData!);
    if (w.daysTracked != null) ctrl.setNumber('daysTracked', w.daysTracked!);
    if (w.totalWearsTracked != null) ctrl.setNumber('totalWearsTracked', w.totalWearsTracked!);
    if (w.watchesWorn != null) ctrl.setNumber('watchesWorn', w.watchesWorn!);
    if (w.totalBought != null) ctrl.setNumber('totalBought', w.totalBought!);
    if (w.totalSold != null) ctrl.setNumber('totalSold', w.totalSold!);
    if (w.topWatchStyle != null) ctrl.setString('topStyleTEXT', w.topWatchStyle!);
    if (w.topStyleCount != null) ctrl.setNumber('topStyleCount', w.topStyleCount!);
    if (w.topStyleICON != null) ctrl.setEnum('topStyleICON', w.topStyleICON!);
    if (w.categoryTracked != null) ctrl.setBoolean('categoryTracked', w.categoryTracked!);
    if (w.top1Watch != null) ctrl.setString('top1WatchTEXT', w.top1Watch!);
    if (w.top1WatchWorn != null) ctrl.setNumber('top1WatchWorn', w.top1WatchWorn!);
    if (w.topWatch1ICON != null) ctrl.setEnum('topWatch1ICON', w.topWatch1ICON!);
    if (w.top2Watch != null) ctrl.setString('top2WatchTEXT', w.top2Watch!);
    if (w.top2WatchWorn != null) ctrl.setNumber('top2WatchWorn', w.top2WatchWorn!);
    if (w.topWatch2ICON != null) ctrl.setEnum('topWatch2ICON', w.topWatch2ICON!);
    if (w.top3Watch != null) ctrl.setString('top3WatchTEXT', w.top3Watch!);
    if (w.top3WatchWorn != null) ctrl.setNumber('top3WatchWorn', w.top3WatchWorn!);
    if (w.topWatch3ICON != null) ctrl.setEnum('topWatch3ICON', w.topWatch3ICON!);
    if (w.springWatchTEXT != null) ctrl.setString('springWatchTEXT', w.springWatchTEXT!);
    if (w.springWatch != null) ctrl.setEnum('springWatchICON', w.springWatch!);
    if (w.summerWatchTEXT != null) ctrl.setString('summerWatchTEXT', w.summerWatchTEXT!);
    if (w.summerWatch != null) ctrl.setEnum('summerWatchICON', w.summerWatch!);
    if (w.autumnWatchTEXT != null) ctrl.setString('autumnWatchTEXT', w.autumnWatchTEXT!);
    if (w.autumnWatch != null) ctrl.setEnum('autumnWatchICON', w.autumnWatch!);
    if (w.winterWatchTEXT != null) ctrl.setString('winterWatchTEXT', w.winterWatchTEXT!);
    if (w.winterWatch != null) ctrl.setEnum('winterWatchICON', w.winterWatch!);

    // Time & date inputs for "WristTrack rewind" clock physics animation
    if (w.timeSec != null) ctrl.setNumber('timeSec', w.timeSec!);
    if (w.timeMin != null) ctrl.setNumber('timeMin', w.timeMin!);
    if (w.timeHour != null) ctrl.setNumber('timeHour', w.timeHour!);
    if (w.timeHourDIG != null) ctrl.setNumber('timeHourDIG', w.timeHourDIG!);
    if (w.timeDate != null) ctrl.setNumber('timeDate', w.timeDate!);
    if (w.timeDay != null) ctrl.setString('timeDay', w.timeDay!);
    if (w.watchStyle != null) ctrl.setString('watchStyle', w.watchStyle!);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: WristCheckConfig.getWCColour(),
      child: RiveWidgetBuilder(
        fileLoader: _fileLoader,
        artboardSelector: ArtboardNamed(widget.artboardName),
        onLoaded: (state) {
          _animController?.dispose();
          final bounds = state.controller.artboard.bounds;
          if (bounds.width > 0 && bounds.height > 0) {
            _originalArtboardSize = Size(bounds.width, bounds.height);
          }
          final animCtrl = WTAnnualRecapAnimationController(state.controller);
          _animController = animCtrl;
          _applyInputs(widget, animCtrl);
          animCtrl.addTriggerListener('screenShotTrigger', _onScreenshotTrigger);
          animCtrl.addBooleanListener('isFinalSlide', _onFinalSlideChanged);
          widget.onControllerReady?.call(animCtrl);
        },
        onFailed: (error, stackTrace) {
          debugPrint("WTAnnualRecapAnimation onFailed (${widget.artboardName}): $error\n$stackTrace");
        },
        builder: (context, state) {
          return switch (state) {
            RiveLoading() => const Center(child: CircularProgressIndicator(color: Colors.white)),
            RiveFailed(:final error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    WtStaticIcon(dimensions: widget.fallbackIconDimensions),
                    const SizedBox(height: 12),
                    Text(
                      "Animation failed to load: $error",
                      style: const TextStyle(color: Colors.white70, fontSize: 13),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
            RiveLoaded(:final controller) => LayoutBuilder(
              builder: (context, constraints) {
                final artboardSize = _originalArtboardSize ??
                    WTAnnualRecapAnimation.defaultDesignSize;
                final viewportSize = constraints.biggest;
                final adaptive = widget.fit == null
                    ? WTAnnualRecapAnimation.resolveAdaptiveLayout(viewportSize)
                    : (fit: widget.fit!, useStoryFrame: false);

                if (adaptive.fit == Fit.layout) {
                  final scaleFactor = widget.layoutScaleFactor ??
                      WTAnnualRecapAnimation.computeLayoutScaleFactor(
                        viewportSize: viewportSize,
                        artboardSize: artboardSize,
                      );
                  return RiveWidget(
                    controller: controller,
                    fit: Fit.layout,
                    layoutScaleFactor: scaleFactor,
                    hitTestBehavior: RiveHitTestBehavior.opaque,
                  );
                }

                final riveWidget = RiveWidget(
                  controller: controller,
                  fit: adaptive.fit,
                  hitTestBehavior: RiveHitTestBehavior.opaque,
                );

                if (!adaptive.useStoryFrame ||
                    artboardSize.width <= 0 ||
                    artboardSize.height <= 0) {
                  return riveWidget;
                }

                return Container(
                  color: WTAnnualRecapAnimation.tabletBackdropColor,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 20,
                  ),
                  child: AspectRatio(
                    aspectRatio: artboardSize.width / artboardSize.height,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.45),
                            blurRadius: 28,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: riveWidget,
                    ),
                  ),
                );
              },
            ),
          };
        },
      ),
    );
  }
}

