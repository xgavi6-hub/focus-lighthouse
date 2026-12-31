import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:async';
import 'package:uuid/uuid.dart';
import 'package:focus_lighthouse/core/services/cloud/account_sync_provider.dart';
import 'package:focus_lighthouse/core/providers/local_day_provider.dart';
import 'package:focus_lighthouse/core/domain/task_schedule.dart';
import 'package:focus_lighthouse/core/storage/isar_provider.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/task_group_provider.dart';
import 'package:focus_lighthouse/features/task/data/datasource/task_datasource.dart';
import 'package:focus_lighthouse/features/task/data/datasource/task_isar_datasource.dart';
import 'package:focus_lighthouse/features/task/data/repository_impl/task_repository_impl.dart';
import 'package:focus_lighthouse/features/task/domain/entities/task_entity.dart';
import 'package:focus_lighthouse/features/task/domain/usecases/task_use_case.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';

final taskDatasourceProvider = Provider<TaskDatasource>((ref) {
  final isarService = ref.watch(isarServiceProvider);
  final account = ref.watch(accountSessionProvider);
  return TaskIsarDatasource(
    isarService,
    account.userId,
    onRecurringTasksCreated: (generated) {
      if (!account.active) return;
      final groups = ref.read(taskGroupProvider);
      final notifier = ref.read(taskGroupProvider.notifier);
      for (final task in generated) {
        final group = groups.taskToGroup[task.parentId];
        if (group != null && !groups.taskToGroup.containsKey(task.id)) {
          notifier.assignTask(task.id, group, userId: account.userId);
        }
      }
      unawaited(ref.read(cloudSyncServiceProvider).pushPending(account.userId));
    },
  );
});

final taskRepositoryProvider = Provider<TaskRepositoryImpl>((ref) {
  final datasource = ref.watch(taskDatasourceProvider);
  return TaskRepositoryImpl(datasource);
});

final taskUseCaseProvider = Provider<TaskUseCase>((ref) {
  final repository = ref.watch(taskRepositoryProvider);
  return TaskUseCase(repository);
});

class TaskNotifier extends AsyncNotifier<List<TaskEntity>> {
  @override
  Future<List<TaskEntity>> build() async {
    ref.watch(taskRevisionProvider);
    final useCase = ref.watch(taskUseCaseProvider);
    final userId = ref.watch(currentUserIdProvider);
    if (userId.isEmpty) return [];
    ref.watch(localDayProvider);
    final order = ref.watch(taskGroupProvider.select((s) => s.taskOrder));
    final ranks = {for (var i = 0; i < order.length; i++) order[i]: i};
    final tasks = await useCase.getTasks(userId: userId);
    tasks.sort((a, b) {
      final position = (ranks[a.id] ?? order.length).compareTo(
        ranks[b.id] ?? order.length,
      );
      if (position != 0) return position;
      final date = a.createdAt.compareTo(b.createdAt);
      return date != 0 ? date : a.id.compareTo(b.id);
    });
    return tasks;
  }

  /// Returns the ID of the newly created task.
  /// Group metadata is stored separately from task content.
  Future<String> addTask({
    required String title,
    String description = '',
    TaskPriority priority = TaskPriority.medium,
    int? estimatedDurationMinutes,
    String? groupName,
    String? dueDate,
    int repeatIntervalDays = 0,
  }) async {
    final useCase = ref.read(taskUseCaseProvider);
    final account = ref.read(accountSessionProvider);
    final userId = account.userId;
    if (userId.isEmpty) throw StateError('Sign in to add tasks');
    final id = const Uuid().v4();
    final task = TaskEntity(
      id: id,
      title: title,
      description: description,
      priority: priority,
      estimatedDurationMinutes: estimatedDurationMinutes,
      dueDate: validTaskDate(dueDate),
      repeatIntervalDays: validRepeatInterval(
        repeatIntervalDays,
        validTaskDate(dueDate),
      ),
      createdAt: DateTime.now(),
      userId: userId,
    );
    await useCase.createTask(task: task);
    if (!account.active) return id;
    if (groupName != null) {
      ref
          .read(taskGroupProvider.notifier)
          .assignTask(id, groupName, userId: userId);
    }
    _afterChange(account);
    return id;
  }

  void _afterChange(AccountSession account) {
    if (!account.active) return;
    unawaited(ref.read(cloudSyncServiceProvider).pushPending(account.userId));
    ref.invalidateSelf();
  }

  Future<void> updateCompletion({required String id, bool? completed}) async {
    final account = ref.read(accountSessionProvider);
    if (!account.active) return;
    await ref
        .read(taskUseCaseProvider)
        .updateCompletion(id: id, completed: completed);
    _afterChange(account);
  }

  Future<void> removeTask({required String id}) async {
    final account = ref.read(accountSessionProvider);
    if (!account.active) return;
    await ref.read(taskUseCaseProvider).deleteTask(id: id);
    if (!account.active) return;
    final groups = ref.read(taskGroupProvider);
    if (groups.taskToGroup.containsKey(id) || groups.taskOrder.contains(id)) {
      ref
          .read(taskGroupProvider.notifier)
          .unassignTask(id, userId: account.userId, deleted: true);
    }
    _afterChange(account);
  }

  Future<void> updateTask({required TaskEntity task}) async {
    final account = ref.read(accountSessionProvider);
    if (!account.active || task.userId != account.userId) return;
    await ref.read(taskUseCaseProvider).updateTask(task: task);
    _afterChange(account);
  }

  Future<void> reorderTasks(List<String> orderedIds) async {
    final account = ref.read(accountSessionProvider);
    if (!account.active) return;
    final tasks = state.valueOrNull;
    if (tasks == null) return;
    final owned = {
      for (final task in tasks)
        if (task.userId == account.userId) task.id,
    };
    final ids = {...orderedIds.where(owned.contains), ...owned};
    if (ids.isEmpty) return;
    await ref
        .read(taskGroupProvider.notifier)
        .setTaskOrder(ids.toList(), userId: account.userId);
  }
}

final taskProvider = AsyncNotifierProvider<TaskNotifier, List<TaskEntity>>(
  TaskNotifier.new,
);
