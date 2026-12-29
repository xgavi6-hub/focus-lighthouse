import 'package:focus_lighthouse/core/services/diagnostics.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/storage/account_preferences.dart';
import 'package:focus_lighthouse/core/providers/settings_defaults.dart';
import 'package:focus_lighthouse/core/services/services_provider.dart';
import 'package:focus_lighthouse/features/settings/data/repository_impl/settings_repository_impl.dart';
import 'package:focus_lighthouse/features/settings/domain/entities/settings_entity.dart';
import 'package:focus_lighthouse/features/settings/domain/repository/settings_repository.dart';
import 'package:focus_lighthouse/features/settings/domain/usecases/settings_use_case.dart';

export 'package:focus_lighthouse/core/storage/account_preferences.dart'
    show sharedPreferencesProvider;

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return SettingsRepositoryImpl(prefs);
});

final settingsUseCaseProvider = Provider<SettingsUseCase>((ref) {
  final repository = ref.watch(settingsRepositoryProvider);
  return SettingsUseCase(repository);
});

class SettingsNotifier extends AsyncNotifier<SettingsEntity> {
  Future<void> _pending = Future.value();
  int _version = 0;

  @override
  Future<SettingsEntity> build() async {
    final version = ++_version;
    ref.onDispose(() => _version++);
    final useCase = ref.watch(settingsUseCaseProvider);
    await _pending;
    final settings = await useCase.getSettings();
    if (version == _version) _pushToBridge(settings);
    return settings;
  }

  // All settings share one JSON value. Transform the last successful write
  // only when the preceding write has finished, including on slow storage.
  Future<void> _update(SettingsEntity Function(SettingsEntity) transform) {
    final version = _version;
    return _pending = _pending.then((_) async {
      if (version != _version) return;
      try {
        final useCase = ref.read(settingsUseCaseProvider);
        final current = state.hasError
            ? await useCase.getSettings()
            : state.valueOrNull ?? await future;
        if (version != _version) return;
        final updated = transform(current);
        await useCase.saveSettings(updated);
        if (version != _version) return;
        _pushToBridge(updated);
        state = AsyncData(updated);
        if (current.notificationsEnabled && !updated.notificationsEnabled) {
          final scheduler = ref.read(reminderSchedulerProvider);
          await Future.wait([
            bestEffort('Cancel streak warning', scheduler.cancelStreakWarning),
            bestEffort('Cancel daily reminder', scheduler.cancelDailyReminder),
          ]);
        }
      } catch (error, trace) {
        if (version == _version) state = AsyncError(error, trace);
      }
    });
  }

  /// Syncs settings into the core bridge so other features can read
  /// them without importing settings feature code (H2/H3 fix).
  void _pushToBridge(SettingsEntity s) {
    ref
        .read(settingsBridgeProvider.notifier)
        .pushFromSettings(
          focusPresetMinutes: s.focusPresetMinutes,
          hapticEnabled: s.hapticEnabled,
          soundEnabled: s.soundEnabled,
          notificationsEnabled: s.notificationsEnabled,
          hasCompletedOnboarding: s.hasCompletedOnboarding,
          fortressWhitelistEnabled: s.fortressWhitelistEnabled,
        );
  }

  Future<void> setThemeMode(ThemeMode mode) =>
      _update((s) => s.copyWith(themeMode: mode));

  Future<void> setFocusPreset(int minutes) => _update(
    (s) => s.copyWith(
      focusPresetMinutes: SettingsEntity.focusPresets.contains(minutes)
          ? minutes
          : 45,
    ),
  );

  Future<void> setNotificationsEnabled(bool v) =>
      _update((s) => s.copyWith(notificationsEnabled: v));

  Future<void> setSoundEnabled(bool v) =>
      _update((s) => s.copyWith(soundEnabled: v));

  Future<void> setHapticEnabled(bool v) =>
      _update((s) => s.copyWith(hapticEnabled: v));

  Future<void> setFortressWhitelistEnabled(bool v) =>
      _update((s) => s.copyWith(fortressWhitelistEnabled: v));

  Future<void> completeOnboarding() =>
      _update((s) => s.copyWith(hasCompletedOnboarding: true));
}

final settingsProvider =
    AsyncNotifierProvider<SettingsNotifier, SettingsEntity>(
      SettingsNotifier.new,
    );
