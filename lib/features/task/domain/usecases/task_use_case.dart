import '../entities/task_entity.dart';
import '../repository/task_repository.dart';

class TaskUseCase {
  final TaskRepository _repository;

  const TaskUseCase(this._repository);

  Future<List<TaskEntity>> getTasks({required String userId}) {
    return _repository.getTasks(userId: userId);
  }

  Future<TaskEntity> getTaskById({required String id}) {
    return _repository.getTaskById(id: id);
  }

  Future<void> createTask({required TaskEntity task}) {
    return _repository.createTask(task: task);
  }

  Future<void> updateTask({required TaskEntity task}) {
    return _repository.updateTask(task: task);
  }

  Future<void> deleteTask({required String id}) {
    return _repository.deleteTask(id: id);
  }

  Future<void> updateCompletion({required String id, bool? completed}) {
    return _repository.updateCompletion(id: id, completed: completed);
  }
}
