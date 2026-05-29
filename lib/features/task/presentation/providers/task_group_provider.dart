import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:focus_lighthouse/core/services/cloud/cloud_data_service.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/task_provider.dart';

/// UI-level task grouping with cross-device sync via Supabase Realtime.
/// Local (SharedPreferences) is authoritative; cloud sync is best-effort.
class TaskGroupNotifier extends StateNotifier<TaskGroupState> {
  TaskGroupNotifier() : super(const TaskGroupState()) {
    _load();
  }

  static const _key = 'task_group_state';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      state = TaskGroupState.fromJson(data);
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(state.toJson()));
    } catch (_) {}
  }

  /// Push full state to Supabase (best-effort, never throws).
  Future<void> _syncToCloud(String userId) async {
    try {
      await CloudDataService().upsertGroupState(
        userId: userId,
        data: state.toJson(),
      );
    } catch (_) {}
  }

  /// Create an empty group (no tasks assigned yet).
  void createGroup(String groupName, {String? userId}) {
    final newOrder = List<String>.from(state.groupOrder);
    if (!newOrder.contains(groupName)) {
      newOrder.add(groupName);
    }
    state = state.copyWith(groupOrder: newOrder);
    _save();
    if (userId != null) _syncToCloud(userId);
  }

  /// Assign a task to a group. Creates the group if it doesn't exist.
  void assignTask(String taskId, String groupName, {String? userId}) {
    final newMap = Map<String, String>.from(state.taskToGroup);
    newMap[taskId] = groupName;
    final newOrder = List<String>.from(state.groupOrder);
    if (!newOrder.contains(groupName)) {
      newOrder.add(groupName);
    }
    state = state.copyWith(taskToGroup: newMap, groupOrder: newOrder);
    _save();
    if (userId != null) _syncToCloud(userId);
  }

  /// Remove a task from its group.
  /// If the group becomes empty, it is automatically removed from groupOrder.
  void unassignTask(String taskId, {String? userId}) {
    final newMap = Map<String, String>.from(state.taskToGroup);
    final oldGroup = newMap.remove(taskId);
    var newOrder = List<String>.from(state.groupOrder);
    // If no tasks remain in the old group, clean up the empty group shell
    if (oldGroup != null && !newMap.values.contains(oldGroup)) {
      newOrder.remove(oldGroup);
    }
    state = state.copyWith(taskToGroup: newMap, groupOrder: newOrder);
    _save();
    if (userId != null) _syncToCloud(userId);
  }

  /// Bulk assign — used when importing from AI.
  void assignTaskList(List<String> taskIds, String groupName, {String? userId}) {
    final newMap = Map<String, String>.from(state.taskToGroup);
    for (final id in taskIds) {
      newMap[id] = groupName;
    }
    final newOrder = List<String>.from(state.groupOrder);
    if (!newOrder.contains(groupName)) {
      newOrder.add(groupName);
    }
    state = state.copyWith(taskToGroup: newMap, groupOrder: newOrder);
    _save();
    if (userId != null) _syncToCloud(userId);
  }

  /// Rename a group. Merges into existing group if newName already exists.
  void renameGroup(String oldName, String newName, {String? userId}) {
    if (oldName == newName) return;
    final newMap = <String, String>{};
    for (final entry in state.taskToGroup.entries) {
      newMap[entry.key] = entry.value == oldName ? newName : entry.value;
    }
    var newOrder = state.groupOrder.map((g) => g == oldName ? newName : g).toList();
    // Deduplicate if newName already existed elsewhere
    final seen = <String>{};
    newOrder = newOrder.where((g) => seen.add(g)).toList();
    state = state.copyWith(taskToGroup: newMap, groupOrder: newOrder);
    _save();
    if (userId != null) _syncToCloud(userId);
  }

  /// Delete a group (tasks become ungrouped).
  void deleteGroup(String groupName, {String? userId}) {
    final newMap = <String, String>{};
    for (final entry in state.taskToGroup.entries) {
      if (entry.value != groupName) {
        newMap[entry.key] = entry.value;
      }
    }
    final newOrder = state.groupOrder.where((g) => g != groupName).toList();
    state = state.copyWith(taskToGroup: newMap, groupOrder: newOrder);
    _save();
    if (userId != null) _syncToCloud(userId);
  }

  /// Remove deleted task IDs from the mapping.
  void cleanupTaskIds(List<String> existingIds, {String? userId}) {
    final existingSet = existingIds.toSet();
    final newMap = <String, String>{};
    var changed = false;
    for (final entry in state.taskToGroup.entries) {
      if (existingSet.contains(entry.key)) {
        newMap[entry.key] = entry.value;
      } else {
        changed = true;
      }
    }
    if (changed) {
      state = state.copyWith(taskToGroup: newMap);
      _save();
      if (userId != null) _syncToCloud(userId);
    }
  }

  /// Apply state from cloud (called on init pull and Realtime events).
  /// Merges: cloud data fills in gaps; local non-conflicting entries preserved.
  /// Only keeps taskToGroup entries for tasks that exist locally.
  void applyCloudState(TaskGroupState cloudState, {Set<String>? existingTaskIds}) {
    final merged = <String, String>{};
    for (final entry in cloudState.taskToGroup.entries) {
      // Only accept mappings for tasks that actually exist locally
      if (existingTaskIds != null && !existingTaskIds.contains(entry.key)) continue;
      merged[entry.key] = entry.value;
    }
    // Local entries that cloud doesn't know about are kept (if task still exists)
    for (final entry in state.taskToGroup.entries) {
      if (!merged.containsKey(entry.key)) {
        if (existingTaskIds == null || existingTaskIds.contains(entry.key)) {
          merged[entry.key] = entry.value;
        }
      }
    }
    // Cloud group order wins for known groups, append local-only groups
    final mergedOrder = <String>[...cloudState.groupOrder];
    for (final g in state.groupOrder) {
      if (!mergedOrder.contains(g)) mergedOrder.add(g);
    }
    state = state.copyWith(taskToGroup: merged, groupOrder: mergedOrder);
    _save();
  }
}

class TaskGroupState {
  final Map<String, String> taskToGroup; // taskId → groupName
  final List<String> groupOrder;

  const TaskGroupState({
    this.taskToGroup = const {},
    this.groupOrder = const [],
  });

  TaskGroupState copyWith({
    Map<String, String>? taskToGroup,
    List<String>? groupOrder,
  }) {
    return TaskGroupState(
      taskToGroup: taskToGroup ?? this.taskToGroup,
      groupOrder: groupOrder ?? this.groupOrder,
    );
  }

  Map<String, dynamic> toJson() => {
        'taskToGroup': taskToGroup,
        'groupOrder': groupOrder,
      };

  factory TaskGroupState.fromJson(Map<String, dynamic> json) {
    return TaskGroupState(
      taskToGroup: (json['taskToGroup'] as Map<String, dynamic>?)?.map(
            (k, v) => MapEntry(k.toString(), v.toString()),
          ) ??
          {},
      groupOrder: (json['groupOrder'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
    );
  }
}

final taskGroupProvider =
    StateNotifierProvider<TaskGroupNotifier, TaskGroupState>((ref) {
  return TaskGroupNotifier();
});

/// Keeps a Supabase Realtime subscription alive for task_group_state,
/// syncing group metadata (names + order) across devices.
/// Also performs an initial pull from cloud on first activation.
final taskGroupRealtimeProvider = Provider<void>((ref) {
  final userId = ref.watch(currentUserIdProvider);

  // —— Init pull: fetch cloud state and merge ——
  final cloud = CloudDataService();
  cloud.fetchGroupState(userId).then((data) async {
    if (data != null) {
      try {
        final cloudState = TaskGroupState.fromJson(data);
        final existingIds = (ref.read(taskProvider).valueOrNull ?? [])
            .map((t) => t.id).toSet();
        ref.read(taskGroupProvider.notifier).applyCloudState(cloudState,
          existingTaskIds: existingIds);
      } catch (_) {}
    }
  });

  // —— Realtime subscription ——
  final channel = Supabase.instance.client
      .channel('task_group_state-$userId')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'task_group_state',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'user_id',
          value: userId,
        ),
        callback: (payload) async {
          try {
            // ignore: avoid_print
            print('[REALTIME GROUPS] Received change: ${payload.eventType}');

            if (payload.eventType == PostgresChangeEvent.delete) return;

            final record = payload.newRecord;
            final data = record['data'] as Map<String, dynamic>?;
            if (data == null) return;

            final cloudState = TaskGroupState.fromJson(
              Map<String, dynamic>.from(data),
            );
            final existingIds = (ref.read(taskProvider).valueOrNull ?? [])
                .map((t) => t.id).toSet();
            ref.read(taskGroupProvider.notifier).applyCloudState(cloudState,
              existingTaskIds: existingIds);
          } catch (e) {
            // ignore: avoid_print
            print('[REALTIME GROUPS] Error: $e');
          }
        },
      )
      .subscribe();

  ref.onDispose(() => channel.unsubscribe());
});
