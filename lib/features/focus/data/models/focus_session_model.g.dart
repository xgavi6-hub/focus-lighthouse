// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'focus_session_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_FocusSessionModel _$FocusSessionModelFromJson(Map<String, dynamic> json) =>
    _FocusSessionModel(
      id: json['id'] as String,
      taskId: json['taskId'] as String?,
      durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 25,
      remainingSeconds: (json['remainingSeconds'] as num?)?.toInt() ?? 25 * 60,
      timerStatus:
          $enumDecodeNullable(_$TimerStatusEnumMap, json['timerStatus']) ??
          TimerStatus.idle,
      startedAt: json['startedAt'] == null
          ? null
          : DateTime.parse(json['startedAt'] as String),
      pausedAt: json['pausedAt'] == null
          ? null
          : DateTime.parse(json['pausedAt'] as String),
      completedAt: json['completedAt'] == null
          ? null
          : DateTime.parse(json['completedAt'] as String),
      userId: json['userId'] as String,
      isFocusSession: json['isFocusSession'] as bool? ?? true,
      keepTaskOpen: json['keepTaskOpen'] as bool? ?? false,
    );

Map<String, dynamic> _$FocusSessionModelToJson(_FocusSessionModel instance) =>
    <String, dynamic>{
      'id': instance.id,
      'taskId': instance.taskId,
      'durationMinutes': instance.durationMinutes,
      'remainingSeconds': instance.remainingSeconds,
      'timerStatus': _$TimerStatusEnumMap[instance.timerStatus]!,
      'startedAt': instance.startedAt?.toIso8601String(),
      'pausedAt': instance.pausedAt?.toIso8601String(),
      'completedAt': instance.completedAt?.toIso8601String(),
      'userId': instance.userId,
      'isFocusSession': instance.isFocusSession,
      'keepTaskOpen': instance.keepTaskOpen,
    };

const _$TimerStatusEnumMap = {
  TimerStatus.idle: 'idle',
  TimerStatus.running: 'running',
  TimerStatus.paused: 'paused',
  TimerStatus.completed: 'completed',
};
