import 'package:flutter_riverpod/flutter_riverpod.dart';

/// ── Settings defaults ──────────────────────────────────────────
///
/// These providers live in core/ so that ANY feature can read
/// them without creating a cross-feature or shared→feature import.
/// The settings feature pushes updated values into them via
/// [settingsBridgeProvider]; everyone else just reads.
///
/// ── Why in core/ and not shared/ ──
/// The old location (shared/providers/) imported from features/
/// which is an architectural violation.  core/ depends on nothing
/// feature-specific — it owns the contract, features implement it.

/// Number of minutes for the default focus session.
final focusPresetMinutesProvider = Provider<int>((ref) {
  final bridge = ref.watch(settingsBridgeProvider);
  return bridge.focusPresetMinutes;
});

/// Whether haptic feedback is enabled.
final hapticEnabledProvider = Provider<bool>((ref) {
  final bridge = ref.watch(settingsBridgeProvider);
  return bridge.hapticEnabled;
});

final notificationsEnabledProvider = Provider<bool>(
  (ref) =>
      ref.watch(settingsBridgeProvider.select((s) => s.notificationsEnabled)),
);

/// Whether the user has completed onboarding.
final hasCompletedOnboardingProvider = Provider<bool>((ref) {
  final bridge = ref.watch(settingsBridgeProvider);
  return bridge.hasCompletedOnboarding;
});

// ── Settings bridge ─────────────────────────────────────────────

/// Lightweight snapshot of settings values exposed to core/.
/// Updated by [SettingsBridgeNotifier] whenever settings change.
class SettingsBridge {
  final int focusPresetMinutes;
  final bool hapticEnabled;
  final bool notificationsEnabled;
  final bool soundEnabled;
  final bool hasCompletedOnboarding;
  final bool fortressWhitelistEnabled;

  const SettingsBridge({
    this.focusPresetMinutes = 45,
    this.hapticEnabled = true,
    this.notificationsEnabled = true,
    this.soundEnabled = true,
    this.hasCompletedOnboarding = false,
    this.fortressWhitelistEnabled = false,
  });
}

/// Notifier that the settings feature pushes values into.
class SettingsBridgeNotifier extends Notifier<SettingsBridge> {
  @override
  SettingsBridge build() => const SettingsBridge();

  void pushFromSettings({
    int? focusPresetMinutes,
    bool? hapticEnabled,
    bool? notificationsEnabled,
    bool? soundEnabled,
    bool? hasCompletedOnboarding,
    bool? fortressWhitelistEnabled,
  }) {
    state = SettingsBridge(
      focusPresetMinutes: focusPresetMinutes ?? state.focusPresetMinutes,
      hapticEnabled: hapticEnabled ?? state.hapticEnabled,
      notificationsEnabled: notificationsEnabled ?? state.notificationsEnabled,
      soundEnabled: soundEnabled ?? state.soundEnabled,
      hasCompletedOnboarding:
          hasCompletedOnboarding ?? state.hasCompletedOnboarding,
      fortressWhitelistEnabled:
          fortressWhitelistEnabled ?? state.fortressWhitelistEnabled,
    );
  }
}

final settingsBridgeProvider =
    NotifierProvider<SettingsBridgeNotifier, SettingsBridge>(
      SettingsBridgeNotifier.new,
    );
