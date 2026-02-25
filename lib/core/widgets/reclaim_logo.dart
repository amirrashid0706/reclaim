import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The official Reclaim logo as an SVG widget.
/// The logo shows "reclaim" text with two green leaves growing out of the "i".
///
/// Usage:
///   ReclaimLogo()               // default width 200
///   ReclaimLogo(width: 120)     // custom size
class ReclaimLogo extends StatelessWidget {
  const ReclaimLogo({
    super.key,
    this.width = 200,
  });

  final double width;

  @override
  Widget build(BuildContext context) {
    // Maintain aspect ratio: SVG viewBox is 400x100
    final height = width * (100 / 400);
    return SvgPicture.asset(
      'assets/images/reclaim_logo.svg',
      width: width,
      height: height,
      semanticsLabel: 'Reclaim logo',
    );
  }
}
