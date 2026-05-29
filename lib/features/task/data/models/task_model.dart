import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:focus_lighthouse/features/task/domain/entities/task_entity.dart';

part 'task_model.freezed.dart';
part 'task_model.g.dart';

@freezed
abstract class TaskModel with _$TaskModel {
  const factory TaskModel({
    required String id,
    required String title,
    @Default('') String description,
    @Default(false) bool isCompleted,
    @Default(TaskPriority.medium) TaskPriority priority,
    int? estimatedDurationMinutes,
    required DateTime createdAt,
    DateTime? updatedAt,
    required String userId,
  }) = _TaskModel;

  factory TaskModel.fromJson(Map<String, dynamic> json) =>
      _$TaskModelFromJson(json);

  factory TaskModel.fromEntity(TaskEntity entity) {
    return TaskModel(
      id: entity.id,
      title: entity.title,
      description: entity.description,
      isCompleted: entity.isCompleted,
      priority: entity.priority,
      estimatedDurationMinutes: entity.estimatedDurationMinutes,
      createdAt: entity.createdAt,
      updatedAt: entity.updatedAt,
      userId: entity.userId,
    );
  }

  const TaskModel._();

  TaskEntity toEntity() {
    return TaskEntity(
      id: id,
      title: title,
      description: description,
      isCompleted: isCompleted,
      priority: priority,
      estimatedDurationMinutes: estimatedDurationMinutes,
      createdAt: createdAt,
      updatedAt: updatedAt,
      userId: userId,
    );
  }
}
