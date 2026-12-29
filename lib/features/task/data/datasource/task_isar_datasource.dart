import 'package:isar_community/isar.dart';
import 'package:focus_lighthouse/core/storage/isar_service.dart';
import 'package:focus_lighthouse/core/storage/task_collection.dart';
import 'package:focus_lighthouse/features/task/data/datasource/task_datasource.dart';
import 'package:focus_lighthouse/features/task/data/models/task_model.dart';

class TaskIsarDatasource implements TaskDatasource {
  final IsarService _isarService;
  final String _owner;

  const TaskIsarDatasource(this._isarService, this._owner);

  Isar get _isar => _isarService.isar;

  @override
  Future<List<TaskModel>> getTasks({required String userId}) async {
    if (userId.isEmpty || userId != _owner) return [];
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
    final collection = _toCollection(task)..markChanged();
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
        ..updatedAt = existing.updatedAt
        ..markChanged();
      await _isar.taskCollections.put(updated);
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
      row.isCompleted = completed ?? !row.isCompleted;
      row.markChanged();
      await _isar.taskCollections.put(row);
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
      createdAt: collection.createdAt,
      updatedAt: collection.updatedAt,
      userId: collection.userId,
    );
  }
}
