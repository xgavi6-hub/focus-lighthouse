import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';
import 'package:focus_lighthouse/features/task/domain/entities/task_entity.dart';

enum FlowState { idle, focus, break_, paused, completed }

class GroupFlowState {
  final FlowState flowState;
  final FlowState? pausedFrom;
  final String? groupName;
  final List<TaskEntity> tasks;
  final int currentIndex;
  final int breakDurationMinutes;
  final int breakRemainingSeconds;

  const GroupFlowState({
    this.flowState = FlowState.idle,
    this.pausedFrom,
    this.groupName,
    this.tasks = const [],
    this.currentIndex = 0,
    this.breakDurationMinutes = 5,
    this.breakRemainingSeconds = 0,
  });

  GroupFlowState copyWith({
    FlowState? flowState,
    String? groupName,
    List<TaskEntity>? tasks,
    int? currentIndex,
    int? breakDurationMinutes,
    int? breakRemainingSeconds,
  }) {
    final next = flowState ?? this.flowState;
    return GroupFlowState(
      flowState: next,
      pausedFrom: next == FlowState.paused ? phase : null,
      groupName: groupName ?? this.groupName,
      tasks: tasks ?? this.tasks,
      currentIndex: currentIndex ?? this.currentIndex,
      breakDurationMinutes: breakDurationMinutes ?? this.breakDurationMinutes,
      breakRemainingSeconds:
          breakRemainingSeconds ?? this.breakRemainingSeconds,
    );
  }

  TaskEntity? get currentTask =>
      currentIndex < tasks.length ? tasks[currentIndex] : null;

  bool get isPaused => flowState == FlowState.paused;
  FlowState get phase => pausedFrom ?? flowState;
  bool get isActive => phase == FlowState.focus || phase == FlowState.break_;
  bool get isLastTask => currentIndex >= tasks.length - 1;
}

class GroupFlowNotifier extends StateNotifier<GroupFlowState> {
  GroupFlowNotifier() : super(const GroupFlowState());

  Timer? _resetTimer;

  void restore(GroupFlowState saved) {
    if (state.isActive || !saved.isActive || saved.currentTask == null) return;
    _resetTimer?.cancel();
    state = saved;
  }

  void startGroupFlow(String groupName, List<TaskEntity> tasks) {
    if (tasks.isEmpty || state.isActive) return;
    _resetTimer?.cancel();
    state = GroupFlowState(
      flowState: FlowState.focus,
      groupName: groupName,
      tasks: List.unmodifiable(tasks),
    );
  }

  static int breakForFocus(int focusMinutes) {
    if (focusMinutes <= 30) return 5;
    if (focusMinutes <= 60) return 10;
    return 15;
  }

  void _complete() {
    _resetTimer = Timer(const Duration(seconds: 3), reset);
    state = state.copyWith(flowState: FlowState.completed);
  }

  void onFocusCompleted(int focusMinutes) {
    if (state.flowState != FlowState.focus) return;
    if (state.isLastTask) {
      _complete();
    } else {
      final minutes = breakForFocus(focusMinutes);
      state = state.copyWith(
        flowState: FlowState.break_,
        breakDurationMinutes: minutes,
        breakRemainingSeconds: minutes * 60,
      );
    }
  }

  void onBreakTick(int remaining) {
    if (state.flowState != FlowState.break_ ||
        remaining < 0 ||
        remaining >= state.breakRemainingSeconds) {
      return;
    }
    if (remaining == 0) {
      onBreakCompleted();
    } else {
      state = state.copyWith(breakRemainingSeconds: remaining);
    }
  }

  void onBreakCompleted() {
    if (state.flowState != FlowState.break_) return;
    if (state.isLastTask) {
      _complete();
    } else {
      state = state.copyWith(
        flowState: FlowState.focus,
        currentIndex: state.currentIndex + 1,
        breakRemainingSeconds: 0,
      );
    }
  }

  void pause() {
    if (!state.isActive || state.isPaused) return;
    state = state.copyWith(flowState: FlowState.paused);
  }

  void resume() {
    if (!state.isPaused || state.pausedFrom == null) return;
    state = state.copyWith(flowState: state.pausedFrom);
    if (state.flowState == FlowState.break_ &&
        state.breakRemainingSeconds == 0) {
      onBreakCompleted();
    }
  }

  void cancel() => reset();

  void reset() {
    _resetTimer?.cancel();
    state = const GroupFlowState();
  }

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }
}

final groupFlowProvider =
    StateNotifierProvider<GroupFlowNotifier, GroupFlowState>((ref) {
      ref.watch(currentUserIdProvider);
      return GroupFlowNotifier();
    });
