import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:focus_lighthouse/core/domain/entities/focus_session_entity.dart';
import 'package:focus_lighthouse/core/services/diagnostics.dart';
import 'package:focus_lighthouse/core/storage/account_preferences.dart';
import 'package:focus_lighthouse/features/task/domain/entities/task_entity.dart';
import 'package:focus_lighthouse/features/task/domain/usecases/task_use_case.dart';

import 'group_flow_provider.dart';

/// Local only. Keep IDs in order and resolve them against live, owned tasks on
/// reopen. Titles, descriptions and a device's current run are never synced.
class GroupRunCheckpoint {
  const GroupRunCheckpoint(this._prefs);
  final AccountPreferences _prefs;
  static const _key = 'group_run_v1';
  String get owner => _prefs.userId;

  Future<void> clear() => _prefs.remove(_key);

  Future<void> save(GroupFlowState flow, {String? sessionId}) {
    final inBreak = flow.phase == FlowState.break_;
    return _prefs.write(
      _key,
      jsonEncode({
        'group': flow.groupName,
        'ids': flow.tasks.map((task) => task.id).toList(),
        'current': flow.currentTask?.id,
        if (!inBreak) 'session': sessionId,
        if (inBreak) ...{
          'breakMinutes': flow.breakDurationMinutes,
          'seconds': flow.breakRemainingSeconds,
          'paused': flow.isPaused,
          'captured': clock.now().millisecondsSinceEpoch,
        },
      }),
    );
  }

  /// Resolve the queue before the active timer is sampled. Slow database
  /// reads must count as elapsed focus time, even if the deadline passes.
  Future<SavedGroupRun?> load(TaskUseCase Function() tasks) async {
    try {
      final raw = _prefs.read(_key);
      if (raw == null) return null;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final name = data['group'] as String;
      final ids = (data['ids'] as List).cast<String>().toSet();
      final current = data['current'] as String;
      if (name.isEmpty || !ids.contains(current)) return null;
      final live = await tasks().getTasks(userId: owner);
      final owned = {
        for (final task in live)
          if (task.userId == owner) task.id: task,
      };
      final queue = List<TaskEntity>.unmodifiable([
        for (final id in ids)
          if (owned[id] != null) owned[id]!,
      ]);
      final index = queue.indexWhere((task) => task.id == current);
      if (index < 0) return null;
      final group = GroupFlowState(
        groupName: name,
        tasks: queue,
        currentIndex: index,
        flowState: FlowState.focus,
      );
      return SavedGroupRun._(owner, data, group);
    } catch (error) {
      // Group metadata is optional. A valid single-task timer must still load.
      reportFailure('Load task group', error);
      return null;
    }
  }
}

class SavedGroupRun {
  const SavedGroupRun._(this._owner, this._data, this._group);
  final String _owner;
  final Map<String, dynamic> _data;
  final GroupFlowState _group;

  /// Resolve the phase against the latest checkpoint and wall clock, after
  /// any pending focus completion has been committed.
  GroupFlowState? restore(FocusSessionEntity? session) {
    final group = _group;
    final data = _data;
    try {
      if (session != null) {
        if (session.id != data['session'] ||
            session.userId != _owner ||
            session.taskId != group.currentTask?.id ||
            !session.isFocusSession) {
          return null;
        }
      } else if (!data.containsKey('breakMinutes')) {
        return null;
      }
      if (session != null && session.isActive) {
        return session.timerStatus == TimerStatus.paused
            ? group.copyWith(flowState: FlowState.paused)
            : group;
      }
      if (group.isLastTask) return null;
      // A focus that expired while offline has already consumed part of the
      // break. Never credit or silently start the next task while the app is away.
      final minutes = session == null
          ? data['breakMinutes'] as int
          : GroupFlowNotifier.breakForFocus(session.durationMinutes);
      if (![5, 10, 15].contains(minutes)) return null;
      final seconds = session == null ? data['seconds'] as int : minutes * 60;
      if (seconds < 0 || seconds > minutes * 60) return null;
      final paused = session == null && data['paused'] == true;
      final captured =
          session?.completedAt ??
          DateTime.fromMillisecondsSinceEpoch(data['captured'] as int);
      final elapsed = paused ? 0 : clock.now().difference(captured).inSeconds;
      final left = (seconds - elapsed).clamp(0, seconds);
      final rest = group.copyWith(
        flowState: FlowState.break_,
        breakDurationMinutes: minutes,
        breakRemainingSeconds: left,
      );
      return paused || left == 0
          ? rest.copyWith(flowState: FlowState.paused)
          : rest;
    } catch (error) {
      reportFailure('Restore task group', error);
      return null;
    }
  }
}
