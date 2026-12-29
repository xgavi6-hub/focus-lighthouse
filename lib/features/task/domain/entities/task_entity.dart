import 'package:focus_lighthouse/core/domain/entities/task_priority.dart';
export 'package:focus_lighthouse/core/domain/entities/task_priority.dart';

class TaskEntity {
  final String id;
  final String title;
  final String description;
  final bool isCompleted;
  final TaskPriority priority;
  final int? estimatedDurationMinutes;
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
    required this.createdAt,
    this.updatedAt,
    required this.userId,
  });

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
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      userId: userId ?? this.userId,
    );
  }
}
