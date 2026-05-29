import 'package:flutter/services.dart';

/// Static haptic feedback utility.
///
/// Methods prefixed with `If` are gated by a boolean (usually from settings).
class HapticService {
  HapticService._();

  static void lightImpact() => HapticFeedback.lightImpact();
  static void mediumImpact() => HapticFeedback.mediumImpact();
  static void selectionClick() => HapticFeedback.selectionClick();
  static void heavyImpact() => HapticFeedback.heavyImpact();

  static void lightIf(bool enabled) {
    if (enabled) lightImpact();
  }

  static void mediumIf(bool enabled) {
    if (enabled) mediumImpact();
  }

  static void selectionIf(bool enabled) {
    if (enabled) selectionClick();
  }
}
