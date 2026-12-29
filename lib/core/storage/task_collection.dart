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
    this.deletedAt,
    this.pendingSync = false,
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

  DateTime? deletedAt;

  late bool pendingSync;

  @Index()
  late String userId;
}

/// Write the mutation and its retry marker in the same Isar transaction.
extension TaskMutation on TaskCollection {
  void markChanged({bool delete = false}) {
    final now = DateTime.now();
    final previous = updatedAt;
    updatedAt = previous != null && !now.isAfter(previous)
        ? previous.add(const Duration(microseconds: 1))
        : now;
    if (delete) {
      deletedAt = updatedAt;
      title = '';
      description = '';
    }
    pendingSync = true;
  }
}
