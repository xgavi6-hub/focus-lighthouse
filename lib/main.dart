import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar_community/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:window_manager/window_manager.dart';

import 'app/app.dart';
import 'core/services/platform/fortress_platform_android.dart';
import 'core/services/notification_service_impl.dart';
import 'core/services/services_provider.dart';
import 'core/storage/isar_provider.dart';
import 'core/storage/isar_service.dart';
import 'features/settings/presentation/providers/settings_provider.dart';

/// Whether Isar successfully initialized at startup.
/// Used by [_IsarGate] to decide whether to retry.
bool gIsarReady = false;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ── Windows window manager ──
  if (Platform.isWindows) {
    await windowManager.ensureInitialized();
  }

  // ── Dump full stack trace on every unhandled Flutter error ──
  FlutterError.onError = (details) {
    FlutterError.dumpErrorToConsole(details);
  };

  // ── Ensure Isar native bindings are loaded ──
  try {
    await Isar.initializeIsarCore();
  } catch (e, st) {
    debugPrint('WARNING: Isar.initializeIsarCore() failed: $e\n$st');
  }

  // ── Initialize Supabase ──
  const supabaseUrl = 'https://yjeosytkxtiaqqkkkghn.supabase.co';
  // ignore: avoid_print
  print('[SUPABASE] Initializing with url=$supabaseUrl');
  try {
    await Supabase.initialize(
      url: supabaseUrl,
      anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InlqZW9zeXRreHRpYXFxa2trZ2huIiwicm9sZSI6ImFub24iLCJpYXQiOjE3Nzc5Nzg2NzcsImV4cCI6MjA5MzU1NDY3N30.M3LF3MrvQcHncF_Dr5kZDXwWxw4SaXEHKZehL94WUuc',
    );
    // ignore: avoid_print
    print('[SUPABASE] Initialized OK');
  } catch (e, st) {
    // ignore: avoid_print
    print('[SUPABASE] Initialize FAILED');
    // ignore: avoid_print
    print('[SUPABASE] $e');
    // ignore: avoid_print
    print('[SUPABASE] $st');
    runApp(_fatalErrorApp('Supabase initialization failed: $e', e));
    return;
  }

  // ── Initialize Isar ──
  final isarService = IsarService();
  try {
    await isarService.initialize();
    gIsarReady = true;
  } catch (e, st) {
    debugPrint('WARNING: Isar.initialize() failed: $e\n$st');
  }

  // ── Initialize notifications ──
  final notificationService = NotificationServiceImpl();
  try {
    await notificationService.initialize();
    await notificationService.requestPermission();
  } catch (e, st) {
    debugPrint('WARNING: NotificationService init failed: $e\n$st');
  }

  // ── Request overlay permission (for Fortress lock) ──
  try {
    await FortressPlatformAndroid().requestOverlayPermission();
  } catch (e, st) {
    debugPrint('WARNING: Overlay permission request failed: $e\n$st');
  }

  // ── Initialize SharedPreferences ──
  SharedPreferences? sharedPreferences;
  try {
    sharedPreferences = await SharedPreferences.getInstance();
  } catch (e, st) {
    debugPrint('WARNING: SharedPreferences.getInstance() failed: $e\n$st');
  }

  // ── Request battery optimization (once, for background timer) ──
  if (sharedPreferences != null && !(sharedPreferences.getBool('battery_opt_requested') ?? false)) {
    try {
      await FortressPlatformAndroid().requestAutoStartPermission();
    } catch (e, st) {
      debugPrint('WARNING: Battery optimization request failed: $e\n$st');
    }
    await sharedPreferences.setBool('battery_opt_requested', true);
  }

  runApp(
    ProviderScope(
      overrides: [
        isarServiceProvider.overrideWithValue(isarService),
        notificationServiceProvider.overrideWithValue(notificationService),
        if (sharedPreferences != null)
          sharedPreferencesProvider.overrideWithValue(sharedPreferences),
      ],
      child: const FocusLighthouseApp(),
    ),
  );
}

/// Minimal error screen shown when a fatal init failure prevents
/// the app from launching normally.
Widget _fatalErrorApp(String message, Object error) {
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
              const Text(
                'Startup Error',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Text(
                message,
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
