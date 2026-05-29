import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_provider.dart';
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
  final VoidCallback? onSessionEnded; // called when session completes/aborts

  const FocusPage({
    super.key,
    this.onNavigateToSettings,
    this.initialDurationMinutes,
    this.taskId,
    this.isFocusSession = true,
    this.onSessionEnded,
  });

  @override
  ConsumerState<FocusPage> createState() => _FocusPageState();
}

class _FocusPageState extends ConsumerState<FocusPage> {
  int _selectedMinutes = 25;
  bool _isIdle = true;

  /// 监听堡垒系统悬浮窗的 EventChannel — 当用户在悬浮窗中强制结束时
  /// 触发后续的计时停止和页面返回。
  StreamSubscription<dynamic>? _fortressSub;

  @override
  void initState() {
    super.initState();
    if (widget.initialDurationMinutes != null) {
      _selectedMinutes = widget.initialDurationMinutes!;
    }
    // Auto-reset completed sessions when entering the page
    final session = ref.read(focusProvider).valueOrNull;
    if (session?.timerStatus == TimerStatus.completed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(focusProvider.notifier).resetSession();
      });
    }

    // —— 监听堡垒系统悬浮窗事件 ——
    // 0  = 倒计时完成
    // -1 = 用户强制结束
    const fortressChannel = EventChannel('com.example.focus_lighthouse/fortressTimerTick');
    _fortressSub = fortressChannel.receiveBroadcastStream().listen((data) {
      if (data is int) {
        if (data == -1) {
          // 强制结束 → 立即停止计时并返回任务页
          _onFortressAborted();
        } else if (data == 0 && mounted) {
          // Skip if group flow active — break handled by overlay controller
          if (!ref.read(groupFlowProvider).isActive) {
            ref.read(fortressPlatformProvider).stopFortress();
          }
          if (widget.onSessionEnded != null) {
            widget.onSessionEnded!();
          }
        }
      }
    });
  }

  void _onFortressAborted() {
    // Cancel group flow if active — user explicitly chose to exit.
    // Must happen before stopFortress so the overlay controller can
    // clean up the break timer subscription properly.
    final flow = ref.read(groupFlowProvider);
    if (flow.isActive) {
      ref.read(groupFlowProvider.notifier).cancel();
    }
    // 停止堡垒系统悬浮窗
    ref.read(fortressPlatformProvider).stopFortress();
    // 立即停止 Flutter 端计时器并重置
    if (mounted) {
      ref.read(focusProvider.notifier).resetSession();
      _isIdle = true;
      setState(() {});
    }
    // 返回任务页
    if (mounted && widget.onSessionEnded != null) {
      widget.onSessionEnded!();
    }
  }

  @override
  void dispose() {
    _fortressSub?.cancel();
    try { ref.read(fortressPlatformProvider).stopFortress(); } catch (_) {}
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loc = ref.watch(appLocalizationsProvider);
    final asyncSession = ref.watch(focusProvider);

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
          debugPrint('[focus] BUILD isIdle=$isIdle _isIdle=$_isIdle '
              'remaining=${session.remainingSeconds} status=${session.timerStatus}');

          if (isIdle && !_isIdle) {
            // Timer was reset externally; sync local state.
            _isIdle = true;
          }

          return SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(top: 200, left: 24, right: 24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (isIdle && _isIdle) ...[
                      // ── Idle: show duration picker (only from timer page) ──
                      if (widget.initialDurationMinutes == null)
                        DurationPicker(
                          initialMinutes:
                              ref.read(focusPresetMinutesProvider),
                          onChanged: (m) => _selectedMinutes = m,
                          loc: loc,
                          onSubmitted: () {
                            _isIdle = false;
                            ref.read(focusProvider.notifier).startSession(
                              durationMinutes: _selectedMinutes,
                              taskId: widget.taskId,
                              isFocusSession: widget.isFocusSession,
                            );
                          },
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
                        remainingSeconds: session.remainingSeconds,
                        totalSeconds: session.durationMinutes * 60,
                        loc: loc,
                      ),
                    ],
                    const SizedBox(height: 48),
                    FocusControlButtons(
                      timerStatus: session.timerStatus,
                      loc: loc,
                      onStart: () {
                        _isIdle = false;
                        ref.read(focusProvider.notifier).startSession(
                              durationMinutes: _selectedMinutes,
                              taskId: widget.taskId,
                              isFocusSession: widget.isFocusSession,
                            );
                      },
                      onPause: () {
                        ref.read(focusProvider.notifier).pauseSession();
                      },
                      onResume: () {
                        ref.read(focusProvider.notifier).resumeSession();
                      },
                      onReset: () {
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
