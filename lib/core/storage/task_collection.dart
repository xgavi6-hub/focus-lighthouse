import 'package:isar_community/isar.dart';
import 'package:focus_lighthouse/core/domain/entities/task_priority.dart';

part 'task_collection.g.dart';

@collection
class TaskCollection {
  TaskCollection({
    this.id = Isar.autoIncrement,
    required this.taskId,
    required this.title,
    this.description = '',
    this.isCompleted = false,
    this.priority = TaskPriority.medium,
    this.estimatedDurationMinutes,
    required this.createdAt,
    this.updatedAt,
    required this.userId,
  });

  Id id = Isar.autoIncrement;

  @Index(unique: true)
  late String taskId;

  late String title;

  late String description;

  late bool isCompleted;

  @enumerated
  late TaskPriority priority;

  int? estimatedDurationMinutes;

  @Index()
  late DateTime createdAt;

  DateTime? updatedAt;

  @Index()
  late String userId;
}
