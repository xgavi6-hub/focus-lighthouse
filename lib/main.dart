import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar_community/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:window_manager/window_manager.dart';

import 'app/app.dart';
import 'core/services/diagnostics.dart';
import 'core/services/fortress/device_identity.dart';
import 'core/services/fortress/windows_exit_pin_store.dart';
import 'core/services/platform/fortress_platform_android.dart';
import 'core/services/notification_service_impl.dart';
import 'core/services/services_provider.dart';
import 'core/storage/isar_provider.dart';
import 'core/storage/isar_service.dart';
import 'features/fortress/presentation/providers/fortress_provider.dart'
    show currentDeviceIdProvider;
import 'features/settings/presentation/providers/settings_provider.dart';
import 'features/settings/data/repository_impl/settings_repository_impl.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (details) {
    reportFailure('Flutter framework', details.exception);
  };

  if (Platform.isWindows) {
    await bestEffort(
      'Initialize window manager',
      windowManager.ensureInitialized,
    );
  }
  await bestEffort('Load Isar bindings', () => Isar.initializeIsarCore());

  const supabaseUrl = 'https://yjeosytkxtiaqqkkkghn.supabase.co';
  try {
    await Supabase.initialize(
      url: supabaseUrl,
      anonKey:
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InlqZW9zeXRreHRpYXFxa2trZ2huIiwicm9sZSI6ImFub24iLCJpYXQiOjE3Nzc5Nzg2NzcsImV4cCI6MjA5MzU1NDY3N30.M3LF3MrvQcHncF_Dr5kZDXwWxw4SaXEHKZehL94WUuc',
      debug: false,
    );
  } catch (error) {
    reportFailure('Initialize authentication', error);
    runApp(
      _fatalErrorApp(
        '无法初始化登录服务，请重启应用。',
        'Unable to start sign-in. Restart the app.',
      ),
    );
    return;
  }

  // The database gate retries initialization and provides a retry button.
  final isarService = IsarService();
  await bestEffort('Initialize database', isarService.initialize);

  final SharedPreferences sharedPreferences;
  try {
    sharedPreferences = await SharedPreferences.getInstance();
  } catch (error) {
    reportFailure('Load local settings', error);
    runApp(
      _fatalErrorApp(
        '无法读取本机设置，请重启应用。',
        'Unable to read local settings. Restart the app.',
      ),
    );
    return;
  }

  final deviceId = await loadFortressDeviceId(sharedPreferences);
  final notificationService = NotificationServiceImpl();
  await bestEffort('Initialize notifications', () async {
    await notificationService.initialize();
    final settings = await SettingsRepositoryImpl(
      sharedPreferences,
    ).getSettings();
    if (settings.notificationsEnabled) {
      await notificationService.requestPermission();
    }
  });

  if (sharedPreferences.containsKey('ai_siliconflow_api_key')) {
    await bestEffort('Clear legacy AI key', () async {
      if (!await sharedPreferences.remove('ai_siliconflow_api_key')) {
        throw StateError('Could not remove legacy credential');
      }
    });
  }
  if (Platform.isWindows) {
    await bestEffort('Migrate exit PIN', const WindowsExitPinStore().migrate);
  }
  if (Platform.isAndroid) {
    final platform = FortressPlatformAndroid();
    await bestEffort(
      'Request overlay permission',
      platform.requestOverlayPermission,
    );
    await bestEffort('Request battery settings', () async {
      if (sharedPreferences.getBool('battery_opt_requested') != true) {
        await platform.requestAutoStartPermission();
        await sharedPreferences.setBool('battery_opt_requested', true);
      }
    });
  }

  runApp(
    ProviderScope(
      overrides: [
        isarServiceProvider.overrideWithValue(isarService),
        currentDeviceIdProvider.overrideWith((ref) => deviceId),
        notificationServiceProvider.overrideWith(
          (ref) => bindNotifications(ref, notificationService),
        ),
        sharedPreferencesProvider.overrideWithValue(sharedPreferences),
      ],
      child: const FocusLighthouseApp(),
    ),
  );
}

/// Minimal error screen shown when a fatal init failure prevents
/// the app from launching normally.
Widget _fatalErrorApp(String chinese, String english) {
  final zh =
      WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'zh';
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 24),
              Text(
                zh ? '启动失败' : 'Startup Error',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                zh ? chinese : english,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: Colors.grey),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
