import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/features/task/domain/entities/task_entity.dart';

enum FlowState { idle, focus, break_, paused, completed }

class GroupFlowState {
  final FlowState flowState;
  final String? groupName;
  final List<TaskEntity> tasks;
  final int currentIndex;
  final int breakDurationMinutes;

  const GroupFlowState({
    this.flowState = FlowState.idle,
    this.groupName,
    this.tasks = const [],
    this.currentIndex = 0,
    this.breakDurationMinutes = 5,
  });

  GroupFlowState copyWith({
    FlowState? flowState,
    String? groupName,
    List<TaskEntity>? tasks,
    int? currentIndex,
    int? breakDurationMinutes,
  }) {
    return GroupFlowState(
      flowState: flowState ?? this.flowState,
      groupName: groupName ?? this.groupName,
      tasks: tasks ?? this.tasks,
      currentIndex: currentIndex ?? this.currentIndex,
      breakDurationMinutes: breakDurationMinutes ?? this.breakDurationMinutes,
    );
  }

  TaskEntity? get currentTask =>
      currentIndex < tasks.length ? tasks[currentIndex] : null;

  bool get isActive => flowState == FlowState.focus || flowState == FlowState.break_;
  bool get isLastTask => currentIndex >= tasks.length - 1;
}

class GroupFlowNotifier extends StateNotifier<GroupFlowState> {
  GroupFlowNotifier() : super(const GroupFlowState());

  void startGroupFlow(String groupName, List<TaskEntity> tasks) {
    if (tasks.isEmpty) return;
    state = GroupFlowState(
      flowState: FlowState.focus,
      groupName: groupName,
      tasks: tasks,
      currentIndex: 0,
    );
  }

  /// Compute break duration based on focus minutes.
  static int breakForFocus(int focusMinutes) {
    if (focusMinutes <= 30) return 5;
    if (focusMinutes <= 60) return 10;
    return 15;
  }

  void onFocusCompleted(int focusMinutes) {
    // ignore: avoid_print
    print('[GROUP FLOW] onFocusCompleted focusMinutes=$focusMinutes '
        'flowState=${state.flowState} currentIndex=${state.currentIndex} '
        'taskCount=${state.tasks.length} isLastTask=${state.isLastTask}');
    if (state.flowState != FlowState.focus) return;
    if (state.isLastTask) {
      // Last task done — no break, straight to completed
      state = state.copyWith(flowState: FlowState.completed);
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) reset();
      });
    } else {
      final breakMins = breakForFocus(focusMinutes);
      state = state.copyWith(
        flowState: FlowState.break_,
        breakDurationMinutes: breakMins,
      );
    }
  }

  void onBreakCompleted() {
    if (state.flowState != FlowState.break_) return;
    if (state.isLastTask) {
      state = state.copyWith(flowState: FlowState.completed);
      // Auto-reset after a moment
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) reset();
      });
    } else {
      state = state.copyWith(
        flowState: FlowState.focus,
        currentIndex: state.currentIndex + 1,
      );
    }
  }

  void pause() {
    if (state.flowState == FlowState.focus || state.flowState == FlowState.break_) {
      state = state.copyWith(flowState: FlowState.paused);
    }
  }

  void resume() {
    if (state.flowState == FlowState.paused) {
      state = state.copyWith(flowState: state.flowState); // revert to previous
    }
  }

  void cancel() {
    state = state.copyWith(flowState: FlowState.idle);
  }

  void reset() {
    state = const GroupFlowState();
  }
}

final groupFlowProvider =
    StateNotifierProvider<GroupFlowNotifier, GroupFlowState>((ref) {
  return GroupFlowNotifier();
});
