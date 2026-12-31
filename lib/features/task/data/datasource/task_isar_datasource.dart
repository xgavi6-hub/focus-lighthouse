import 'package:clock/clock.dart';
import 'package:isar_community/isar.dart';
import 'package:focus_lighthouse/core/domain/task_schedule.dart';
import 'package:focus_lighthouse/core/storage/recurring_tasks.dart';
import 'package:focus_lighthouse/core/storage/isar_service.dart';
import 'package:focus_lighthouse/core/storage/task_collection.dart';
import 'package:focus_lighthouse/features/task/data/datasource/task_datasource.dart';
import 'package:focus_lighthouse/features/task/data/models/task_model.dart';

class TaskIsarDatasource implements TaskDatasource {
  final IsarService _isarService;
  final String _owner;

  final void Function(List<RecurringTaskCreated>)? onRecurringTasksCreated;

  const TaskIsarDatasource(
    this._isarService,
    this._owner, {
    this.onRecurringTasksCreated,
  });

  Isar get _isar => _isarService.isar;

  @override
  Future<List<TaskModel>> getTasks({required String userId}) async {
    if (userId.isEmpty || userId != _owner) return [];
    final generated = await materializeRecurringTasks(
      _isar,
      userId: userId,
      today: clock.now().toLocal(),
    );
    if (generated.isNotEmpty) onRecurringTasksCreated?.call(generated);
    final collections = await _isar.taskCollections
        .filter()
        .userIdEqualTo(userId)
        .deletedAtIsNull()
        .sortByCreatedAtDesc()
        .findAll();
    return collections.map(_toModel).toList();
  }

  @override
  Future<TaskModel> getTaskById({required String id}) async {
    if (_owner.isEmpty) throw StateError('Sign in to access tasks');
    final collection = await _isar.taskCollections
        .filter()
        .userIdEqualTo(_owner)
        .taskIdEqualTo(id)
        .deletedAtIsNull()
        .findFirst();
    if (collection == null) {
      throw Exception('Task not found: $id');
    }
    return _toModel(collection);
  }

  @override
  Future<void> createTask({required TaskModel task}) async {
    if (_owner.isEmpty || task.userId != _owner) {
      throw StateError('Task owner mismatch');
    }
    final collection = _toCollection(task);
    if (collection.isCompleted && (collection.repeatIntervalDays ?? 0) > 0) {
      collection.completedOn = taskDate(clock.now().toLocal());
    }
    collection.markChanged();
    await _isar.writeTxn(() async {
      await _isar.taskCollections.put(collection);
    });
  }

  @override
  Future<void> updateTask({required TaskModel task}) async {
    if (_owner.isEmpty || task.userId != _owner) {
      throw StateError('Task owner mismatch');
    }
    await _isar.writeTxn(() async {
      final existing = await _isar.taskCollections.getByTaskId(task.id);
      if (existing == null ||
          existing.userId != _owner ||
          existing.deletedAt != null) {
        throw Exception('Task not found: ${task.id}');
      }
      final updated = _toCollection(task)
        ..id = existing.id
        ..createdAt = existing.createdAt
        ..updatedAt = existing.updatedAt;
      if (updated.isCompleted && (updated.repeatIntervalDays ?? 0) > 0) {
        updated.completedOn = existing.isCompleted
            ? existing.completedOn ?? taskDate(clock.now().toLocal())
            : taskDate(clock.now().toLocal());
      }
      updated.markChanged();
      await _isar.taskCollections.put(updated);
      await discardStaleSeed(_isar, updated);
    });
  }

  @override
  Future<void> updateCompletion({required String id, bool? completed}) async {
    if (_owner.isEmpty) return;
    await _isar.writeTxn(() async {
      final row = await _isar.taskCollections.getByTaskId(id);
      if (row == null ||
          row.userId != _owner ||
          row.deletedAt != null ||
          row.isCompleted == completed) {
        return;
      }
      row.setCompletion(
        completed ?? !row.isCompleted,
        completedAt: clock.now(),
      );
      row.markChanged();
      await _isar.taskCollections.put(row);
      await discardStaleSeed(_isar, row);
    });
  }

  @override
  Future<void> deleteTask({required String id}) async {
    if (_owner.isEmpty) return;
    await _isar.writeTxn(() async {
      final row = await _isar.taskCollections.getByTaskId(id);
      if (row == null || row.userId != _owner || row.deletedAt != null) return;
      row.markChanged(delete: true);
      await _isar.taskCollections.put(row);
      await discardStaleSeed(_isar, row);
    });
  }

  TaskCollection _toCollection(TaskModel model) {
    return TaskCollection(
      taskId: model.id,
      title: model.title,
      description: model.description,
      isCompleted: model.isCompleted,
      priority: model.priority,
      estimatedDurationMinutes: model.estimatedDurationMinutes,
      dueDate: validTaskDate(model.dueDate),
      repeatIntervalDays: validRepeatInterval(
        model.repeatIntervalDays,
        validTaskDate(model.dueDate),
      ),
      recurrenceParentId: model.recurrenceParentId,
      createdAt: model.createdAt,
      updatedAt: model.updatedAt,
      userId: model.userId,
    );
  }

  TaskModel _toModel(TaskCollection collection) {
    return TaskModel(
      id: collection.taskId,
      title: collection.title,
      description: collection.description,
      isCompleted: collection.isCompleted,
      priority: collection.priority,
      estimatedDurationMinutes: collection.estimatedDurationMinutes,
      dueDate: validTaskDate(collection.dueDate),
      repeatIntervalDays: validRepeatInterval(
        collection.repeatIntervalDays,
        validTaskDate(collection.dueDate),
      ),
      recurrenceParentId: collection.recurrenceParentId,
      createdAt: collection.createdAt,
      updatedAt: collection.updatedAt,
      userId: collection.userId,
    );
  }
}
