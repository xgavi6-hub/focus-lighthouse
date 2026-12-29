import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:focus_lighthouse/features/focus/domain/entities/focus_session_entity.dart';

part 'focus_session_model.freezed.dart';
part 'focus_session_model.g.dart';

@freezed
abstract class FocusSessionModel with _$FocusSessionModel {
  const factory FocusSessionModel({
    required String id,
    String? taskId,
    @Default(25) int durationMinutes,
    @Default(25 * 60) int remainingSeconds,
    @Default(TimerStatus.idle) TimerStatus timerStatus,
    DateTime? startedAt,
    DateTime? pausedAt,
    DateTime? completedAt,
    required String userId,
    @Default(true) bool isFocusSession,
    @Default(false) bool keepTaskOpen,
  }) = _FocusSessionModel;

  factory FocusSessionModel.fromJson(Map<String, dynamic> json) =>
      _$FocusSessionModelFromJson(json);

  factory FocusSessionModel.fromEntity(FocusSessionEntity entity) {
    return FocusSessionModel(
      id: entity.id,
      taskId: entity.taskId,
      durationMinutes: entity.durationMinutes,
      remainingSeconds: entity.remainingSeconds,
      timerStatus: entity.timerStatus,
      startedAt: entity.startedAt,
      pausedAt: entity.pausedAt,
      completedAt: entity.completedAt,
      userId: entity.userId,
      isFocusSession: entity.isFocusSession,
      keepTaskOpen: entity.keepTaskOpen,
    );
  }

  const FocusSessionModel._();

  FocusSessionEntity toEntity() {
    return FocusSessionEntity(
      id: id,
      taskId: taskId,
      durationMinutes: durationMinutes,
      remainingSeconds: remainingSeconds,
      timerStatus: timerStatus,
      startedAt: startedAt,
      pausedAt: pausedAt,
      completedAt: completedAt,
      userId: userId,
      isFocusSession: isFocusSession,
      keepTaskOpen: keepTaskOpen,
    );
  }
}
