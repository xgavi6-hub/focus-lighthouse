import 'dart:convert';
import 'package:focus_lighthouse/core/services/diagnostics.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:focus_lighthouse/features/settings/domain/entities/settings_entity.dart';
import 'package:focus_lighthouse/features/settings/domain/repository/settings_repository.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  final SharedPreferences _prefs;
  static const _key = 'app_settings';

  const SettingsRepositoryImpl(this._prefs);

  @override
  Future<SettingsEntity> getSettings() async {
    final json = _prefs.get(_key);
    if (json is! String) return const SettingsEntity();
    try {
      final data = jsonDecode(json) as Map<String, dynamic>;
      if (!SettingsEntity.focusPresets.contains(data['focusPresetMinutes'])) {
        data.remove('focusPresetMinutes');
      }
      return SettingsEntity.fromJson(data);
    } catch (_) {
      return const SettingsEntity();
    }
  }

  @override
  Future<void> saveSettings(SettingsEntity settings) async {
    try {
      if (!await _prefs.setString(_key, jsonEncode(settings.toJson()))) {
        throw StateError('Settings write failed');
      }
    } catch (_) {
      // The legacy plugin mutates its cache even when the write fails.
      await bestEffort('Reload local settings', _prefs.reload);
      rethrow;
    }
  }
}
