import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/localization/app_localizations.dart';
import 'package:focus_lighthouse/core/domain/entities/focus_session_entity.dart';
import 'package:focus_lighthouse/features/focus/presentation/providers/focus_provider.dart';
import 'package:focus_lighthouse/features/lighthouse/presentation/providers/lighthouse_provider.dart';
import 'package:focus_lighthouse/features/stats/presentation/providers/stats_provider.dart';
import 'package:focus_lighthouse/features/lighthouse/presentation/widgets/achievement_wall.dart';
import 'package:focus_lighthouse/features/lighthouse/presentation/widgets/focus_status.dart';
import 'package:focus_lighthouse/features/lighthouse/presentation/widgets/focus_status_display.dart';
import 'package:focus_lighthouse/features/lighthouse/presentation/widgets/focus_status_picker.dart';
import 'package:focus_lighthouse/features/lighthouse/presentation/widgets/lighthouse_progress.dart';
import 'package:focus_lighthouse/shared/widgets/app_background.dart';
import 'package:focus_lighthouse/shared/widgets/app_error_widget.dart';
import 'package:focus_lighthouse/shared/widgets/app_loading_widget.dart';

class LighthousePage extends ConsumerStatefulWidget {
  final VoidCallback? onNavigateToSettings;

  const LighthousePage({super.key, this.onNavigateToSettings});

  @override
  ConsumerState<LighthousePage> createState() => _LighthousePageState();
}

class _LighthousePageState extends ConsumerState<LighthousePage> {
  FocusStatus _currentStatus = FocusStatus.all.first;

  Future<void> _openStatusPicker() async {
    final loc = ref.read(appLocalizationsProvider);
    final result = await showFocusStatusPicker(
      context,
      current: _currentStatus,
      loc: loc,
    );
    if (result != null && mounted) {
      setState(() => _currentStatus = result);
    }
  }

  String _formatHhMm(int totalSeconds) {
    final h = totalSeconds ~/ 3600;
    final m = (totalSeconds % 3600) ~/ 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final loc = ref.watch(appLocalizationsProvider);
    final asyncLighthouse = ref.watch(lighthouseProvider);
    final asyncStats = ref.watch(statsProvider);
    final savedToday = asyncStats.asData?.value.todayFocusSeconds ?? 0;
    final asyncSession = ref.watch(focusProvider);
    final session = asyncSession.asData?.value;
    final isRunning = session?.timerStatus == TimerStatus.running;
    final elapsed = session != null
        ? (session.durationMinutes * 60 - session.remainingSeconds)
        : 0;
    final int todaySeconds = savedToday + (isRunning ? elapsed : 0);

    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Text(loc.appName),
          centerTitle: true,
          actions: [
            if (!Platform.isAndroid)
              IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: loc.refresh,
                onPressed: () => ref.invalidate(lighthouseProvider),
              ),
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              tooltip: loc.settings,
              onPressed: widget.onNavigateToSettings,
            ),
          ],
        ),
        body: asyncLighthouse.when(
          loading: () => const AppLoadingWidget(),
          error: (error, _) => AppErrorWidget(
            error: error,
            onRetry: () => ref.invalidate(lighthouseProvider),
            loc: loc,
          ),
          data: (lighthouse) {
            return RefreshIndicator(
              onRefresh: () =>
                  ref.read(lighthouseProvider.notifier).refresh(),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      _formatHhMm(todaySeconds),
                      textAlign: TextAlign.center,
                      style: Theme.of(context)
                          .textTheme
                          .headlineMedium
                          ?.copyWith(
                            fontWeight: FontWeight.w300,
                            letterSpacing: 2,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.6),
                          ),
                    ),
                  ),
                  FocusStatusDisplay(
                    status: _currentStatus,
                    loc: loc,
                    onTap: _openStatusPicker,
                  ),
                  const SizedBox(height: 16),
                  LighthouseProgress(state: lighthouse, loc: loc),
                  const SizedBox(height: 16),
                  AchievementWall(achievements: lighthouse.achievements, loc: loc),
                  const SizedBox(height: 32),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
