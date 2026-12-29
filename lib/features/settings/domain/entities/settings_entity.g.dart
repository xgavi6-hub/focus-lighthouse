// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'settings_entity.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_SettingsEntity _$SettingsEntityFromJson(
  Map<String, dynamic> json,
) => _SettingsEntity(
  themeMode: json['themeMode'] == null
      ? ThemeMode.dark
      : const ThemeModeConverter().fromJson((json['themeMode'] as num).toInt()),
  focusPresetMinutes: (json['focusPresetMinutes'] as num?)?.toInt() ?? 45,
  notificationsEnabled: json['notificationsEnabled'] as bool? ?? true,
  soundEnabled: json['soundEnabled'] as bool? ?? true,
  hapticEnabled: json['hapticEnabled'] as bool? ?? true,
  fortressWhitelistEnabled: json['fortressWhitelistEnabled'] as bool? ?? false,
  hasCompletedOnboarding: json['hasCompletedOnboarding'] as bool? ?? false,
  dailyReminderTime: const TimeOfDayConverter().fromJson(
    json['dailyReminderTime'] as Map<String, dynamic>?,
  ),
);

Map<String, dynamic> _$SettingsEntityToJson(_SettingsEntity instance) =>
    <String, dynamic>{
      'themeMode': const ThemeModeConverter().toJson(instance.themeMode),
      'focusPresetMinutes': instance.focusPresetMinutes,
      'notificationsEnabled': instance.notificationsEnabled,
      'soundEnabled': instance.soundEnabled,
      'hapticEnabled': instance.hapticEnabled,
      'fortressWhitelistEnabled': instance.fortressWhitelistEnabled,
      'hasCompletedOnboarding': instance.hasCompletedOnboarding,
      'dailyReminderTime': const TimeOfDayConverter().toJson(
        instance.dailyReminderTime,
      ),
    };
