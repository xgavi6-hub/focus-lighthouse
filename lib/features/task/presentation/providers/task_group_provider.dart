import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar_community/isar.dart';
import 'package:focus_lighthouse/core/storage/account_preferences.dart';
import 'package:focus_lighthouse/core/storage/isar_provider.dart';
import 'package:focus_lighthouse/core/storage/task_collection.dart';
import 'package:focus_lighthouse/core/services/cloud/account_sync_provider.dart';
import 'package:focus_lighthouse/core/services/cloud/cloud_data_service.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';

/// UI-level task grouping with cross-device sync via Supabase Realtime.
/// The group snapshot and its pending timestamp are persisted together.
class TaskGroupNotifier extends StateNotifier<TaskGroupState> {
  TaskGroupNotifier(
    this._prefs,
    TaskGroupState initial,
    this._cloud,
    this._version,
    this._pending,
  ) : super(initial);

  final CloudDataService Function() _cloud;
  DateTime? _version;
  bool _pending;
  bool _uploading = false;
  bool get hasPending => _pending;

  final AccountPreferences _prefs;
  static const _key = 'task_group_state';

  bool _canEdit(String? uid) =>
      mounted &&
      _prefs.userId.isNotEmpty &&
      (uid == null || uid == _prefs.userId);

  Future<void> _save({bool edited = false}) async {
    if (edited) {
      final now = DateTime.now().toUtc();
      _version = _version != null && !_version!.isBefore(now)
          ? _version!.add(const Duration(microseconds: 1))
          : now;
      _pending = true;
    }
    try {
      await _prefs.write(
        _key,
        jsonEncode({
          ...state.toJson(),
          '_updated_at': _version?.toIso8601String(),
          '_pending': _pending,
        }),
      );
    } catch (_) {
      // Still attempt a cloud save if local preferences are unavailable.
    }
    if (edited && mounted) unawaited(pushPending());
  }

  Future<void> pushPending() async {
    if (!_canEdit(null) || _uploading || !_pending || _version == null) return;
    _uploading = true;
    try {
      while (mounted && _pending) {
        final version = _version!;
        await _cloud()
            .upsertGroupState(
              userId: _prefs.userId,
              data: state.toJson(),
              updatedAt: version,
            )
            .timeout(const Duration(seconds: 10));
        if (mounted && version == _version) {
          _pending = false;
          await _save();
        }
      }
    } on CloudConflict catch (conflict) {
      final row = conflict.current;
      final data = row['data'];
      if (mounted &&
          row['user_id'] == _prefs.userId &&
          data is Map<String, dynamic>) {
        applyCloudState({...data, '_updated_at': row['updated_at']});
      }
    } on Exception {
      // The pending snapshot survives a restart.
    } finally {
      _uploading = false;
    }
  }

  Future<void> refresh() async {
    if (!_canEdit(null)) return;
    try {
      final data = await _cloud()
          .fetchGroupState(_prefs.userId)
          .timeout(const Duration(seconds: 15));
      if (mounted && data != null) applyCloudState(data);
    } on Exception {
      // Reconnect will retry this pull.
    }
    if (mounted) await pushPending();
  }

  /// Ordering belongs to the same account-specific snapshot as the groups.
  /// Persist locally before the caller releases the drag, even when offline.
  Future<void> setTaskOrder(List<String> ids, {required String userId}) async {
    if (!_canEdit(userId)) return;
    state = state.copyWith(taskOrder: List.unmodifiable(ids));
    await _save(edited: true);
  }

  /// Create an empty group (no tasks assigned yet).
  void createGroup(String groupName, {String? userId}) {
    if (!_canEdit(userId)) return;
    final newOrder = List<String>.from(state.groupOrder);
    if (!newOrder.contains(groupName)) {
      newOrder.add(groupName);
    }
    state = state.copyWith(groupOrder: newOrder);
    _save(edited: userId != null);
  }

  /// Assign a task to a group. Creates the group if it doesn't exist.
  void assignTask(String taskId, String groupName, {String? userId}) {
    if (!_canEdit(userId)) return;
    final newMap = Map<String, String>.from(state.taskToGroup);
    newMap[taskId] = groupName;
    final newOrder = List<String>.from(state.groupOrder);
    if (!newOrder.contains(groupName)) {
      newOrder.add(groupName);
    }
    state = state.copyWith(taskToGroup: newMap, groupOrder: newOrder);
    _save(edited: userId != null);
  }

  /// Remove a task from its group.
  /// If the group becomes empty, it is automatically removed from groupOrder.
  void unassignTask(String taskId, {String? userId, bool deleted = false}) {
    if (!_canEdit(userId)) return;
    final newMap = Map<String, String>.from(state.taskToGroup);
    final oldGroup = newMap.remove(taskId);
    var newOrder = List<String>.from(state.groupOrder);
    // If no tasks remain in the old group, clean up the empty group shell
    if (oldGroup != null && !newMap.values.contains(oldGroup)) {
      newOrder.remove(oldGroup);
    }
    state = state.copyWith(
      taskToGroup: newMap,
      groupOrder: newOrder,
      taskOrder: deleted
          ? state.taskOrder.where((id) => id != taskId).toList()
          : null,
    );
    _save(edited: userId != null);
  }

  /// Bulk assign — used when importing from AI.
  void assignTaskList(
    List<String> taskIds,
    String groupName, {
    String? userId,
  }) {
    if (!_canEdit(userId)) return;
    final newMap = Map<String, String>.from(state.taskToGroup);
    for (final id in taskIds) {
      newMap[id] = groupName;
    }
    final newOrder = List<String>.from(state.groupOrder);
    if (!newOrder.contains(groupName)) {
      newOrder.add(groupName);
    }
    state = state.copyWith(taskToGroup: newMap, groupOrder: newOrder);
    _save(edited: userId != null);
  }

  /// Rename a group. Merges into existing group if newName already exists.
  void renameGroup(String oldName, String newName, {String? userId}) {
    if (!_canEdit(userId)) return;
    if (oldName == newName) return;
    final newMap = <String, String>{};
    for (final entry in state.taskToGroup.entries) {
      newMap[entry.key] = entry.value == oldName ? newName : entry.value;
    }
    var newOrder = state.groupOrder
        .map((g) => g == oldName ? newName : g)
        .toList();
    // Deduplicate if newName already existed elsewhere
    final seen = <String>{};
    newOrder = newOrder.where((g) => seen.add(g)).toList();
    state = state.copyWith(taskToGroup: newMap, groupOrder: newOrder);
    _save(edited: userId != null);
  }

  /// Delete a group (tasks become ungrouped).
  void deleteGroup(String groupName, {String? userId}) {
    if (!_canEdit(userId)) return;
    final newMap = <String, String>{};
    for (final entry in state.taskToGroup.entries) {
      if (entry.value != groupName) {
        newMap[entry.key] = entry.value;
      }
    }
    final newOrder = state.groupOrder.where((g) => g != groupName).toList();
    state = state.copyWith(taskToGroup: newMap, groupOrder: newOrder);
    _save(edited: userId != null);
  }

  /// Remove deleted task IDs from the mapping.
  void cleanupTaskIds(List<String> existingIds, {String? userId}) {
    if (!_canEdit(userId)) return;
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
    final order = state.taskOrder.where(existingSet.contains).toList();
    if (changed || order.length != state.taskOrder.length) {
      state = state.copyWith(taskToGroup: newMap, taskOrder: order);
      _save(edited: userId != null);
    }
  }

  /// The group blob is a single versioned snapshot. An assignment can arrive
  /// before the corresponding task, so retain its ID until tasks catch up.
  void applyCloudState(Map<String, dynamic> data) {
    if (!_canEdit(null)) return;
    final version = DateTime.tryParse(
      data['_updated_at']?.toString() ?? '',
    )?.toUtc();
    if (_version != null && (version == null || version.isBefore(_version!))) {
      return;
    }
    if (version != null && _version == version && !_pending) return;
    final remote = TaskGroupState.fromJson(data);
    if (_version == null) {
      // Preserve unversioned local groups from upgrades on the first pull.
      state = TaskGroupState(
        taskToGroup: {...state.taskToGroup, ...remote.taskToGroup},
        groupOrder: {...remote.groupOrder, ...state.groupOrder}.toList(),
        taskOrder: {...remote.taskOrder, ...state.taskOrder}.toList(),
      );
    } else {
      state = remote;
    }
    _version = version;
    _pending = false;
    _save();
  }
}

class TaskGroupState {
  final Map<String, String> taskToGroup; // taskId → groupName
  final List<String> groupOrder;
  final List<String> taskOrder;

  const TaskGroupState({
    this.taskToGroup = const {},
    this.groupOrder = const [],
    this.taskOrder = const [],
  });

  TaskGroupState copyWith({
    Map<String, String>? taskToGroup,
    List<String>? groupOrder,
    List<String>? taskOrder,
  }) {
    return TaskGroupState(
      taskToGroup: taskToGroup ?? this.taskToGroup,
      groupOrder: groupOrder ?? this.groupOrder,
      taskOrder: taskOrder ?? this.taskOrder,
    );
  }

  Map<String, dynamic> toJson() => {
    'taskToGroup': taskToGroup,
    'groupOrder': groupOrder,
    if (taskOrder.isNotEmpty) 'taskOrder': taskOrder,
  };

  factory TaskGroupState.fromJson(Map<String, dynamic> json) {
    return TaskGroupState(
      taskOrder: json['taskOrder'] is List
          ? (json['taskOrder'] as List).whereType<String>().toSet().toList()
          : const [],
      taskToGroup:
          (json['taskToGroup'] as Map<String, dynamic>?)?.map(
            (k, v) => MapEntry(k.toString(), v.toString()),
          ) ??
          {},
      groupOrder:
          (json['groupOrder'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
    );
  }
}

final taskGroupProvider =
    StateNotifierProvider<TaskGroupNotifier, TaskGroupState>((ref) {
      final uid = ref.watch(currentUserIdProvider);
      final store = ref.watch(sharedPreferencesProvider);
      final prefs = AccountPreferences(store, uid);
      final saved = prefs.read(TaskGroupNotifier._key);
      var initial = const TaskGroupState();
      DateTime? version;
      var pending = false;
      if (uid.isNotEmpty) {
        final raw = saved ?? store.getString(TaskGroupNotifier._key);
        if (raw != null) {
          try {
            final data = jsonDecode(raw) as Map<String, dynamic>;
            final parsed = TaskGroupState.fromJson(data);
            if (saved != null) {
              initial = parsed;
              version = DateTime.tryParse(
                data['_updated_at']?.toString() ?? '',
              )?.toUtc();
              pending = version != null && data['_pending'] == true;
            } else {
              // Only a task with a matching local owner can identify a legacy
              // group. Leave empty groups and the original shared blob untouched.
              final db = ref.read(isarServiceProvider);
              if (db.isInitialized) {
                final ids = db.isar.taskCollections
                    .where()
                    .userIdEqualTo(uid)
                    .filter()
                    .deletedAtIsNull()
                    .findAllSync()
                    .map((t) => t.taskId)
                    .toSet();
                final owned = Map.of(parsed.taskToGroup)
                  ..removeWhere((id, _) => !ids.contains(id));
                initial = TaskGroupState(
                  taskToGroup: owned,
                  groupOrder: {
                    ...parsed.groupOrder.where(owned.containsValue),
                    ...owned.values,
                  }.toList(),
                );
                prefs.write(
                  TaskGroupNotifier._key,
                  jsonEncode(initial.toJson()),
                );
              }
            }
          } on FormatException {
            // Preserve unreadable legacy data.
          } on TypeError {
            // An older schema may not have a compatible map.
          }
        }
      }
      return TaskGroupNotifier(
        prefs,
        initial,
        () => ref.read(cloudDataServiceProvider),
        version,
        pending,
      );
    });
