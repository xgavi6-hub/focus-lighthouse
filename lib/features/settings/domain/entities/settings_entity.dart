import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'settings_entity.freezed.dart';
part 'settings_entity.g.dart';

class ThemeModeConverter implements JsonConverter<ThemeMode, int> {
  const ThemeModeConverter();

  @override
  ThemeMode fromJson(int json) {
    switch (json) {
      case 0:
        return ThemeMode.system;
      case 1:
        return ThemeMode.light;
      case 2:
        return ThemeMode.dark;
      default:
        return ThemeMode.dark;
    }
  }

  @override
  int toJson(ThemeMode object) {
    switch (object) {
      case ThemeMode.light:
        return 1;
      case ThemeMode.dark:
        return 2;
      case ThemeMode.system:
        return 0;
    }
  }
}

class TimeOfDayConverter
    implements JsonConverter<TimeOfDay?, Map<String, dynamic>?> {
  const TimeOfDayConverter();

  @override
  TimeOfDay? fromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    final hour = json['hour'] ?? 9;
    final minute = json['minute'] ?? 0;
    if (hour is! int || minute is! int) return null;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    return TimeOfDay(hour: hour, minute: minute);
  }

  @override
  Map<String, dynamic>? toJson(TimeOfDay? object) {
    if (object == null) return null;
    return {'hour': object.hour, 'minute': object.minute};
  }
}

@freezed
abstract class SettingsEntity with _$SettingsEntity {
  static const focusPresets = [15, 25, 45, 60];

  const factory SettingsEntity({
    @ThemeModeConverter() @Default(ThemeMode.dark) ThemeMode themeMode,
    @Default(45) int focusPresetMinutes,
    @Default(true) bool notificationsEnabled,
    @Default(true) bool soundEnabled,
    @Default(true) bool hapticEnabled,
    @Default(false) bool fortressWhitelistEnabled,
    @Default(false) bool hasCompletedOnboarding,
    @TimeOfDayConverter() TimeOfDay? dailyReminderTime,
  }) = _SettingsEntity;

  factory SettingsEntity.fromJson(Map<String, dynamic> json) =>
      _$SettingsEntityFromJson(json);
}
