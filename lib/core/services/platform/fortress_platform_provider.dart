import 'dart:io' show Platform;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'fortress_platform_interface.dart';
import 'fortress_platform_android.dart';
import 'fortress_platform_windows.dart';

/// Provides the correct IFortressPlatform implementation based on platform.
final fortressPlatformProvider = Provider<IFortressPlatform>((ref) {
  if (Platform.isAndroid) {
    return FortressPlatformAndroid();
  }
  if (Platform.isWindows) {
    return FortressPlatformWindows();
  }
  // Fallback for other platforms
  return FortressPlatformWindows();
});
