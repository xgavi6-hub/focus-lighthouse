import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:focus_lighthouse/core/providers/settings_defaults.dart';
import 'package:focus_lighthouse/core/services/services_provider.dart';
import 'package:focus_lighthouse/features/settings/data/repository_impl/settings_repository_impl.dart';
import 'package:focus_lighthouse/features/settings/domain/entities/settings_entity.dart';
import 'package:focus_lighthouse/features/settings/domain/repository/settings_repository.dart';
import 'package:focus_lighthouse/features/settings/domain/usecases/settings_use_case.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    'sharedPreferencesProvider must be overridden in main.dart',
  );
});

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return SettingsRepositoryImpl(prefs);
});

final settingsUseCaseProvider = Provider<SettingsUseCase>((ref) {
  final repository = ref.watch(settingsRepositoryProvider);
  return SettingsUseCase(repository);
});

class SettingsNotifier extends AsyncNotifier<SettingsEntity> {
  @override
  Future<SettingsEntity> build() async {
    final useCase = ref.read(settingsUseCaseProvider);
    final settings = await useCase.getSettings();
    _pushToBridge(settings);
    return settings;
  }

  Future<void> _update(
    SettingsEntity Function(SettingsEntity) transform,
  ) async {
    final useCase = ref.read(settingsUseCaseProvider);
    final current = state.requireValue;
    final updated = transform(current);
    await useCase.saveSettings(updated);
    // Re-read persisted state to merge concurrent _update calls (TOCTOU fix).
    // SharedPreferences serializes the whole entity as JSON, so without this
    // re-read the last writer would silently overwrite prior changes.
    final fresh = await useCase.getSettings();
    _pushToBridge(fresh);
    state = AsyncData(fresh);
  }

  /// Syncs settings into the core bridge so other features can read
  /// them without importing settings feature code (H2/H3 fix).
  void _pushToBridge(SettingsEntity s) {
    ref.read(settingsBridgeProvider.notifier).pushFromSettings(
      focusPresetMinutes: s.focusPresetMinutes,
      hapticEnabled: s.hapticEnabled,
      hasCompletedOnboarding: s.hasCompletedOnboarding,
    );
  }

  Future<void> setThemeMode(ThemeMode mode) =>
      _update((s) => s.copyWith(themeMode: mode));

  Future<void> setFocusPreset(int minutes) =>
      _update((s) => s.copyWith(focusPresetMinutes: minutes));

  Future<void> setNotificationsEnabled(bool v) async {
    await _update((s) => s.copyWith(notificationsEnabled: v));
    if (!v) {
      final scheduler = ref.read(reminderSchedulerProvider);
      await scheduler.cancelStreakWarning();
    }
  }

  Future<void> setSoundEnabled(bool v) =>
      _update((s) => s.copyWith(soundEnabled: v));

  Future<void> setHapticEnabled(bool v) =>
      _update((s) => s.copyWith(hapticEnabled: v));

  Future<void> setFortressWhitelistEnabled(bool v) =>
      _update((s) => s.copyWith(fortressWhitelistEnabled: v));

  Future<void> completeOnboarding() =>
      _update((s) => s.copyWith(hasCompletedOnboarding: true));
}

final settingsProvider = AsyncNotifierProvider<SettingsNotifier, SettingsEntity>(
  SettingsNotifier.new,
);
