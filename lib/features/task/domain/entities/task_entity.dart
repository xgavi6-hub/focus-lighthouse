import 'package:focus_lighthouse/core/domain/entities/task_priority.dart';
export 'package:focus_lighthouse/core/domain/entities/task_priority.dart';

class TaskEntity {
  final String id;
  final String title;
  final String description;
  final bool isCompleted;
  final TaskPriority priority;
  final int? estimatedDurationMinutes;
  final String? dueDate;
  final int repeatIntervalDays;
  final String? recurrenceParentId;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final String userId;

  const TaskEntity({
    required this.id,
    required this.title,
    this.description = '',
    this.isCompleted = false,
    this.priority = TaskPriority.medium,
    this.estimatedDurationMinutes,
    this.dueDate,
    this.repeatIntervalDays = 0,
    this.recurrenceParentId,
    required this.createdAt,
    this.updatedAt,
    required this.userId,
  });

  /// The next occurrence runs in a group; completed repeat history does not.
  /// Keep the existing replay behavior for ordinary tasks.
  bool get runnableInGroup => !isCompleted || repeatIntervalDays == 0;

  // Synced tasks can predate the timer limits. An invalid estimate should
  // still let the user start a session using the configured preset.
  int? get timerMinutes => _allowedMinutes(estimatedDurationMinutes)
      ? estimatedDurationMinutes
      : null;

  static bool _allowedMinutes(int? minutes) =>
      minutes != null && minutes >= 1 && minutes <= 180;

  static bool validEstimateInput(String input) =>
      input.trim().isEmpty ||
      _allowedMinutes(int.tryParse(input.trim(), radix: 10));

  TaskEntity copyWith({
    String? id,
    String? title,
    String? description,
    bool? isCompleted,
    TaskPriority? priority,
    int? estimatedDurationMinutes,
    bool clearEstimatedDuration = false,
    String? dueDate,
    bool clearDueDate = false,
    int? repeatIntervalDays,
    String? recurrenceParentId,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? userId,
  }) {
    return TaskEntity(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      isCompleted: isCompleted ?? this.isCompleted,
      priority: priority ?? this.priority,
      estimatedDurationMinutes: clearEstimatedDuration
          ? null
          : estimatedDurationMinutes ?? this.estimatedDurationMinutes,
      dueDate: clearDueDate ? null : dueDate ?? this.dueDate,
      repeatIntervalDays: clearDueDate
          ? 0
          : repeatIntervalDays ?? this.repeatIntervalDays,
      recurrenceParentId: recurrenceParentId ?? this.recurrenceParentId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      userId: userId ?? this.userId,
    );
  }
}
