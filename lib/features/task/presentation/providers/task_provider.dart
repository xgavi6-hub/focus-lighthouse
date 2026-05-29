import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar_community/isar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:focus_lighthouse/core/services/cloud/cloud_data_service.dart';
import 'package:focus_lighthouse/core/storage/isar_provider.dart';
import 'package:focus_lighthouse/core/storage/task_collection.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/task_group_provider.dart';
import 'package:focus_lighthouse/features/task/data/datasource/task_datasource.dart';
import 'package:focus_lighthouse/features/task/data/datasource/task_isar_datasource.dart';
import 'package:focus_lighthouse/features/task/data/repository_impl/task_repository_impl.dart';
import 'package:focus_lighthouse/features/task/domain/entities/task_entity.dart';
import 'package:focus_lighthouse/features/task/domain/usecases/task_use_case.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';

final taskDatasourceProvider = Provider<TaskDatasource>((ref) {
  final isarService = ref.watch(isarServiceProvider);
  return TaskIsarDatasource(isarService);
});

final taskRepositoryProvider = Provider<TaskRepositoryImpl>((ref) {
  final datasource = ref.watch(taskDatasourceProvider);
  return TaskRepositoryImpl(datasource);
});

final taskUseCaseProvider = Provider<TaskUseCase>((ref) {
  final repository = ref.watch(taskRepositoryProvider);
  return TaskUseCase(repository);
});

DateTime _parseDt(String s) {
  final dt = DateTime.tryParse(s);
  if (dt == null) return DateTime.now();
  if (s.endsWith('Z') || s.contains('+') || s.contains(RegExp(r'-\d{2}:'))) return dt;
  return dt.subtract(const Duration(hours: 8));
}

Map<String, dynamic> _taskToJson(TaskEntity t, String userId, [String? groupName]) => {
      'id': t.id,
      'user_id': userId,
      'title': t.title,
      'description': t.description,
      'priority': t.priority.index,
      'estimated_duration_minutes': t.estimatedDurationMinutes,
      'is_completed': t.isCompleted,
      if (groupName != null) 'group_name': groupName,
      'sort_order': 0,
      'created_at': t.createdAt.toUtc().toIso8601String(),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };

class TaskNotifier extends AsyncNotifier<List<TaskEntity>> {
  @override
  Future<List<TaskEntity>> build() async {
    final useCase = ref.watch(taskUseCaseProvider);
    final userId = ref.watch(currentUserIdProvider);
    final tasks = await useCase.getTasks(userId: userId);
    tasks.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return tasks;
  }

  /// Returns the ID of the newly created task.
  /// Pass [groupName] to assign the task to a group on creation (syncs to cloud).
  Future<String> addTask({
    required String title,
    String description = '',
    TaskPriority priority = TaskPriority.medium,
    int? estimatedDurationMinutes,
    String? groupName,
  }) async {
    final useCase = ref.read(taskUseCaseProvider);
    final userId = ref.read(currentUserIdProvider);
    final id = DateTime.now().millisecondsSinceEpoch.toString();
    final task = TaskEntity(
      id: id,
      title: title,
      description: description,
      priority: priority,
      estimatedDurationMinutes: estimatedDurationMinutes,
      createdAt: DateTime.now(),
      userId: userId,
    );
    await useCase.createTask(task: task);
    // Sync with group_name so other devices receive the assignment atomically
    await _syncTaskToCloud(task, userId, groupName: groupName);
    ref.invalidateSelf();
    return id;
  }

  Future<void> toggleComplete({required String id}) async {
    final useCase = ref.read(taskUseCaseProvider);
    await useCase.toggleTaskCompletion(id: id);
    final tasks = state.valueOrNull ?? [];
    TaskEntity? updated;
    for (final t in tasks) {
      if (t.id == id) { updated = t; break; }
    }
    if (updated != null) {
      try {
        await CloudDataService().toggleTaskComplete(id, !updated.isCompleted);
      } catch (_) {}
    }
    ref.invalidateSelf();
  }

  Future<void> removeTask({required String id}) async {
    final useCase = ref.read(taskUseCaseProvider);
    final userId = ref.read(currentUserIdProvider);
    await useCase.deleteTask(id: id);
    await _deleteTaskFromCloud(id, userId);
    ref.invalidateSelf();
  }

  Future<void> updateTask({required TaskEntity task}) async {
    final useCase = ref.read(taskUseCaseProvider);
    final userId = ref.read(currentUserIdProvider);
    await useCase.updateTask(task: task);
    // Sync WITHOUT created_at — editing should not affect order
    try {
      final groupName = ref.read(taskGroupProvider).taskToGroup[task.id];
      await CloudDataService().upsertTask({
        'id': task.id,
        'user_id': userId,
        'title': task.title,
        'description': task.description,
        'priority': task.priority.index,
        'estimated_duration_minutes': task.estimatedDurationMinutes,
        'is_completed': task.isCompleted,
        if (groupName != null) 'group_name': groupName,
        'sort_order': 0,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (_) {}
    ref.invalidateSelf();
  }

  /// Reorder tasks and sync new order to cloud.
  Future<void> reorderTasks(List<String> orderedIds) async {
    final now = DateTime.now();
    final tasks = state.valueOrNull ?? [];
    final userId = ref.read(currentUserIdProvider);
    final isar = ref.read(isarServiceProvider).isar;
    final synced = <TaskEntity>[];

    // Phase 1: atomically update all createdAt in a single writeTxn.
    // No await in between — toggle/edit cannot see partial state.
    await isar.writeTxn(() async {
      for (var i = 0; i < orderedIds.length; i++) {
        final task = tasks.where((t) => t.id == orderedIds[i]).firstOrNull;
        if (task == null) continue;
        final updated = task.copyWith(
          createdAt: now.subtract(Duration(minutes: orderedIds.length - i)),
        );
        final existing = await isar.taskCollections
            .filter()
            .taskIdEqualTo(task.id)
            .findFirst();
        if (existing != null) {
          existing.createdAt = updated.createdAt;
          await isar.taskCollections.put(existing);
        }
        synced.add(updated);
      }
    });

    // Phase 2: fire-and-forget cloud sync.
    // No invalidateSelf — _localTasks already correct, provider loading→data
    // transition causes a visible flash in ReorderableListView.
    for (final t in synced) {
      _syncTaskToCloud(t, userId);
    }
  }

  Future<void> _syncTaskToCloud(TaskEntity t, String userId, {String? groupName}) async {
    try {
      final stateGroupName = ref.read(taskGroupProvider).taskToGroup[t.id];
      await CloudDataService().upsertTask(
        _taskToJson(t, userId, groupName ?? stateGroupName),
      );
    } catch (_) {}
  }

  Future<void> _deleteTaskFromCloud(String id, String userId) async {
    try { await CloudDataService().deleteTask(id); } catch (_) {}
  }
}

final taskProvider =
    AsyncNotifierProvider<TaskNotifier, List<TaskEntity>>(TaskNotifier.new);

/// Keeps a Supabase Realtime subscription alive for tasks, invalidating
/// the local task list when cloud changes arrive from other devices.
final taskRealtimeProvider = Provider<void>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  final channel = Supabase.instance.client
      .channel('tasks-$userId')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'tasks',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'user_id',
          value: userId,
        ),
        callback: (payload) async {
          try {
            // ignore: avoid_print
            print('[REALTIME TASKS] Received change: ${payload.eventType}');
            final isar = ref.read(isarServiceProvider).isar;

            if (payload.eventType == PostgresChangeEvent.delete) {
              // Handle deletion
              final oldRecord = payload.oldRecord;
              final taskId = oldRecord['id'] as String?;
              if (taskId != null) {
                final existing = await isar.taskCollections
                    .filter()
                    .taskIdEqualTo(taskId)
                    .findFirst();
                if (existing != null) {
                  await isar.writeTxn(() async {
                    await isar.taskCollections.delete(existing.id);
                  });
                  // ignore: avoid_print
                  print('[REALTIME TASKS] Deleted $taskId');
                  // Clean up stale group mapping
                  ref.read(taskGroupProvider.notifier).unassignTask(taskId);
                  ref.invalidate(taskProvider);
                }
              }
              return;
            }

            // Handle insert / update
            final record = payload.newRecord;
            final taskId = record['id'] as String?;
            if (taskId == null) return;
            final existing = await isar.taskCollections
                .filter()
                .taskIdEqualTo(taskId)
                .findFirst();
            if (existing != null) {
              // Snapshot before write to detect actual changes
              final oldCreatedAt = existing.createdAt;
              final oldTitle = existing.title;
              final oldIsCompleted = existing.isCompleted;
              final oldPriority = existing.priority;
              final oldDescription = existing.description;
              final oldEstDuration = existing.estimatedDurationMinutes;
              await isar.writeTxn(() async {
                existing.isCompleted = record['is_completed'] as bool? ?? existing.isCompleted;
                existing.title = record['title'] as String? ?? existing.title;
                existing.description = record['description'] as String? ?? existing.description;
                existing.priority = TaskPriority.values[(record['priority'] as int?)?.clamp(0, 2) ?? existing.priority.index];
                existing.estimatedDurationMinutes = record['estimated_duration_minutes'] as int? ?? existing.estimatedDurationMinutes;
                if (record['created_at'] != null) {
                  existing.createdAt = _parseDt(record['created_at'] as String);
                }
                await isar.taskCollections.put(existing);
              });
              // Sync group assignment from cloud
              final groupName = record['group_name'] as String?;
              if (groupName != null && groupName.isNotEmpty) {
                ref.read(taskGroupProvider.notifier).assignTask(taskId, groupName);
              }
              // Only invalidate if something actually changed (avoids flicker from self-originated events)
              if (existing.createdAt != oldCreatedAt ||
                  existing.title != oldTitle ||
                  existing.isCompleted != oldIsCompleted ||
                  existing.priority != oldPriority ||
                  existing.description != oldDescription ||
                  existing.estimatedDurationMinutes != oldEstDuration) {
                ref.invalidate(taskProvider);
                // ignore: avoid_print
                print('[REALTIME TASKS] Updated $taskId');
              }
            } else {
              // New task from cloud — insert
              await isar.writeTxn(() async {
                await isar.taskCollections.put(TaskCollection(
                  taskId: taskId,
                  userId: ref.read(currentUserIdProvider),
                  title: record['title'] as String? ?? '',
                  description: record['description'] as String? ?? '',
                  priority: TaskPriority.values[(record['priority'] as int?)?.clamp(0, 2) ?? 1],
                  estimatedDurationMinutes: record['estimated_duration_minutes'] as int?,
                  isCompleted: record['is_completed'] as bool? ?? false,
                  createdAt: record['created_at'] != null
                      ? _parseDt(record['created_at'] as String)
                      : DateTime.now(),
                ));
              });
              // Sync group assignment from cloud
              final groupName = record['group_name'] as String?;
              if (groupName != null && groupName.isNotEmpty) {
                ref.read(taskGroupProvider.notifier).assignTask(taskId, groupName);
              }
              ref.invalidate(taskProvider);
              // ignore: avoid_print
              print('[REALTIME TASKS] Inserted $taskId');
            }
          } catch (e) {
            // ignore: avoid_print
            print('[REALTIME TASKS] Error: $e');
          }
        },
      )
      .subscribe();

  ref.onDispose(() => channel.unsubscribe());
});
