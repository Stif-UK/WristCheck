import 'package:flutter/material.dart';

/// Renders a branded "Wrist Reason <Suffix>" title (e.g. "Wrist Reason Insights"
/// or "Wrist Reason Search") with the brand name in tightly tracked Roboto Slab
/// Bold and the suffix beside it in Roboto Regular at 80% of the title font size.
class WristReasonTitle extends StatelessWidget {
  const WristReasonTitle({
    super.key,
    required this.brandTitle,
    required this.suffix,
    this.style,
  });

  final String brandTitle;
  final String suffix;
  final TextStyle? style;

  static const String brandFontFamily = 'RobotoSlab';
  static const String suffixFontFamily = 'Roboto';
  static const double suffixHeightScale = 0.80;

  @override
  Widget build(BuildContext context) {
    final effectiveStyle = style ?? DefaultTextStyle.of(context).style;
    final baseFontSize = effectiveStyle.fontSize ?? 16.0;
    final fullLabel = suffix.trim().isEmpty ? brandTitle : '$brandTitle $suffix';

    return Semantics(
      container: true,
      label: fullLabel,
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: brandTitle,
              style: effectiveStyle.copyWith(
                fontFamily: brandFontFamily,
                fontWeight: FontWeight.w700,
                fontSize: baseFontSize,
                letterSpacing: -0.5,
              ),
            ),
            if (suffix.trim().isNotEmpty) ...[
              TextSpan(
                text: ' ',
                style: effectiveStyle.copyWith(
                  fontSize: baseFontSize * 0.9,
                ),
              ),
              TextSpan(
                text: suffix,
                style: effectiveStyle.copyWith(
                  fontFamily: suffixFontFamily,
                  fontWeight: FontWeight.w400,
                  fontSize: baseFontSize * suffixHeightScale,
                  letterSpacing: 0.2,
                  color: effectiveStyle.color?.withValues(alpha: 0.82),
                ),
              ),
            ],
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
