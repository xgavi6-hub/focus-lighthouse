import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/domain/entities/timer_status.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/features/focus/presentation/pages/focus_page.dart';
import 'package:focus_lighthouse/features/task/domain/entities/task_entity.dart';
import 'package:focus_lighthouse/features/focus/presentation/providers/focus_provider.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/group_flow_provider.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/task_group_provider.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/task_provider.dart';
import 'package:focus_lighthouse/features/task/presentation/widgets/task_card.dart';
import 'package:focus_lighthouse/features/task/presentation/widgets/task_schedule_fields.dart';
import 'package:focus_lighthouse/features/task/presentation/widgets/task_timer_sheet.dart';
import 'package:focus_lighthouse/core/services/cloud/account_sync_provider.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';
import 'package:focus_lighthouse/shared/widgets/app_empty_widget.dart';
import 'package:focus_lighthouse/shared/widgets/app_background.dart';
import 'package:focus_lighthouse/shared/widgets/app_error_widget.dart';
import 'package:focus_lighthouse/shared/widgets/app_loading_widget.dart';

class TaskPage extends ConsumerStatefulWidget {
  final VoidCallback? onNavigateToSettings;
  final VoidCallback? onNavigateToAi;

  const TaskPage({super.key, this.onNavigateToSettings, this.onNavigateToAi});

  @override
  ConsumerState<TaskPage> createState() => _TaskPageState();
}

class _TaskPageState extends ConsumerState<TaskPage> {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  TaskPriority _selectedPriority = TaskPriority.medium;
  int? _estimatedDurationMinutes;

  final Set<String> _collapsedGroups = {};

  /// Local copy of tasks for drag-responsive UI.
  List<TaskEntity> _localTasks = [];
  bool _isReordering = false;
  DateTime? _lastReorderAt;

  Future<void> _refreshTasks() async {
    final account = ref.read(accountSessionProvider);
    if (!account.active) return;
    final sync = ref.read(cloudSyncServiceProvider);
    final groups = ref.read(taskGroupProvider.notifier);
    await Future.wait([sync.pullAll(account.userId), groups.refresh()]);
    if (!mounted || !account.active) return;
    ref.invalidate(taskProvider);
    await ref.read(taskProvider.future);
  }

  bool _canStartTimer(AppLocalizations loc) {
    if (!ref.read(groupFlowProvider).isActive &&
        ref.read(focusProvider).asData?.value.timerStatus == TimerStatus.idle) {
      return true;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(loc.finishCurrentTimer)));
    return false;
  }

  Future<void> _onTaskTap(BuildContext context, TaskEntity task) async {
    final loc = ref.read(appLocalizationsProvider);
    final account = ref.read(accountSessionProvider);
    if (!account.active ||
        task.userId != account.userId ||
        !_canStartTimer(loc)) {
      return;
    }
    final navigator = Navigator.of(context);
    final action = await showTaskTimerSheet(context, task: task, loc: loc);
    if (action == null || action == TaskTimerAction.cancel) return;
    if (!mounted || !account.active || !_canStartTimer(loc)) return;

    final multiFocus = action == TaskTimerAction.multiFocus;
    final isFocus = action == TaskTimerAction.focus || multiFocus;
    // A multi-round task's estimate is its total, not one round's duration.
    final duration = multiFocus ? null : task.timerMinutes;

    navigator.push(
      MaterialPageRoute(
        builder: (routeContext) => FocusPage(
          initialDurationMinutes: duration,
          taskId: task.id,
          isFocusSession: isFocus,
          keepTaskOpen: multiFocus,
          onSessionEnded: () {
            if (!routeContext.mounted) return;
            final route = ModalRoute.of(routeContext);
            if (route != null && route.isActive) navigator.removeRoute(route);
          },
        ),
      ),
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _showAddTaskDialog({String? groupName}) async {
    final loc = ref.read(appLocalizationsProvider);
    _titleController.clear();
    _descriptionController.clear();
    _selectedPriority = TaskPriority.medium;
    _estimatedDurationMinutes = null;
    var durationValid = true;
    String? dueDate;
    var repeatIntervalDays = 0;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(groupName != null ? '${loc.addTaskToGroup} "$groupName"' : loc.addTask),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _titleController,
                      decoration: InputDecoration(
                        labelText: loc.title,
                        hintText: loc.titleHint,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _descriptionController,
                      decoration: InputDecoration(
                        labelText: loc.description,
                        hintText: loc.descriptionHint,
                      ),
                      maxLines: 3,
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<TaskPriority>(
                      initialValue: _selectedPriority,
                      decoration: InputDecoration(labelText: loc.priority),
                      items: [
                        DropdownMenuItem(value: TaskPriority.low, child: Text(loc.low)),
                        DropdownMenuItem(value: TaskPriority.medium, child: Text(loc.medium)),
                        DropdownMenuItem(value: TaskPriority.high, child: Text(loc.high)),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => _selectedPriority = value);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      decoration: InputDecoration(
                        labelText: loc.estimatedDuration,
                        hintText: loc.durationHint,
                        errorText: durationValid ? null : loc.minutesRangeHint,
                      ),
                      keyboardType: TextInputType.number,
                      onChanged: (value) {
                        setDialogState(() {
                          durationValid = TaskEntity.validEstimateInput(value);
                          _estimatedDurationMinutes = int.tryParse(value.trim(), radix: 10);
                        });
                      },
                      onSubmitted: (_) {
                        if (!durationValid) return;
                        FocusManager.instance.primaryFocus?.unfocus();
                        Navigator.of(context).pop(true);
                      },
                    ),
                    TaskScheduleFields(
                      dueDate: dueDate,
                      repeatIntervalDays: repeatIntervalDays,
                      loc: loc,
                      onChanged: (date, interval) => setDialogState(() {
                        dueDate = date;
                        repeatIntervalDays = interval;
                      }),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    FocusManager.instance.primaryFocus?.unfocus();
                    Navigator.of(context).pop(false);
                  },
                  child: Text(loc.cancel),
                ),
                FilledButton(
                  onPressed: !durationValid ? null : () {
                    FocusManager.instance.primaryFocus?.unfocus();
                    Navigator.of(context).pop(true);
                  },
                  child: Text(loc.addTask),
                ),
              ],
            );
          },
        );
      },
    );

    if (!mounted) return;
    if (confirmed == true && _titleController.text.trim().isNotEmpty) {
      final notifier = ref.read(taskProvider.notifier);
      await notifier.addTask(
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        priority: _selectedPriority,
        estimatedDurationMinutes: _estimatedDurationMinutes,
        groupName: groupName,
        dueDate: dueDate,
        repeatIntervalDays: repeatIntervalDays,
      );
    }
  }

  Future<void> _showCreateGroupDialog() async {
    final loc = ref.read(appLocalizationsProvider);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => _DisposableDialog(
        builder: (controller) => AlertDialog(
          title: Text(loc.newGroup),
          content: TextField(
            controller: controller,
            decoration: InputDecoration(hintText: loc.groupName),
            onSubmitted: (_) {
              FocusManager.instance.primaryFocus?.unfocus();
              Navigator.pop(ctx, controller.text.trim());
            },
          ),
          actions: [
            TextButton(onPressed: () {
              FocusManager.instance.primaryFocus?.unfocus();
              Navigator.pop(ctx);
            }, child: Text(loc.cancel)),
            FilledButton(
              onPressed: () {
                FocusManager.instance.primaryFocus?.unfocus();
                Navigator.pop(ctx, controller.text.trim());
              },
              child: Text(loc.create),
            ),
          ],
        ),
      ),
    );
    if (name != null && name.isNotEmpty && mounted) {
      ref.read(taskGroupProvider.notifier).createGroup(name,
        userId: ref.read(currentUserIdProvider));
    }
  }

  Future<String?> _showGroupContextMenu(BuildContext context, String groupName) async {
    final loc = ref.read(appLocalizationsProvider);
    return showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.add),
              title: Text('${loc.addTaskToGroupTitle} "$groupName"'),
              onTap: () => Navigator.pop(ctx, 'add_task'),
            ),
            ListTile(
              leading: const Icon(Icons.edit),
              title: Text(loc.rename),
              onTap: () => Navigator.pop(ctx, 'rename'),
            ),
            ListTile(
              leading: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
              title: Text(loc.delete, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              onTap: () => Navigator.pop(ctx, 'delete'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEditTaskDialog(TaskEntity task) async {
    final loc = ref.read(appLocalizationsProvider);
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _EditTaskPage(
          task: task,
          loc: loc,
        ),
      ),
    );
    if (result == true && mounted) {
      ref.invalidate(taskProvider);
    }
  }

  Future<void> _showMoveToGroupSheet(String taskId) async {
    final loc = ref.read(appLocalizationsProvider);
    final groupNames = ref.read(taskGroupProvider).groupOrder;
    final result = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(loc.moveToGroup, style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
            if (groupNames.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(loc.noGroupsYet, style: const TextStyle(color: Colors.grey)),
              ),
            ...groupNames.map((name) => ListTile(
                  leading: const Icon(Icons.folder_outlined),
                  title: Text(name),
                  onTap: () => Navigator.pop(ctx, name),
                )),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.block, color: Colors.grey),
              title: Text(loc.removeFromGroup),
              onTap: () => Navigator.pop(ctx, '__remove__'),
            ),
          ],
        ),
      ),
    );
    if (result == null || !mounted) return;
    if (result == '__remove__') {
      ref.read(taskGroupProvider.notifier).unassignTask(taskId,
        userId: ref.read(currentUserIdProvider));
    } else {
      ref.read(taskGroupProvider.notifier).assignTask(taskId, result,
        userId: ref.read(currentUserIdProvider));
    }
  }

  Widget _buildReorderableTaskList(List<TaskEntity> groupTasks, String keySuffix) {
    return ReorderableListView(
      key: ValueKey('reorder_$keySuffix'),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      proxyDecorator: (child, index, animation) => child,
      onReorderItem: (oldIndex, newIndex) async {
        // 1) Reorder within this group
        final reordered = List<TaskEntity>.from(groupTasks);
        final moved = reordered.removeAt(oldIndex);
        reordered.insert(newIndex, moved);

        // 2) Rebuild _localTasks: keep non-group tasks in place, splice in reordered
        final groupIds = groupTasks.map((t) => t.id).toSet();
        final newLocal = <TaskEntity>[];
        for (final task in _localTasks) {
          if (!groupIds.contains(task.id)) newLocal.add(task);
        }
        final firstGroupPos = _localTasks.indexWhere((t) => groupIds.contains(t.id));
        newLocal.insertAll(firstGroupPos < 0 ? 0 : firstGroupPos, reordered);

        // 3) Enter freeze window — block provider rebuilds from UI
        _isReordering = true;
        final reorderTime = _lastReorderAt = DateTime.now();
        _localTasks = newLocal;
        setState(() {});

        await ref.read(taskProvider.notifier).reorderTasks(_localTasks.map((t) => t.id).toList());

        // 4) Keep freeze active 800ms to absorb async Realtime events
        Future.delayed(const Duration(milliseconds: 800), () {
          if (!mounted || _lastReorderAt != reorderTime) return;
          _isReordering = false;
          // A remote delete or edit may have arrived during the drag.
          ref.invalidate(taskProvider);
        });
      },
      children: [
        for (final task in groupTasks)
          Padding(
            key: ValueKey(task.id),
            padding: const EdgeInsets.only(bottom: 8),
            child: TaskCard(
              task: task,
              onTap: () => _onTaskTap(context, task),
              onToggle: () => ref.read(taskProvider.notifier).updateCompletion(id: task.id),
              onDelete: () => ref.read(taskProvider.notifier).removeTask(id: task.id),
              onMoveToGroup: () => _showMoveToGroupSheet(task.id),
              onEdit: () => _showEditTaskDialog(task),
            ),
          ),
      ],
    );
  }

  Future<void> _handleGroupAction(String action, String groupName) async {
    final loc = ref.read(appLocalizationsProvider);
    switch (action) {
      case 'add_task':
        _showAddTaskDialog(groupName: groupName);
      case 'rename':
        final newName = await showDialog<String>(
          context: context,
          builder: (c) => _DisposableDialog(
            builder: (controller) {
              controller.text = groupName;
              return AlertDialog(
                title: Text(loc.rename),
                content: TextField(controller: controller),
                actions: [
                  TextButton(onPressed: () {
                    FocusManager.instance.primaryFocus?.unfocus();
                    Navigator.pop(c);
                  }, child: Text(loc.cancel)),
                  FilledButton(
                    onPressed: () {
                      FocusManager.instance.primaryFocus?.unfocus();
                      Navigator.pop(c, controller.text.trim());
                    },
                    child: Text(loc.rename),
                  ),
                ],
              );
            },
          ),
        );
        if (newName != null && newName.isNotEmpty && mounted) {
          ref.read(taskGroupProvider.notifier).renameGroup(groupName, newName,
            userId: ref.read(currentUserIdProvider));
        }
      case 'delete':
        final account = ref.read(accountSessionProvider);
        final tasks = ref.read(taskProvider).asData?.value ?? [];
        final gs = ref.read(taskGroupProvider);
        for (final task in tasks) {
          if (gs.taskToGroup[task.id] == groupName) {
            await ref.read(taskProvider.notifier).removeTask(id: task.id);
            if (!mounted || !account.active) return;
          }
        }
        ref.read(taskGroupProvider.notifier).deleteGroup(groupName,
          userId: ref.read(currentUserIdProvider));
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = ref.watch(appLocalizationsProvider);
    final asyncTasks = ref.watch(taskProvider);
    final groupState = ref.watch(taskGroupProvider);
    ref.watch(groupFlowProvider.select((flow) => (flow.groupName, flow.flowState)));

    // Listener: detect remote reorder vs local field change.
    // Suppressed during freeze window to avoid ReorderableListView reconcile.
    ref.listen(taskProvider, (_, next) {
      next.whenData((tasks) {
        final recentlyReordered = _lastReorderAt != null &&
            DateTime.now().difference(_lastReorderAt!) < const Duration(milliseconds: 800);
        if (_isReordering || recentlyReordered) return;

        final providerIds = tasks.map((t) => t.id).join(',');
        final localIds = _localTasks.map((t) => t.id).join(',');
        final idToTask = <String, TaskEntity>{};
        for (final t in tasks) { idToTask[t.id] = t; }

        if (providerIds != localIds) {
          _localTasks = List.from(tasks);
        } else {
          final newLocal = <TaskEntity>[];
          for (final old in _localTasks) {
            final fresh = idToTask.remove(old.id);
            if (fresh != null) newLocal.add(fresh);
          }
          for (final t in tasks) {
            if (idToTask.containsKey(t.id)) newLocal.add(t);
          }
          _localTasks = newLocal;
        }
        setState(() {});
      });
    });

    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          leading: IconButton(
            icon: const Icon(Icons.add),
            tooltip: loc.addTask,
            onPressed: () => _showAddTaskDialog(),
        ),
        title: Text(loc.appName),
        actions: [
          if (!Platform.isAndroid)
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: loc.refresh,
              onPressed: _refreshTasks,
            ),
          if (widget.onNavigateToAi != null)
            IconButton(
              icon: const Icon(Icons.auto_awesome),
              tooltip: loc.aiPlanning,
              onPressed: widget.onNavigateToAi,
            ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: loc.settings,
            onPressed: widget.onNavigateToSettings,
          ),
        ],
      ),
      body: asyncTasks.when(
        loading: () => const AppLoadingWidget(),
        error: (error, _) => AppErrorWidget(
          error: error,
          onRetry: () => ref.invalidate(taskProvider),
          loc: loc,
        ),
        data: (tasks) {
          // Only init on first load — never overwrite _localTasks from provider.
          // Listener handles field refreshes when outside freeze window.
          if (_localTasks.isEmpty) {
            _localTasks = List.from(tasks);
          }

          if (_localTasks.isEmpty) {
            return AppEmptyWidget(
              icon: Icons.task_alt,
              title: loc.noTasksYet,
              subtitle: loc.tapToCreateFirstTask,
            );
          }

          // Build grouped view from local list (drag-responsive)
          final grouped = _buildGroupedList(_localTasks, groupState, loc);
          return RefreshIndicator(
            onRefresh: _refreshTasks,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              children: [
                // Create group button at top
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.create_new_folder, size: 18),
                    label: Text(loc.newGroup),
                    onPressed: _showCreateGroupDialog,
                  ),
                ),
                ...grouped,
              ],
            ),
          );
        },
      ),
      ),
    );
  }

  List<Widget> _buildGroupedList(List<TaskEntity> tasks, TaskGroupState groupState, AppLocalizations loc) {
    final widgets = <Widget>[];
    final assigned = <String>{};

    final timerIdle = ref.watch(focusProvider.select(
      (value) => value.asData?.value.timerStatus == TimerStatus.idle,
    ));

    // Groups in order
    for (final groupName in groupState.groupOrder) {
      final groupTasks = tasks.where((t) => groupState.taskToGroup[t.id] == groupName).toList();
      assigned.addAll(groupTasks.map((t) => t.id));
      // Historical repeat occurrences remain inspectable, but starting a
      // group must execute today's successor instead of every completed
      // occurrence in its history. Preserve the old behavior for ordinary tasks.
      final runnableGroupTasks = groupTasks.where((t) => t.runnableInGroup).toList();

      final isCollapsed = _collapsedGroups.contains(groupName);
      final flow = ref.read(groupFlowProvider);
      final flowActive = flow.isActive && flow.groupName == groupName;
      widgets.add(_GroupHeader(
        name: groupName,
        count: groupTasks.length,
        isCollapsed: isCollapsed,
        isFlowActive: flowActive,
        isPaused: flow.isPaused,
        pauseTooltip: flow.isPaused ? loc.resume : loc.pause,
        onPauseOrResume: flowActive ? () {
          final notifier = ref.read(groupFlowProvider.notifier);
          if (ref.read(groupFlowProvider).isPaused) {
            notifier.resume();
          } else {
            notifier.pause();
          }
        } : null,
        startGroupFlowTooltip: loc.startGroupFlow,
        onTap: () => setState(() {
          if (isCollapsed) {
            _collapsedGroups.remove(groupName);
          } else {
            _collapsedGroups.add(groupName);
          }
        }),
        onLongPress: () async {
          final result = await _showGroupContextMenu(context, groupName);
          if (result != null && context.mounted) {
            _handleGroupAction(result, groupName);
          }
        },
        onPlay: runnableGroupTasks.isNotEmpty && !flow.isActive && timerIdle ? () {
          if (!_canStartTimer(loc)) return;
          ref.read(groupFlowProvider.notifier).startGroupFlow(groupName, runnableGroupTasks);
          final firstTask = runnableGroupTasks.first;
          ref.read(focusProvider.notifier).startSession(
            taskId: firstTask.id,
            durationMinutes: firstTask.timerMinutes,
            isFocusSession: true,
          );
        } : null,
        onStop: flowActive ? () {
          ref.read(groupFlowProvider.notifier).cancel();
          ref.read(focusProvider.notifier).resetSession();
        } : null,
      ));

      if (!isCollapsed) {
        widgets.add(_buildReorderableTaskList(groupTasks, groupName));
      }
    }

    // Ungrouped tasks
    final ungroupedTasks = tasks.where((t) => !assigned.contains(t.id)).toList();
    if (ungroupedTasks.isNotEmpty) {
      final isCollapsed = _collapsedGroups.contains('__ungrouped__');
      widgets.add(_GroupHeader(
        name: loc.uncategorized,
        count: ungroupedTasks.length,
        isCollapsed: isCollapsed,
        startGroupFlowTooltip: loc.startGroupFlow,
        onTap: () => setState(() {
          if (isCollapsed) {
            _collapsedGroups.remove('__ungrouped__');
          } else {
            _collapsedGroups.add('__ungrouped__');
          }
        }),
        onLongPress: null,
      ));

      if (!isCollapsed) {
        widgets.add(_buildReorderableTaskList(ungroupedTasks, '__ungrouped__'));
      }
    }

    if (widgets.isEmpty) {
      widgets.add(Padding(
        padding: const EdgeInsets.only(top: 32),
        child: Center(child: Text(loc.tasksWillAppearHere, style: const TextStyle(color: Colors.grey))),
      ));
    }

    return widgets;
  }

}

/// Wraps a dialog that needs a TextEditingController, managing its lifecycle
/// so the controller is created and destroyed with the dialog's own widget tree.
class _EditTaskPage extends ConsumerStatefulWidget {
  final TaskEntity task;
  final AppLocalizations loc;
  const _EditTaskPage({required this.task, required this.loc});

  @override
  ConsumerState<_EditTaskPage> createState() => _EditTaskPageState();
}

class _EditTaskPageState extends ConsumerState<_EditTaskPage> {
  late final _titleC = TextEditingController(text: widget.task.title);
  late final _descC = TextEditingController(text: widget.task.description);
  late var _priority = widget.task.priority;
  late String? _dueDate = widget.task.dueDate;
  late int _repeatIntervalDays = widget.task.repeatIntervalDays;
  late final _durC = TextEditingController(
    text: widget.task.estimatedDurationMinutes?.toString() ?? '',
  );

  @override
  void dispose() {
    _titleC.dispose();
    _descC.dispose();
    _durC.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _titleC.text.trim();
    if (title.isEmpty || !TaskEntity.validEstimateInput(_durC.text)) return;
    final duration = int.tryParse(_durC.text.trim(), radix: 10);
    await ref.read(taskProvider.notifier).updateTask(
      task: widget.task.copyWith(
        title: title,
        description: _descC.text.trim(),
        priority: _priority,
        estimatedDurationMinutes: duration,
        clearEstimatedDuration: duration == null,
        dueDate: _dueDate,
        clearDueDate: _dueDate == null,
        repeatIntervalDays: _repeatIntervalDays,
        updatedAt: DateTime.now(),
      ),
    );
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final durationValid = TaskEntity.validEstimateInput(_durC.text);
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Text(widget.loc.edit),
          actions: [
            TextButton(
              onPressed: durationValid ? _save : null,
              child: Text(widget.loc.save),
            ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              TextField(
                controller: _titleC,
                decoration: InputDecoration(labelText: widget.loc.title),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _descC,
                decoration: InputDecoration(labelText: widget.loc.description),
                maxLines: 3,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<TaskPriority>(
                initialValue: _priority,
                decoration: InputDecoration(labelText: widget.loc.priority),
                items: [
                  DropdownMenuItem(value: TaskPriority.low, child: Text(widget.loc.low)),
                  DropdownMenuItem(value: TaskPriority.medium, child: Text(widget.loc.medium)),
                  DropdownMenuItem(value: TaskPriority.high, child: Text(widget.loc.high)),
                ],
                onChanged: (v) { if (v != null) setState(() => _priority = v); },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _durC,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: widget.loc.estimatedDuration,
                  errorText: durationValid ? null : widget.loc.minutesRangeHint,
                ),
                keyboardType: TextInputType.number,
              ),
              TaskScheduleFields(
                dueDate: _dueDate,
                repeatIntervalDays: _repeatIntervalDays,
                loc: widget.loc,
                onChanged: (date, interval) => setState(() {
                  _dueDate = date;
                  _repeatIntervalDays = interval;
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DisposableDialog extends StatefulWidget {
  final Widget Function(TextEditingController controller) builder;
  const _DisposableDialog({required this.builder});

  @override
  State<_DisposableDialog> createState() => _DisposableDialogState();
}

class _DisposableDialogState extends State<_DisposableDialog> {
  late final TextEditingController controller = TextEditingController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(controller);
}

class _GroupHeader extends StatelessWidget {
  final String name;
  final int count;
  final bool isCollapsed;
  final String startGroupFlowTooltip;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onPlay;
  final VoidCallback? onStop;
  final bool isFlowActive;
  final bool isPaused;
  final VoidCallback? onPauseOrResume;
  final String? pauseTooltip;

  const _GroupHeader({
    required this.name,
    required this.count,
    required this.isCollapsed,
    required this.startGroupFlowTooltip,
    required this.onTap,
    this.onLongPress,
    this.onPlay,
    this.onStop,
    this.isFlowActive = false,
    this.isPaused = false,
    this.onPauseOrResume,
    this.pauseTooltip,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        onSecondaryTap: onLongPress,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.06),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Icon(isCollapsed ? Icons.chevron_right : Icons.expand_more, size: 20),
              const SizedBox(width: 8),
              Flexible(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600))),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text('$count', style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary, fontWeight: FontWeight.w600,
                )),
              ),
              const Spacer(),
              if (isFlowActive && onPauseOrResume != null)
                IconButton(
                  onPressed: onPauseOrResume,
                  icon: Icon(isPaused ? Icons.play_arrow : Icons.pause, size: 20),
                  tooltip: pauseTooltip,
                  visualDensity: VisualDensity.compact,
                ),
              if (onPlay != null || onStop != null)
                IconButton(
                  onPressed: isFlowActive ? onStop : onPlay,
                  icon: Icon(isFlowActive ? Icons.stop : Icons.play_arrow, size: 20),
                  color: isFlowActive ? Colors.redAccent : theme.colorScheme.primary,
                  visualDensity: VisualDensity.compact,
                  tooltip: isFlowActive ? '停止组流' : startGroupFlowTooltip,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
