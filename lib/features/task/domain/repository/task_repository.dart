import '../entities/task_entity.dart';

abstract class TaskRepository {
  Future<List<TaskEntity>> getTasks({required String userId});
  Future<TaskEntity> getTaskById({required String id});
  Future<void> createTask({required TaskEntity task});
  Future<void> updateTask({required TaskEntity task});
  Future<void> deleteTask({required String id});
  Future<void> updateCompletion({required String id, bool? completed});
}
