import 'package:isar_community/isar.dart';
import 'package:focus_lighthouse/core/storage/isar_service.dart';
import 'package:focus_lighthouse/core/storage/task_collection.dart';
import 'package:focus_lighthouse/features/task/data/datasource/task_datasource.dart';
import 'package:focus_lighthouse/features/task/data/models/task_model.dart';

class TaskIsarDatasource implements TaskDatasource {
  final IsarService _isarService;

  const TaskIsarDatasource(this._isarService);

  Isar get _isar => _isarService.isar;

  @override
  Future<List<TaskModel>> getTasks({required String userId}) async {
    final collections = await _isar.taskCollections
        .filter()
        .userIdEqualTo(userId)
        .sortByCreatedAtDesc()
        .findAll();
    return collections.map(_toModel).toList();
  }

  @override
  Future<TaskModel> getTaskById({required String id}) async {
    final collection = await _isar.taskCollections
        .filter()
        .taskIdEqualTo(id)
        .findFirst();
    if (collection == null) {
      throw Exception('Task not found: $id');
    }
    return _toModel(collection);
  }

  @override
  Future<void> createTask({required TaskModel task}) async {
    final collection = _toCollection(task);
    await _isar.writeTxn(() async {
      await _isar.taskCollections.put(collection);
    });
  }

  @override
  Future<void> updateTask({required TaskModel task}) async {
    final existing = await _isar.taskCollections
        .filter()
        .taskIdEqualTo(task.id)
        .findFirst();
    if (existing == null) {
      throw Exception('Task not found: ${task.id}');
    }
    final updated = _toCollection(task);
    updated.id = existing.id;
    await _isar.writeTxn(() async {
      await _isar.taskCollections.put(updated);
    });
  }

  @override
  Future<void> deleteTask({required String id}) async {
    final existing = await _isar.taskCollections
        .filter()
        .taskIdEqualTo(id)
        .findFirst();
    if (existing != null) {
      await _isar.writeTxn(() async {
        await _isar.taskCollections.delete(existing.id);
      });
    }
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
