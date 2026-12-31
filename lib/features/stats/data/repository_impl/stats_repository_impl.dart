import 'package:clock/clock.dart';
import 'package:focus_lighthouse/core/domain/focus_calendar.dart';
import 'package:focus_lighthouse/core/storage/completed_sessions.dart';
import 'package:focus_lighthouse/core/storage/isar_service.dart';
import 'package:focus_lighthouse/features/stats/domain/entities/stats_entity.dart';
import 'package:focus_lighthouse/features/stats/domain/entities/weekly_focus_report.dart';
import 'package:focus_lighthouse/features/stats/domain/repository/stats_repository.dart';

class StatsRepositoryImpl implements StatsRepository {
  final IsarService _isarService;

  const StatsRepositoryImpl(this._isarService);

  @override
  Future<StatsEntity> getStats({required String userId}) async {
    final now = clock.now();
    final todayStart = localDay(now);
    final weekStart = localDay(now, 1 - now.weekday);
    final monthStart = DateTime(now.year, now.month, 1);
    final allCompleted = await completedSessions(
      _isarService,
      userId: userId,
      through: now,
      includeSimple: true,
    );

    int todaySeconds = 0;
    int weekSeconds = 0;
    int monthSeconds = 0;
    final Map<int, int> hourlyMap = {};
    final Map<DateTime, int> dailyMap = {};
    final Map<DateTime, int> focusDailyMap = {};
    final Map<DateTime, int> simpleDailyMap = {};

    for (final session in allCompleted) {
      final completedAt = session.completedAt;
      if (completedAt == null) continue;

      final durationSeconds = session.durationMinutes * 60;

      if (!completedAt.isBefore(todayStart)) {
        todaySeconds += durationSeconds;
      }
      if (!completedAt.isBefore(weekStart)) {
        weekSeconds += durationSeconds;
      }
      if (!completedAt.isBefore(monthStart)) {
        monthSeconds += durationSeconds;
      }

      final hour = completedAt.hour;
      hourlyMap[hour] = (hourlyMap[hour] ?? 0) + durationSeconds;

      final dayKey = localDay(completedAt);
      dailyMap[dayKey] = (dailyMap[dayKey] ?? 0) + durationSeconds;

      if (session.isFocusSession == true) {
        focusDailyMap[dayKey] = (focusDailyMap[dayKey] ?? 0) + durationSeconds;
      } else {
        simpleDailyMap[dayKey] =
            (simpleDailyMap[dayKey] ?? 0) + durationSeconds;
      }
    }

    final completedCount = allCompleted.length;
    final totalSeconds = allCompleted.fold<int>(
      0,
      (sum, s) => sum + s.durationMinutes * 60,
    );
    final averageSeconds = completedCount > 0
        ? totalSeconds ~/ completedCount
        : 0;

    final dailyFocus = <DailyFocusPoint>[];
    final focusDaily = <DailyFocusPoint>[];
    final simpleDaily = <DailyFocusPoint>[];
    for (int i = 6; i >= 0; i--) {
      final date = localDay(todayStart, -i);
      dailyFocus.add(
        DailyFocusPoint(date: date, totalSeconds: dailyMap[date] ?? 0),
      );
      focusDaily.add(
        DailyFocusPoint(date: date, totalSeconds: focusDailyMap[date] ?? 0),
      );
      simpleDaily.add(
        DailyFocusPoint(date: date, totalSeconds: simpleDailyMap[date] ?? 0),
      );
    }

    final streak = focusStreaks(focusDailyMap.keys, today: now).currentStreak;

    return StatsEntity(
      todayFocusSeconds: todaySeconds,
      weekFocusSeconds: weekSeconds,
      monthFocusSeconds: monthSeconds,
      totalCompletedSessions: completedCount,
      averageFocusSeconds: averageSeconds,
      hourlyDistribution: hourlyMap,
      streakDays: streak,
      dailyFocus: dailyFocus,
      focusDaily: focusDaily,
      simpleDaily: simpleDaily,
      weeklyReport: WeeklyFocusReport.calculate(
        ownerId: userId,
        now: now,
        credits: allCompleted
            .where((s) => s.isFocusSession == true && s.completedAt != null)
            .map(
              (s) => (completedAt: s.completedAt!, minutes: s.durationMinutes),
            ),
      ),
    );
  }
}
