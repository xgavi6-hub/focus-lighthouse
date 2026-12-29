// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'focus_session_model.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$FocusSessionModel {

 String get id; String? get taskId; int get durationMinutes; int get remainingSeconds; TimerStatus get timerStatus; DateTime? get startedAt; DateTime? get pausedAt; DateTime? get completedAt; String get userId; bool get isFocusSession; bool get keepTaskOpen;
/// Create a copy of FocusSessionModel
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FocusSessionModelCopyWith<FocusSessionModel> get copyWith => _$FocusSessionModelCopyWithImpl<FocusSessionModel>(this as FocusSessionModel, _$identity);

  /// Serializes this FocusSessionModel to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FocusSessionModel&&(identical(other.id, id) || other.id == id)&&(identical(other.taskId, taskId) || other.taskId == taskId)&&(identical(other.durationMinutes, durationMinutes) || other.durationMinutes == durationMinutes)&&(identical(other.remainingSeconds, remainingSeconds) || other.remainingSeconds == remainingSeconds)&&(identical(other.timerStatus, timerStatus) || other.timerStatus == timerStatus)&&(identical(other.startedAt, startedAt) || other.startedAt == startedAt)&&(identical(other.pausedAt, pausedAt) || other.pausedAt == pausedAt)&&(identical(other.completedAt, completedAt) || other.completedAt == completedAt)&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.isFocusSession, isFocusSession) || other.isFocusSession == isFocusSession)&&(identical(other.keepTaskOpen, keepTaskOpen) || other.keepTaskOpen == keepTaskOpen));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,taskId,durationMinutes,remainingSeconds,timerStatus,startedAt,pausedAt,completedAt,userId,isFocusSession,keepTaskOpen);

@override
String toString() {
  return 'FocusSessionModel(id: $id, taskId: $taskId, durationMinutes: $durationMinutes, remainingSeconds: $remainingSeconds, timerStatus: $timerStatus, startedAt: $startedAt, pausedAt: $pausedAt, completedAt: $completedAt, userId: $userId, isFocusSession: $isFocusSession, keepTaskOpen: $keepTaskOpen)';
}


}

/// @nodoc
abstract mixin class $FocusSessionModelCopyWith<$Res>  {
  factory $FocusSessionModelCopyWith(FocusSessionModel value, $Res Function(FocusSessionModel) _then) = _$FocusSessionModelCopyWithImpl;
@useResult
$Res call({
 String id, String? taskId, int durationMinutes, int remainingSeconds, TimerStatus timerStatus, DateTime? startedAt, DateTime? pausedAt, DateTime? completedAt, String userId, bool isFocusSession, bool keepTaskOpen
});




}
/// @nodoc
class _$FocusSessionModelCopyWithImpl<$Res>
    implements $FocusSessionModelCopyWith<$Res> {
  _$FocusSessionModelCopyWithImpl(this._self, this._then);

  final FocusSessionModel _self;
  final $Res Function(FocusSessionModel) _then;

/// Create a copy of FocusSessionModel
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? taskId = freezed,Object? durationMinutes = null,Object? remainingSeconds = null,Object? timerStatus = null,Object? startedAt = freezed,Object? pausedAt = freezed,Object? completedAt = freezed,Object? userId = null,Object? isFocusSession = null,Object? keepTaskOpen = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,taskId: freezed == taskId ? _self.taskId : taskId // ignore: cast_nullable_to_non_nullable
as String?,durationMinutes: null == durationMinutes ? _self.durationMinutes : durationMinutes // ignore: cast_nullable_to_non_nullable
as int,remainingSeconds: null == remainingSeconds ? _self.remainingSeconds : remainingSeconds // ignore: cast_nullable_to_non_nullable
as int,timerStatus: null == timerStatus ? _self.timerStatus : timerStatus // ignore: cast_nullable_to_non_nullable
as TimerStatus,startedAt: freezed == startedAt ? _self.startedAt : startedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,pausedAt: freezed == pausedAt ? _self.pausedAt : pausedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,completedAt: freezed == completedAt ? _self.completedAt : completedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,isFocusSession: null == isFocusSession ? _self.isFocusSession : isFocusSession // ignore: cast_nullable_to_non_nullable
as bool,keepTaskOpen: null == keepTaskOpen ? _self.keepTaskOpen : keepTaskOpen // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [FocusSessionModel].
extension FocusSessionModelPatterns on FocusSessionModel {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _FocusSessionModel value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _FocusSessionModel() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _FocusSessionModel value)  $default,){
final _that = this;
switch (_that) {
case _FocusSessionModel():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _FocusSessionModel value)?  $default,){
final _that = this;
switch (_that) {
case _FocusSessionModel() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String? taskId,  int durationMinutes,  int remainingSeconds,  TimerStatus timerStatus,  DateTime? startedAt,  DateTime? pausedAt,  DateTime? completedAt,  String userId,  bool isFocusSession,  bool keepTaskOpen)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _FocusSessionModel() when $default != null:
return $default(_that.id,_that.taskId,_that.durationMinutes,_that.remainingSeconds,_that.timerStatus,_that.startedAt,_that.pausedAt,_that.completedAt,_that.userId,_that.isFocusSession,_that.keepTaskOpen);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String? taskId,  int durationMinutes,  int remainingSeconds,  TimerStatus timerStatus,  DateTime? startedAt,  DateTime? pausedAt,  DateTime? completedAt,  String userId,  bool isFocusSession,  bool keepTaskOpen)  $default,) {final _that = this;
switch (_that) {
case _FocusSessionModel():
return $default(_that.id,_that.taskId,_that.durationMinutes,_that.remainingSeconds,_that.timerStatus,_that.startedAt,_that.pausedAt,_that.completedAt,_that.userId,_that.isFocusSession,_that.keepTaskOpen);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String? taskId,  int durationMinutes,  int remainingSeconds,  TimerStatus timerStatus,  DateTime? startedAt,  DateTime? pausedAt,  DateTime? completedAt,  String userId,  bool isFocusSession,  bool keepTaskOpen)?  $default,) {final _that = this;
switch (_that) {
case _FocusSessionModel() when $default != null:
return $default(_that.id,_that.taskId,_that.durationMinutes,_that.remainingSeconds,_that.timerStatus,_that.startedAt,_that.pausedAt,_that.completedAt,_that.userId,_that.isFocusSession,_that.keepTaskOpen);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _FocusSessionModel extends FocusSessionModel {
  const _FocusSessionModel({required this.id, this.taskId, this.durationMinutes = 25, this.remainingSeconds = 25 * 60, this.timerStatus = TimerStatus.idle, this.startedAt, this.pausedAt, this.completedAt, required this.userId, this.isFocusSession = true, this.keepTaskOpen = false}): super._();
  factory _FocusSessionModel.fromJson(Map<String, dynamic> json) => _$FocusSessionModelFromJson(json);

@override final  String id;
@override final  String? taskId;
@override@JsonKey() final  int durationMinutes;
@override@JsonKey() final  int remainingSeconds;
@override@JsonKey() final  TimerStatus timerStatus;
@override final  DateTime? startedAt;
@override final  DateTime? pausedAt;
@override final  DateTime? completedAt;
@override final  String userId;
@override@JsonKey() final  bool isFocusSession;
@override@JsonKey() final  bool keepTaskOpen;

/// Create a copy of FocusSessionModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$FocusSessionModelCopyWith<_FocusSessionModel> get copyWith => __$FocusSessionModelCopyWithImpl<_FocusSessionModel>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$FocusSessionModelToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _FocusSessionModel&&(identical(other.id, id) || other.id == id)&&(identical(other.taskId, taskId) || other.taskId == taskId)&&(identical(other.durationMinutes, durationMinutes) || other.durationMinutes == durationMinutes)&&(identical(other.remainingSeconds, remainingSeconds) || other.remainingSeconds == remainingSeconds)&&(identical(other.timerStatus, timerStatus) || other.timerStatus == timerStatus)&&(identical(other.startedAt, startedAt) || other.startedAt == startedAt)&&(identical(other.pausedAt, pausedAt) || other.pausedAt == pausedAt)&&(identical(other.completedAt, completedAt) || other.completedAt == completedAt)&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.isFocusSession, isFocusSession) || other.isFocusSession == isFocusSession)&&(identical(other.keepTaskOpen, keepTaskOpen) || other.keepTaskOpen == keepTaskOpen));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,taskId,durationMinutes,remainingSeconds,timerStatus,startedAt,pausedAt,completedAt,userId,isFocusSession,keepTaskOpen);

@override
String toString() {
  return 'FocusSessionModel(id: $id, taskId: $taskId, durationMinutes: $durationMinutes, remainingSeconds: $remainingSeconds, timerStatus: $timerStatus, startedAt: $startedAt, pausedAt: $pausedAt, completedAt: $completedAt, userId: $userId, isFocusSession: $isFocusSession, keepTaskOpen: $keepTaskOpen)';
}


}

/// @nodoc
abstract mixin class _$FocusSessionModelCopyWith<$Res> implements $FocusSessionModelCopyWith<$Res> {
  factory _$FocusSessionModelCopyWith(_FocusSessionModel value, $Res Function(_FocusSessionModel) _then) = __$FocusSessionModelCopyWithImpl;
@override @useResult
$Res call({
 String id, String? taskId, int durationMinutes, int remainingSeconds, TimerStatus timerStatus, DateTime? startedAt, DateTime? pausedAt, DateTime? completedAt, String userId, bool isFocusSession, bool keepTaskOpen
});




}
/// @nodoc
class __$FocusSessionModelCopyWithImpl<$Res>
    implements _$FocusSessionModelCopyWith<$Res> {
  __$FocusSessionModelCopyWithImpl(this._self, this._then);

  final _FocusSessionModel _self;
  final $Res Function(_FocusSessionModel) _then;

/// Create a copy of FocusSessionModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? taskId = freezed,Object? durationMinutes = null,Object? remainingSeconds = null,Object? timerStatus = null,Object? startedAt = freezed,Object? pausedAt = freezed,Object? completedAt = freezed,Object? userId = null,Object? isFocusSession = null,Object? keepTaskOpen = null,}) {
  return _then(_FocusSessionModel(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,taskId: freezed == taskId ? _self.taskId : taskId // ignore: cast_nullable_to_non_nullable
as String?,durationMinutes: null == durationMinutes ? _self.durationMinutes : durationMinutes // ignore: cast_nullable_to_non_nullable
as int,remainingSeconds: null == remainingSeconds ? _self.remainingSeconds : remainingSeconds // ignore: cast_nullable_to_non_nullable
as int,timerStatus: null == timerStatus ? _self.timerStatus : timerStatus // ignore: cast_nullable_to_non_nullable
as TimerStatus,startedAt: freezed == startedAt ? _self.startedAt : startedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,pausedAt: freezed == pausedAt ? _self.pausedAt : pausedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,completedAt: freezed == completedAt ? _self.completedAt : completedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,isFocusSession: null == isFocusSession ? _self.isFocusSession : isFocusSession // ignore: cast_nullable_to_non_nullable
as bool,keepTaskOpen: null == keepTaskOpen ? _self.keepTaskOpen : keepTaskOpen // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
