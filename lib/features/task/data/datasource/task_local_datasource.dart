import 'package:focus_lighthouse/features/task/data/datasource/task_datasource.dart';
import 'package:focus_lighthouse/features/task/data/models/task_model.dart';

class TaskLocalDatasource implements TaskDatasource {
  final Map<String, TaskModel> _store = {};

  @override
  Future<List<TaskModel>> getTasks({required String userId}) async {
    return _store.values.where((t) => t.userId == userId).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<TaskModel> getTaskById({required String id}) async {
    final task = _store[id];
    if (task == null) {
      throw Exception('Task not found: $id');
    }
    return task;
  }

  @override
  Future<void> createTask({required TaskModel task}) async {
    _store[task.id] = task;
  }

  @override
  Future<void> updateTask({required TaskModel task}) async {
    if (!_store.containsKey(task.id)) {
      throw Exception('Task not found: ${task.id}');
    }
    _store[task.id] = task;
  }

  @override
  Future<void> updateCompletion({required String id, bool? completed}) async {
    final task = _store[id];
    if (task == null || task.isCompleted == completed) return;
    _store[id] = task.copyWith(isCompleted: completed ?? !task.isCompleted);
  }

  @override
  Future<void> deleteTask({required String id}) async {
    _store.remove(id);
  }
}
