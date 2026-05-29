import 'package:focus_lighthouse/features/task/data/models/task_model.dart';

abstract class TaskDatasource {
  Future<List<TaskModel>> getTasks({required String userId});
  Future<TaskModel> getTaskById({required String id});
  Future<void> createTask({required TaskModel task});
  Future<void> updateTask({required TaskModel task});
  Future<void> deleteTask({required String id});
}
