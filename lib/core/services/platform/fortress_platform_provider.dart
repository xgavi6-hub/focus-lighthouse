import 'dart:io' show Platform;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/providers/settings_defaults.dart';
import 'package:focus_lighthouse/core/storage/account_preferences.dart';
import 'package:focus_lighthouse/core/services/diagnostics.dart';
import 'fortress_app_whitelist.dart';

import 'fortress_platform_interface.dart';
import 'fortress_platform_android.dart';
import 'fortress_platform_windows.dart';

/// Provides the correct IFortressPlatform implementation based on platform.
final fortressPlatformProvider = Provider<IFortressPlatform>((ref) {
  if (Platform.isAndroid) {
    return FortressPlatformAndroid(
      allowedApps: () {
        if (!ref.read(settingsBridgeProvider).fortressWhitelistEnabled) {
          return const [];
        }
        try {
          return FortressAppWhitelist(
            ref.read(sharedPreferencesProvider),
          ).load();
        } catch (error) {
          reportFailure('Read allowed apps for lock', error);
          return const [];
        }
      },
      appLocale: () =>
          ref.read(localeProvider) == AppLanguage.chinese ? 'zh' : 'en',
    );
  }
  if (Platform.isWindows) {
    return FortressPlatformWindows();
  }
  // Fallback for other platforms
  return FortressPlatformWindows();
});
