import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lighthouse/core/providers/settings_defaults.dart';
import 'package:focus_lighthouse/features/settings/data/repository_impl/settings_repository_impl.dart';
import 'package:focus_lighthouse/features/settings/domain/entities/settings_entity.dart';
import 'package:focus_lighthouse/features/settings/presentation/providers/settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'rapid changes survive a fresh settings read and reach the bridge',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);
      await container.read(settingsProvider.future);
      final settings = container.read(settingsProvider.notifier);
      await Future.wait([
        settings.setSoundEnabled(false),
        settings.setHapticEnabled(false),
        settings.setFocusPreset(15),
        settings.completeOnboarding(),
      ]);
      const expected = SettingsEntity(
        soundEnabled: false,
        hapticEnabled: false,
        focusPresetMinutes: 15,
        hasCompletedOnboarding: true,
      );
      expect(await SettingsRepositoryImpl(prefs).getSettings(), expected);
      expect(container.read(settingsProvider).requireValue, expected);
      expect(container.read(hapticEnabledProvider), isFalse);
      expect(container.read(focusPresetMinutesProvider), 15);
      expect(container.read(hasCompletedOnboardingProvider), isTrue);
    },
  );

  test('system theme survives JSON round trip', () {
    const value = SettingsEntity(themeMode: ThemeMode.system);
    expect(SettingsEntity.fromJson(value.toJson()), value);
  });

  test(
    'unsupported preset falls back without discarding other preferences',
    () async {
      SharedPreferences.setMockInitialValues({
        'app_settings': '{"focusPresetMinutes":0,"hapticEnabled":false}',
      });
      final settings = await SettingsRepositoryImpl(
        await SharedPreferences.getInstance(),
      ).getSettings();
      expect(settings.focusPresetMinutes, 45);
      expect(settings.hapticEnabled, isFalse);
    },
  );
}
