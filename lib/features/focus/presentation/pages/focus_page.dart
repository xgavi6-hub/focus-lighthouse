import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/providers/settings_defaults.dart';
import 'package:focus_lighthouse/features/focus/domain/entities/focus_session_entity.dart';
import 'package:focus_lighthouse/features/focus/presentation/providers/focus_provider.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/group_flow_provider.dart';
import 'package:focus_lighthouse/features/focus/presentation/widgets/duration_picker.dart';
import 'package:focus_lighthouse/features/focus/presentation/widgets/focus_control_buttons.dart';
import 'package:focus_lighthouse/features/focus/presentation/widgets/timer_display.dart';
import 'package:focus_lighthouse/shared/widgets/app_background.dart';
import 'package:focus_lighthouse/shared/widgets/app_error_widget.dart';
import 'package:focus_lighthouse/shared/widgets/app_loading_widget.dart';

/// Session source for routing after session ends.
enum FocusSessionSource { focusPage, taskPage }

class FocusPage extends ConsumerStatefulWidget {
  final VoidCallback? onNavigateToSettings;
  final int? initialDurationMinutes;
  final String? taskId;
  final bool isFocusSession;
  final bool keepTaskOpen;
  final VoidCallback? onSessionEnded; // called when session completes/aborts

  const FocusPage({
    super.key,
    this.onNavigateToSettings,
    this.initialDurationMinutes,
    this.taskId,
    this.isFocusSession = true,
    this.keepTaskOpen = false,
    this.onSessionEnded,
  });

  @override
  ConsumerState<FocusPage> createState() => _FocusPageState();
}

class _FocusPageState extends ConsumerState<FocusPage> {
  // Null only while the custom field is empty or outside its allowed range.
  int? _selectedMinutes;

  int get _defaultMinutes =>
      widget.initialDurationMinutes ?? ref.read(focusPresetMinutesProvider);

  void _startSession() {
    final minutes = _selectedMinutes;
    if (minutes == null) return;
    ref.read(focusProvider.notifier).startSession(
      durationMinutes: minutes,
      taskId: widget.taskId,
      isFocusSession: widget.isFocusSession,
      keepTaskOpen: widget.keepTaskOpen,
    );
  }

  @override
  void didUpdateWidget(covariant FocusPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.taskId != widget.taskId ||
        oldWidget.initialDurationMinutes != widget.initialDurationMinutes) {
      _selectedMinutes = _defaultMinutes;
    }
  }

  @override
  void initState() {
    super.initState();
    _selectedMinutes = _defaultMinutes;
  }

  @override
  Widget build(BuildContext context) {
    final loc = ref.watch(appLocalizationsProvider);
    final asyncSession = ref.watch(focusProvider);
    final flow = ref.watch(groupFlowProvider);
    ref.listen(focusPresetMinutesProvider, (_, next) {
      if (widget.initialDurationMinutes == null) {
        setState(() => _selectedMinutes = next);
      }
    });
    ref.listen(focusProvider, (previous, next) {
      if (next.asData?.value.timerStatus != TimerStatus.idle) return;
      _selectedMinutes = _defaultMinutes;
      final old = previous?.asData?.value;
      if (old == null || old.timerStatus == TimerStatus.idle ||
          old.taskId != widget.taskId || widget.onSessionEnded == null) {
        return;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onSessionEnded?.call();
      });
    });

    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Text(loc.appName),
        centerTitle: true,
        leading: widget.isFocusSession
            ? null
            : IconButton(
                icon: const Icon(Icons.close),
                onPressed: () {
                  ref.read(focusProvider.notifier).resetSession();
                  Navigator.of(context).pop();
                },
              ),
        actions: [
          if (widget.isFocusSession)
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              tooltip: loc.settings,
              onPressed: widget.onNavigateToSettings,
            ),
        ],
      ),
      body: asyncSession.when(
        loading: () => const AppLoadingWidget(),
        error: (error, _) => AppErrorWidget(
          error: error,
          onRetry: () => ref.invalidate(focusProvider),
          loc: loc,
        ),
        data: (session) {
          final isIdle = session.timerStatus == TimerStatus.idle;
          final inBreak = isIdle && flow.phase == FlowState.break_;
          return SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (inBreak) ...[
                      TimerDisplay(
                        label: flow.isPaused ? loc.breakLabel : loc.breakTime,
                        remainingSeconds: flow.breakRemainingSeconds,
                        totalSeconds: flow.breakDurationMinutes * 60,
                        loc: loc,
                      ),
                    ] else if (isIdle) ...[
                      // ── Idle: show duration picker (only from timer page) ──
                      if (widget.initialDurationMinutes == null)
                        DurationPicker(
                          key: ValueKey((widget.taskId, _defaultMinutes)),
                          initialMinutes: _selectedMinutes,
                          onChanged: (m) => setState(() => _selectedMinutes = m),
                          loc: loc,
                          onSubmitted: _startSession,
                        )
                      else ...[
                        Text(
                          '$_selectedMinutes ${loc.minAbbr}',
                          style: Theme.of(context)
                              .textTheme
                              .headlineLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          loc.focusDurationPreset,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: Colors.grey),
                        ),
                      ],
                    ] else ...[
                      // ── Active/completed: show timer display ──
                      TimerDisplay(
                        label: flow.phase == FlowState.focus ? loc.focus : null,
                        remainingSeconds: session.remainingSeconds,
                        totalSeconds: session.durationMinutes * 60,
                        loc: loc,
                      ),
                    ],
                    const SizedBox(height: 48),
                    FocusControlButtons(
                      timerStatus: inBreak
                          ? (flow.isPaused ? TimerStatus.paused : TimerStatus.running)
                          : session.timerStatus,
                      loc: loc,
                      canStart: _selectedMinutes != null,
                      onStart: _startSession,
                      onPause: () {
                        ref.read(focusProvider.notifier).pauseSession();
                      },
                      onResume: () {
                        ref.read(focusProvider.notifier).resumeSession();
                      },
                      onReset: () {
                        if (inBreak) ref.read(groupFlowProvider.notifier).cancel();
                        ref.read(focusProvider.notifier).resetSession();
                      },
                    ),
                    if (session.timerStatus == TimerStatus.completed)
                      Padding(
                        padding: const EdgeInsets.only(top: 32),
                        child: Icon(
                          Icons.celebration,
                          size: 48,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
      ),
    );
  }
}
