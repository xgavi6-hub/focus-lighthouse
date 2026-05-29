import 'package:flutter/animation.dart';

/// Shared animation durations and curves for consistent motion across the app.
class AppAnimations {
  AppAnimations._();

  static const Duration short = Duration(milliseconds: 200);
  static const Duration medium = Duration(milliseconds: 400);
  static const Duration long = Duration(milliseconds: 600);

  static const Curve easeInOut = Curves.easeInOut;
  static const Curve decelerate = Curves.decelerate;
  static const Curve standard = Curves.easeInOutCubic;
}
