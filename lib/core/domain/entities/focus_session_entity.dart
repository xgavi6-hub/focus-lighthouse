import 'package:focus_lighthouse/core/domain/entities/timer_status.dart';
export 'package:focus_lighthouse/core/domain/entities/timer_status.dart';

class FocusSessionEntity {
  final String id;
  final String? taskId;
  final int durationMinutes;
  final int remainingSeconds;
  final TimerStatus timerStatus;
  final DateTime? startedAt;
  final DateTime? pausedAt;
  final DateTime? completedAt;
  final String userId;
  final bool isFocusSession;

  /// Multi-round focus completes only this session, not the linked task.
  final bool keepTaskOpen;

  const FocusSessionEntity({
    required this.id,
    this.taskId,
    this.durationMinutes = 25,
    this.remainingSeconds = 25 * 60,
    this.timerStatus = TimerStatus.idle,
    this.startedAt,
    this.pausedAt,
    this.completedAt,
    required this.userId,
    this.isFocusSession = true,
    this.keepTaskOpen = false,
  });

  FocusSessionEntity copyWith({
    String? id,
    String? taskId,
    int? durationMinutes,
    int? remainingSeconds,
    TimerStatus? timerStatus,
    DateTime? startedAt,
    DateTime? pausedAt,
    DateTime? completedAt,
    String? userId,
    bool? isFocusSession,
    bool? keepTaskOpen,
    bool clearTaskId = false,
    bool clearStartedAt = false,
    bool clearPausedAt = false,
    bool clearCompletedAt = false,
  }) {
    return FocusSessionEntity(
      id: id ?? this.id,
      taskId: clearTaskId ? null : (taskId ?? this.taskId),
      durationMinutes: durationMinutes ?? this.durationMinutes,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      timerStatus: timerStatus ?? this.timerStatus,
      startedAt: clearStartedAt ? null : (startedAt ?? this.startedAt),
      pausedAt: clearPausedAt ? null : (pausedAt ?? this.pausedAt),
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
      userId: userId ?? this.userId,
      isFocusSession: isFocusSession ?? this.isFocusSession,
      keepTaskOpen: keepTaskOpen ?? this.keepTaskOpen,
    );
  }

  bool get isActive =>
      timerStatus == TimerStatus.running || timerStatus == TimerStatus.paused;

  String get formattedTime {
    final minutes = remainingSeconds ~/ 60;
    final seconds = remainingSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  double get progress {
    final total = durationMinutes * 60;
    if (total == 0) return 0;
    return (total - remainingSeconds) / total;
  }
}
