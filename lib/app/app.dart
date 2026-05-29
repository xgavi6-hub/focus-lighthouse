import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/app/theme/app_theme.dart';
import 'package:focus_lighthouse/core/auth/auth_provider.dart';
import 'package:focus_lighthouse/core/auth/presentation/sign_in_page.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/overlay/system_overlay/system_overlay_widget.dart';
import 'package:focus_lighthouse/core/services/cloud/cloud_data_service.dart';
import 'package:focus_lighthouse/core/services/cloud/cloud_sync_service.dart';
import 'package:focus_lighthouse/core/services/notification_service.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_overlay_controller.dart';
import 'package:focus_lighthouse/core/services/fortress/fortress_session_manager.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_provider.dart';
import 'package:focus_lighthouse/core/services/platform/fortress_platform_windows.dart';
import 'package:focus_lighthouse/core/services/services_provider.dart';
import 'package:focus_lighthouse/core/storage/isar_provider.dart';
import 'package:focus_lighthouse/features/fortress/presentation/providers/fortress_provider.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/task_group_provider.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/group_flow_provider.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/task_provider.dart';
import 'package:focus_lighthouse/features/focus/presentation/pages/focus_page.dart';
import 'package:focus_lighthouse/features/focus/presentation/providers/focus_provider.dart';
import 'package:focus_lighthouse/features/ai/presentation/pages/ai_page.dart';
import 'package:focus_lighthouse/features/lighthouse/presentation/pages/lighthouse_page.dart';
import 'package:focus_lighthouse/features/onboarding/presentation/pages/onboarding_page.dart';
import 'package:focus_lighthouse/features/settings/presentation/pages/settings_page.dart';
import 'package:focus_lighthouse/features/settings/presentation/providers/settings_provider.dart';
import 'package:focus_lighthouse/shared/providers/onboarding_provider.dart';
import 'package:focus_lighthouse/features/stats/presentation/pages/stats_page.dart';
import 'package:focus_lighthouse/features/stats/presentation/providers/stats_provider.dart';
import 'package:focus_lighthouse/features/lighthouse/presentation/providers/lighthouse_provider.dart';
import 'package:focus_lighthouse/features/task/presentation/pages/task_page.dart';
import 'package:focus_lighthouse/shared/widgets/glass_nav_bar.dart';

class FocusLighthouseApp extends ConsumerWidget {
  const FocusLighthouseApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncSettings = ref.watch(settingsProvider);
    final themeMode = asyncSettings.valueOrNull?.themeMode ?? ThemeMode.dark;

    return MaterialApp(
      title: 'Focus Lighthouse',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      home: const AuthGate(),
    );
  }
}

/// Shows sign-in page until authenticated, then onboarding if needed, then AppShell.
class AuthGate extends ConsumerStatefulWidget {
  const AuthGate({super.key});

  @override
  ConsumerState<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends ConsumerState<AuthGate> {
  bool _synced = false;

  Future<void> _syncFromCloud(String userId) async {
    if (_synced) return;
    _synced = true;
    final isar = ref.read(isarServiceProvider);
    await CloudSyncService(isar).pullAll(userId);
    // Pull group state so tasks appear in correct groups immediately
    try {
      final groupData = await CloudDataService().fetchGroupState(userId);
      if (groupData != null) {
        ref.read(taskGroupProvider.notifier).applyCloudState(
          TaskGroupState.fromJson(groupData),
        );
      }
    } catch (_) {}
    ref.invalidate(taskProvider);
    ref.invalidate(statsProvider);
    ref.invalidate(lighthouseProvider);
  }

  @override
  Widget build(BuildContext context) {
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
        _syncFromCloud(user.uid);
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
                const SizedBox(height: 8),
                Text('$error', textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: Colors.grey), maxLines: 3, overflow: TextOverflow.ellipsis),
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
  bool _windowsDialogShown = false;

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
    windowsOverlayActive.addListener(_onOverlayChanged);
  }

  void _onOverlayChanged() {
    final fortress = ref.read(fortressProvider).valueOrNull;
    final show = windowsOverlayActive.value || (fortress?.isLocked ?? false);
    if (show && !_windowsDialogShown) {
      _windowsDialogShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_windowsDialogShown) return;
        showGeneralDialog(
          context: context,
          barrierDismissible: false,
          barrierLabel: '',
          barrierColor: Colors.transparent,
          pageBuilder: (_, __, ___) => SystemOverlayApp(
            durationMinutes: windowsLastDuration,
            // Timer natural expiration — just dismiss the overlay.
            // Do NOT end the fortress session; the originating device
            // manages the session lifecycle.
            onTap: () {
              ref.read(fortressPlatformProvider).stopFortress();
              _windowsDialogShown = false;
              if (mounted) setState(() => _currentIndex = 0);
              Navigator.of(this.context).popUntil((route) => route.isFirst);
            },
            // User entered correct password — end session + dismiss.
            onPasswordExit: () {
              final flowActive = ref.read(groupFlowProvider).isActive;
              if (flowActive) {
                ref.read(groupFlowProvider.notifier).cancel();
              }
              final current = ref.read(fortressProvider).valueOrNull;
              if (current != null && current.isLocked) {
                ref.read(fortressSessionManagerProvider).endSession(SessionEndReason.passwordExit);
              }
              ref.read(fortressPlatformProvider).stopFortress();
              ref.read(focusProvider.notifier).resetSession();
              _windowsDialogShown = false;
              if (mounted) setState(() => _currentIndex = 0);
              Navigator.of(this.context).popUntil((route) => route.isFirst);
            },
          ),
        );
      });
    } else if (!show && _windowsDialogShown) {
      _windowsDialogShown = false;
      Navigator.of(this.context).popUntil((route) => route.isFirst);
    }
  }

  @override
  void dispose() {
    _tapSubscription?.cancel();
    if (Platform.isWindows) windowsOverlayActive.removeListener(_onOverlayChanged);
    super.dispose();
  }

  // ═══════════════════════ Build ═══════════════════════

  @override
  Widget build(BuildContext context) {
    final loc = ref.watch(appLocalizationsProvider);
    ref.watch(fortressProvider);
    ref.watch(fortressOverlayControllerProvider);
    ref.watch(taskRealtimeProvider);
    ref.watch(taskGroupRealtimeProvider);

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
