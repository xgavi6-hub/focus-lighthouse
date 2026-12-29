import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/domain/entities/timer_status.dart';
import 'package:focus_lighthouse/core/services/diagnostics.dart';
import 'package:focus_lighthouse/app/theme/app_theme.dart';
import 'package:focus_lighthouse/core/auth/auth_provider.dart';
import 'package:focus_lighthouse/core/auth/presentation/sign_in_page.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/overlay/system_overlay/system_overlay_widget.dart';
import 'package:focus_lighthouse/core/services/cloud/account_sync_provider.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';
import 'package:focus_lighthouse/core/services/notification_service.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_overlay_controller.dart';
import 'package:focus_lighthouse/core/services/fortress/fortress_session_manager.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_provider.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_windows.dart';
import 'package:focus_lighthouse/core/services/services_provider.dart';
import 'package:focus_lighthouse/core/storage/isar_provider.dart';
import 'package:focus_lighthouse/features/fortress/presentation/providers/fortress_provider.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/task_group_provider.dart';
import 'package:focus_lighthouse/app/background_sync.dart';
import 'package:focus_lighthouse/features/focus/presentation/pages/focus_page.dart';
import 'package:focus_lighthouse/features/focus/presentation/providers/focus_provider.dart';
import 'package:focus_lighthouse/features/ai/presentation/pages/ai_page.dart';
import 'package:focus_lighthouse/features/lighthouse/presentation/pages/lighthouse_page.dart';
import 'package:focus_lighthouse/features/onboarding/presentation/pages/onboarding_page.dart';
import 'package:focus_lighthouse/features/settings/presentation/pages/settings_page.dart';
import 'package:focus_lighthouse/features/settings/presentation/providers/settings_provider.dart';
import 'package:focus_lighthouse/shared/providers/onboarding_provider.dart';
import 'package:focus_lighthouse/features/stats/presentation/pages/stats_page.dart';
import 'package:focus_lighthouse/features/task/presentation/pages/task_page.dart';
import 'package:focus_lighthouse/shared/widgets/glass_nav_bar.dart';

class FocusLighthouseApp extends ConsumerWidget {
  const FocusLighthouseApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncSettings = ref.watch(settingsProvider);
    final themeMode = asyncSettings.valueOrNull?.themeMode ?? ThemeMode.dark;

    final account = ref.watch(accountSessionProvider);
    ref.listen(accountSessionProvider, (previous, next) {
      if (previous == null || previous.userId.isEmpty) return;
      final platform = ref.read(fortressPlatformProvider);
      unawaited(bestEffort('Stop break on sign-out', platform.stopBreakTimer));
      unawaited(bestEffort('Stop lock on sign-out', platform.stopFortress));
      unawaited(bestEffort('Cancel warning on sign-out',
          ref.read(reminderSchedulerProvider).cancelStreakWarning));
    });

    return MaterialApp(
      // Drop old routes, dialogs and form controllers on account change.
      key: ObjectKey(account),
      title: 'Focus Lighthouse',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      home: const AuthGate(),
    );
  }
}

/// Start after Isar is ready. Never apply a late response to a new login.
final loginSyncProvider = FutureProvider.autoDispose<void>((ref) async {
  final session = ref.watch(accountSessionProvider);
  if (!session.active) return;
  var disposed = false;
  ref.onDispose(() => disposed = true);
  final groups = ref.watch(taskGroupProvider.notifier);
  await ref.watch(initialPullProvider.future);
  if (disposed || !session.active) return;
  await groups.refresh();
});

class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authAsync = ref.watch(authStateProvider);
    final hasCompletedOnboarding = ref.watch(hasCompletedOnboardingProvider);

    return authAsync.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (err, _) => const SignInPage(),
      data: (user) {
        if (user == null) return const SignInPage();
        if (!hasCompletedOnboarding) {
          return OnboardingPage(
            onComplete: () {
              ref.read(settingsProvider.notifier).completeOnboarding();
            },
          );
        }
        return const _IsarGate(child: AppShell());
      },
    );
  }
}

/// Waits for Isar to be ready before showing the main app shell.
class _IsarGate extends ConsumerStatefulWidget {
  final Widget child;
  const _IsarGate({required this.child});

  @override
  ConsumerState<_IsarGate> createState() => _IsarGateState();
}

class _IsarGateState extends ConsumerState<_IsarGate> {
  bool _continueAnyway = false;

  @override
  Widget build(BuildContext context) {
    if (_continueAnyway) return widget.child;

    final loc = ref.watch(appLocalizationsProvider);
    final isarAsync = ref.watch(isarInitializedProvider);

    return isarAsync.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, _) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.storage_outlined, size: 64, color: Colors.orange),
                const SizedBox(height: 24),
                Text(loc.databaseNotReady, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                Text(loc.databaseNotReadyDesc, textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7))),
                const SizedBox(height: 32),
                FilledButton.icon(
                  icon: const Icon(Icons.refresh), label: Text(loc.retry),
                  onPressed: () => ref.invalidate(isarInitializedProvider),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => setState(() => _continueAnyway = true),
                  child: Text(loc.openAnyway),
                ),
              ],
            ),
          ),
        ),
      ),
      data: (_) => widget.child,
    );
  }
}

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _currentIndex = 0;
  StreamSubscription<NotificationPayload?>? _tapSubscription;
  RawDialogRoute<void>? _windowsDialog;
  bool _overlayUpdateScheduled = false;

  late final List<Widget> _pages;

  static int _tabIndexForScreen(String? screen) {
    switch (screen) {
      case 'focus': return 1;
      case 'stats': return 2;
      case 'lighthouse': return 3;
      case 'tasks':
      default: return 0;
    }
  }

  @override
  void initState() {
    super.initState();
    _pages = [
      TaskPage(onNavigateToSettings: _navigateToSettings, onNavigateToAi: _navigateToAi),
      FocusPage(onNavigateToSettings: _navigateToSettings, isFocusSession: true),
      StatsPage(onNavigateToSettings: _navigateToSettings),
      LighthousePage(onNavigateToSettings: _navigateToSettings),
    ];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _attachNotificationTapListener();
      if (Platform.isWindows) _attachWindowsOverlayListener();
    });
  }

  void _navigateToSettings() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsPage()));
  }

  void _navigateToAi() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AiPage()));
  }

  void _attachNotificationTapListener() {
    final tapStream = ref.read(notificationTapStreamProvider);
    _tapSubscription?.cancel();
    _tapSubscription = tapStream.listen((payload) {
      if (payload == null || !mounted) return;
      setState(() => _currentIndex = _tabIndexForScreen(payload.screen));
    });
  }

  // ═══════════════════════ Windows lock dialog ═══════════════════════

  void _attachWindowsOverlayListener() {
    windowsOverlay.addListener(_onOverlayChanged);
    if (windowsOverlay.value != null) _onOverlayChanged();
  }

  // Only remove the route we opened. A lock ending must not pop an unrelated
  // task editor, settings page or a newer lock.
  void _onOverlayChanged() {
    if (_overlayUpdateScheduled || !mounted) return;
    _overlayUpdateScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _overlayUpdateScheduled = false;
      if (!mounted) return;
      final navigator = Navigator.of(context);
      final previous = _windowsDialog;
      _windowsDialog = null;
      if (previous != null && previous.isActive) navigator.removeRoute(previous);
      final lock = windowsOverlay.value;
      if (lock == null) return;
      final platform = ref.read(fortressPlatformProvider);
      final route = RawDialogRoute<void>(
        barrierDismissible: false,
        barrierColor: Colors.transparent,
        pageBuilder: (_, _, _) => SystemOverlayApp(
          deadline: lock.remoteDeadline,
          frozenSeconds: lock.frozenSeconds,
          verifyExitPassword: platform.verifyExitPassword,
          sessionTimer: lock.remoteDeadline == null ? const WindowsFocusTimer() : null,
          onTap: () {
            if (!mounted || !identical(lock, windowsOverlay.value)) return;
            unawaited(bestEffort('Close expired lock', platform.stopFortress));
          },
          onPasswordExit: () {
            if (!mounted || !identical(lock, windowsOverlay.value)) return;
            if (lock.remoteDeadline != null) {
              unawaited(ref.read(fortressSessionManagerProvider)
                  .endRemoteSession(lock.sessionId));
            } else {
              unawaited(ref.read(focusProvider.notifier)
                  .resetSession(reason: SessionEndReason.passwordExit));
            }
          },
        ),
      );
      _windowsDialog = route;
      unawaited(navigator.push(route));
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    _tapSubscription?.cancel();
    if (Platform.isWindows) windowsOverlay.removeListener(_onOverlayChanged);
    super.dispose();
  }

  // ═══════════════════════ Build ═══════════════════════

  @override
  Widget build(BuildContext context) {
    final loc = ref.watch(appLocalizationsProvider);
    ref.watch(loginSyncProvider);
    ref.watch(fortressProvider);
    ref.watch(fortressOverlayControllerProvider);
    ref.watch(backgroundSyncProvider);

    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _pages),
      bottomNavigationBar: GlassNavBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) => setState(() => _currentIndex = index),
        destinations: [
          GlassNavDestination(icon: Icons.task_alt_outlined, selectedIcon: Icons.task_alt, label: loc.tasks),
          GlassNavDestination(icon: Icons.timer_outlined, selectedIcon: Icons.timer, label: loc.focus),
          GlassNavDestination(icon: Icons.bar_chart_outlined, selectedIcon: Icons.bar_chart, label: loc.statistics),
          GlassNavDestination(icon: Icons.lightbulb_outlined, selectedIcon: Icons.lightbulb, label: loc.lighthouse),
        ],
      ),
    );
  }
}

/// Both single and grouped focus locks display the one live session clock.
class WindowsFocusTimer extends ConsumerWidget {
  const WindowsFocusTimer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loc = ref.watch(appLocalizationsProvider);
    final session = ref.watch(focusProvider).asData?.value;
    final paused = session?.timerStatus == TimerStatus.paused;
    final focus = ref.read(focusProvider.notifier);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      FittedBox(
        child: Text(session?.isActive == true ? session!.formattedTime : '00:00',
            style: const TextStyle(fontFamily: 'monospace', fontSize: 64,
                fontWeight: FontWeight.w100, color: Colors.white, letterSpacing: 6)),
      ),
      const SizedBox(height: 8),
      FilledButton.icon(
        onPressed: session?.isActive != true
            ? null
            : paused ? focus.resumeSession : focus.pauseSession,
        icon: Icon(paused ? Icons.play_arrow : Icons.pause),
        label: Text(paused ? loc.resume : loc.pause),
      ),
    ]);
  }
}
