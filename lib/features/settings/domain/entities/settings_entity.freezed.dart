// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'settings_entity.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$SettingsEntity {

@ThemeModeConverter() ThemeMode get themeMode; int get focusPresetMinutes; bool get notificationsEnabled; bool get soundEnabled; bool get hapticEnabled; bool get fortressWhitelistEnabled; bool get hasCompletedOnboarding;@TimeOfDayConverter() TimeOfDay? get dailyReminderTime;
/// Create a copy of SettingsEntity
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SettingsEntityCopyWith<SettingsEntity> get copyWith => _$SettingsEntityCopyWithImpl<SettingsEntity>(this as SettingsEntity, _$identity);

  /// Serializes this SettingsEntity to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SettingsEntity&&(identical(other.themeMode, themeMode) || other.themeMode == themeMode)&&(identical(other.focusPresetMinutes, focusPresetMinutes) || other.focusPresetMinutes == focusPresetMinutes)&&(identical(other.notificationsEnabled, notificationsEnabled) || other.notificationsEnabled == notificationsEnabled)&&(identical(other.soundEnabled, soundEnabled) || other.soundEnabled == soundEnabled)&&(identical(other.hapticEnabled, hapticEnabled) || other.hapticEnabled == hapticEnabled)&&(identical(other.fortressWhitelistEnabled, fortressWhitelistEnabled) || other.fortressWhitelistEnabled == fortressWhitelistEnabled)&&(identical(other.hasCompletedOnboarding, hasCompletedOnboarding) || other.hasCompletedOnboarding == hasCompletedOnboarding)&&(identical(other.dailyReminderTime, dailyReminderTime) || other.dailyReminderTime == dailyReminderTime));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,themeMode,focusPresetMinutes,notificationsEnabled,soundEnabled,hapticEnabled,fortressWhitelistEnabled,hasCompletedOnboarding,dailyReminderTime);

@override
String toString() {
  return 'SettingsEntity(themeMode: $themeMode, focusPresetMinutes: $focusPresetMinutes, notificationsEnabled: $notificationsEnabled, soundEnabled: $soundEnabled, hapticEnabled: $hapticEnabled, fortressWhitelistEnabled: $fortressWhitelistEnabled, hasCompletedOnboarding: $hasCompletedOnboarding, dailyReminderTime: $dailyReminderTime)';
}


}

/// @nodoc
abstract mixin class $SettingsEntityCopyWith<$Res>  {
  factory $SettingsEntityCopyWith(SettingsEntity value, $Res Function(SettingsEntity) _then) = _$SettingsEntityCopyWithImpl;
@useResult
$Res call({
@ThemeModeConverter() ThemeMode themeMode, int focusPresetMinutes, bool notificationsEnabled, bool soundEnabled, bool hapticEnabled, bool fortressWhitelistEnabled, bool hasCompletedOnboarding,@TimeOfDayConverter() TimeOfDay? dailyReminderTime
});




}
/// @nodoc
class _$SettingsEntityCopyWithImpl<$Res>
    implements $SettingsEntityCopyWith<$Res> {
  _$SettingsEntityCopyWithImpl(this._self, this._then);

  final SettingsEntity _self;
  final $Res Function(SettingsEntity) _then;

/// Create a copy of SettingsEntity
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? themeMode = null,Object? focusPresetMinutes = null,Object? notificationsEnabled = null,Object? soundEnabled = null,Object? hapticEnabled = null,Object? fortressWhitelistEnabled = null,Object? hasCompletedOnboarding = null,Object? dailyReminderTime = freezed,}) {
  return _then(_self.copyWith(
themeMode: null == themeMode ? _self.themeMode : themeMode // ignore: cast_nullable_to_non_nullable
as ThemeMode,focusPresetMinutes: null == focusPresetMinutes ? _self.focusPresetMinutes : focusPresetMinutes // ignore: cast_nullable_to_non_nullable
as int,notificationsEnabled: null == notificationsEnabled ? _self.notificationsEnabled : notificationsEnabled // ignore: cast_nullable_to_non_nullable
as bool,soundEnabled: null == soundEnabled ? _self.soundEnabled : soundEnabled // ignore: cast_nullable_to_non_nullable
as bool,hapticEnabled: null == hapticEnabled ? _self.hapticEnabled : hapticEnabled // ignore: cast_nullable_to_non_nullable
as bool,fortressWhitelistEnabled: null == fortressWhitelistEnabled ? _self.fortressWhitelistEnabled : fortressWhitelistEnabled // ignore: cast_nullable_to_non_nullable
as bool,hasCompletedOnboarding: null == hasCompletedOnboarding ? _self.hasCompletedOnboarding : hasCompletedOnboarding // ignore: cast_nullable_to_non_nullable
as bool,dailyReminderTime: freezed == dailyReminderTime ? _self.dailyReminderTime : dailyReminderTime // ignore: cast_nullable_to_non_nullable
as TimeOfDay?,
  ));
}

}


/// Adds pattern-matching-related methods to [SettingsEntity].
extension SettingsEntityPatterns on SettingsEntity {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SettingsEntity value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SettingsEntity() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SettingsEntity value)  $default,){
final _that = this;
switch (_that) {
case _SettingsEntity():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SettingsEntity value)?  $default,){
final _that = this;
switch (_that) {
case _SettingsEntity() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@ThemeModeConverter()  ThemeMode themeMode,  int focusPresetMinutes,  bool notificationsEnabled,  bool soundEnabled,  bool hapticEnabled,  bool fortressWhitelistEnabled,  bool hasCompletedOnboarding, @TimeOfDayConverter()  TimeOfDay? dailyReminderTime)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SettingsEntity() when $default != null:
return $default(_that.themeMode,_that.focusPresetMinutes,_that.notificationsEnabled,_that.soundEnabled,_that.hapticEnabled,_that.fortressWhitelistEnabled,_that.hasCompletedOnboarding,_that.dailyReminderTime);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@ThemeModeConverter()  ThemeMode themeMode,  int focusPresetMinutes,  bool notificationsEnabled,  bool soundEnabled,  bool hapticEnabled,  bool fortressWhitelistEnabled,  bool hasCompletedOnboarding, @TimeOfDayConverter()  TimeOfDay? dailyReminderTime)  $default,) {final _that = this;
switch (_that) {
case _SettingsEntity():
return $default(_that.themeMode,_that.focusPresetMinutes,_that.notificationsEnabled,_that.soundEnabled,_that.hapticEnabled,_that.fortressWhitelistEnabled,_that.hasCompletedOnboarding,_that.dailyReminderTime);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@ThemeModeConverter()  ThemeMode themeMode,  int focusPresetMinutes,  bool notificationsEnabled,  bool soundEnabled,  bool hapticEnabled,  bool fortressWhitelistEnabled,  bool hasCompletedOnboarding, @TimeOfDayConverter()  TimeOfDay? dailyReminderTime)?  $default,) {final _that = this;
switch (_that) {
case _SettingsEntity() when $default != null:
return $default(_that.themeMode,_that.focusPresetMinutes,_that.notificationsEnabled,_that.soundEnabled,_that.hapticEnabled,_that.fortressWhitelistEnabled,_that.hasCompletedOnboarding,_that.dailyReminderTime);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _SettingsEntity implements SettingsEntity {
  const _SettingsEntity({@ThemeModeConverter() this.themeMode = ThemeMode.dark, this.focusPresetMinutes = 45, this.notificationsEnabled = true, this.soundEnabled = true, this.hapticEnabled = true, this.fortressWhitelistEnabled = false, this.hasCompletedOnboarding = false, @TimeOfDayConverter() this.dailyReminderTime});
  factory _SettingsEntity.fromJson(Map<String, dynamic> json) => _$SettingsEntityFromJson(json);

@override@JsonKey()@ThemeModeConverter() final  ThemeMode themeMode;
@override@JsonKey() final  int focusPresetMinutes;
@override@JsonKey() final  bool notificationsEnabled;
@override@JsonKey() final  bool soundEnabled;
@override@JsonKey() final  bool hapticEnabled;
@override@JsonKey() final  bool fortressWhitelistEnabled;
@override@JsonKey() final  bool hasCompletedOnboarding;
@override@TimeOfDayConverter() final  TimeOfDay? dailyReminderTime;

/// Create a copy of SettingsEntity
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SettingsEntityCopyWith<_SettingsEntity> get copyWith => __$SettingsEntityCopyWithImpl<_SettingsEntity>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$SettingsEntityToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _SettingsEntity&&(identical(other.themeMode, themeMode) || other.themeMode == themeMode)&&(identical(other.focusPresetMinutes, focusPresetMinutes) || other.focusPresetMinutes == focusPresetMinutes)&&(identical(other.notificationsEnabled, notificationsEnabled) || other.notificationsEnabled == notificationsEnabled)&&(identical(other.soundEnabled, soundEnabled) || other.soundEnabled == soundEnabled)&&(identical(other.hapticEnabled, hapticEnabled) || other.hapticEnabled == hapticEnabled)&&(identical(other.fortressWhitelistEnabled, fortressWhitelistEnabled) || other.fortressWhitelistEnabled == fortressWhitelistEnabled)&&(identical(other.hasCompletedOnboarding, hasCompletedOnboarding) || other.hasCompletedOnboarding == hasCompletedOnboarding)&&(identical(other.dailyReminderTime, dailyReminderTime) || other.dailyReminderTime == dailyReminderTime));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,themeMode,focusPresetMinutes,notificationsEnabled,soundEnabled,hapticEnabled,fortressWhitelistEnabled,hasCompletedOnboarding,dailyReminderTime);

@override
String toString() {
  return 'SettingsEntity(themeMode: $themeMode, focusPresetMinutes: $focusPresetMinutes, notificationsEnabled: $notificationsEnabled, soundEnabled: $soundEnabled, hapticEnabled: $hapticEnabled, fortressWhitelistEnabled: $fortressWhitelistEnabled, hasCompletedOnboarding: $hasCompletedOnboarding, dailyReminderTime: $dailyReminderTime)';
}


}

/// @nodoc
abstract mixin class _$SettingsEntityCopyWith<$Res> implements $SettingsEntityCopyWith<$Res> {
  factory _$SettingsEntityCopyWith(_SettingsEntity value, $Res Function(_SettingsEntity) _then) = __$SettingsEntityCopyWithImpl;
@override @useResult
$Res call({
@ThemeModeConverter() ThemeMode themeMode, int focusPresetMinutes, bool notificationsEnabled, bool soundEnabled, bool hapticEnabled, bool fortressWhitelistEnabled, bool hasCompletedOnboarding,@TimeOfDayConverter() TimeOfDay? dailyReminderTime
});




}
/// @nodoc
class __$SettingsEntityCopyWithImpl<$Res>
    implements _$SettingsEntityCopyWith<$Res> {
  __$SettingsEntityCopyWithImpl(this._self, this._then);

  final _SettingsEntity _self;
  final $Res Function(_SettingsEntity) _then;

/// Create a copy of SettingsEntity
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? themeMode = null,Object? focusPresetMinutes = null,Object? notificationsEnabled = null,Object? soundEnabled = null,Object? hapticEnabled = null,Object? fortressWhitelistEnabled = null,Object? hasCompletedOnboarding = null,Object? dailyReminderTime = freezed,}) {
  return _then(_SettingsEntity(
themeMode: null == themeMode ? _self.themeMode : themeMode // ignore: cast_nullable_to_non_nullable
as ThemeMode,focusPresetMinutes: null == focusPresetMinutes ? _self.focusPresetMinutes : focusPresetMinutes // ignore: cast_nullable_to_non_nullable
as int,notificationsEnabled: null == notificationsEnabled ? _self.notificationsEnabled : notificationsEnabled // ignore: cast_nullable_to_non_nullable
as bool,soundEnabled: null == soundEnabled ? _self.soundEnabled : soundEnabled // ignore: cast_nullable_to_non_nullable
as bool,hapticEnabled: null == hapticEnabled ? _self.hapticEnabled : hapticEnabled // ignore: cast_nullable_to_non_nullable
as bool,fortressWhitelistEnabled: null == fortressWhitelistEnabled ? _self.fortressWhitelistEnabled : fortressWhitelistEnabled // ignore: cast_nullable_to_non_nullable
as bool,hasCompletedOnboarding: null == hasCompletedOnboarding ? _self.hasCompletedOnboarding : hasCompletedOnboarding // ignore: cast_nullable_to_non_nullable
as bool,dailyReminderTime: freezed == dailyReminderTime ? _self.dailyReminderTime : dailyReminderTime // ignore: cast_nullable_to_non_nullable
as TimeOfDay?,
  ));
}


}

// dart format on
