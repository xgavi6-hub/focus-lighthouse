import 'package:focus_lighthouse/features/task/data/datasource/task_datasource.dart';
import 'package:focus_lighthouse/features/task/data/models/task_model.dart';
import 'package:focus_lighthouse/features/task/domain/entities/task_entity.dart';
import 'package:focus_lighthouse/features/task/domain/repository/task_repository.dart';

class TaskRepositoryImpl implements TaskRepository {
  final TaskDatasource _datasource;

  const TaskRepositoryImpl(this._datasource);

  @override
  Future<List<TaskEntity>> getTasks({required String userId}) async {
    final models = await _datasource.getTasks(userId: userId);
    return models.map((m) => m.toEntity()).toList();
  }

  @override
  Future<TaskEntity> getTaskById({required String id}) async {
    final model = await _datasource.getTaskById(id: id);
    return model.toEntity();
  }

  @override
  Future<void> createTask({required TaskEntity task}) async {
    await _datasource.createTask(task: TaskModel.fromEntity(task));
  }

  @override
  Future<void> updateTask({required TaskEntity task}) async {
    await _datasource.updateTask(task: TaskModel.fromEntity(task));
  }

  @override
  Future<void> deleteTask({required String id}) async {
    await _datasource.deleteTask(id: id);
  }

  @override
  Future<void> toggleTaskCompletion({required String id}) async {
    final model = await _datasource.getTaskById(id: id);
    final updated = model.copyWith(isCompleted: !model.isCompleted);
    await _datasource.updateTask(task: updated);
  }
}
