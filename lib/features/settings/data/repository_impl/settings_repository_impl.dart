import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:focus_lighthouse/features/settings/domain/entities/settings_entity.dart';
import 'package:focus_lighthouse/features/settings/domain/repository/settings_repository.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  final SharedPreferences _prefs;
  static const _key = 'app_settings';

  const SettingsRepositoryImpl(this._prefs);

  @override
  Future<SettingsEntity> getSettings() async {
    final json = _prefs.getString(_key);
    if (json == null) return const SettingsEntity();
    try {
      return SettingsEntity.fromJson(jsonDecode(json) as Map<String, dynamic>);
    } catch (_) {
      return const SettingsEntity();
    }
  }

  @override
  Future<void> saveSettings(SettingsEntity settings) async {
    await _prefs.setString(_key, jsonEncode(settings.toJson()));
  }
}
