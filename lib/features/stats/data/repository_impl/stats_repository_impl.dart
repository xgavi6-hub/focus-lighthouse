import 'package:isar_community/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:focus_lighthouse/core/storage/focus_session_collection.dart';
import 'package:focus_lighthouse/core/storage/isar_service.dart';
import 'package:focus_lighthouse/core/domain/entities/focus_session_entity.dart';
import 'package:focus_lighthouse/features/stats/domain/entities/stats_entity.dart';
import 'package:focus_lighthouse/features/stats/domain/repository/stats_repository.dart';

class StatsRepositoryImpl implements StatsRepository {
  final IsarService _isarService;

  const StatsRepositoryImpl(this._isarService);

  @override
  Future<StatsEntity> getStats({required String userId}) async {
    final isar = _isarService.isar;

    final allCompleted = await isar.focusSessionCollections
        .where()
        .userIdEqualTo(userId)
        .filter()
        .timerStatusEqualTo(TimerStatus.completed)
        .findAll();
    // ignore: avoid_print
    print('[STATS DEBUG] Found ${allCompleted.length} completed sessions');

    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final weekStart = todayStart.subtract(Duration(days: now.weekday - 1));
    final monthStart = DateTime(now.year, now.month, 1);

    final prefs = await SharedPreferences.getInstance();

    int todaySeconds = 0;
    int weekSeconds = 0;
    int monthSeconds = 0;
    final Map<int, int> hourlyMap = {};
    final Map<String, int> dailyMap = {};
    final Map<String, int> focusDailyMap = {};
    final Map<String, int> simpleDailyMap = {};

    for (final session in allCompleted) {
      final completedAt = session.completedAt;
      if (completedAt == null) continue;

      final durationSeconds = session.durationMinutes * 60;

      if (completedAt.isAfter(todayStart)) {
        todaySeconds += durationSeconds;
      }
      if (completedAt.isAfter(weekStart)) {
        weekSeconds += durationSeconds;
      }
      if (completedAt.isAfter(monthStart)) {
        monthSeconds += durationSeconds;
      }

      final hour = completedAt.hour;
      hourlyMap[hour] = (hourlyMap[hour] ?? 0) + durationSeconds;

      final dayKey =
          '${completedAt.year}-${completedAt.month.toString().padLeft(2, '0')}-${completedAt.day.toString().padLeft(2, '0')}';
      dailyMap[dayKey] = (dailyMap[dayKey] ?? 0) + durationSeconds;

      final isFocus = prefs.getBool('session_type_${session.sessionId}') ?? true;
      if (isFocus) {
        focusDailyMap[dayKey] = (focusDailyMap[dayKey] ?? 0) + durationSeconds;
      } else {
        simpleDailyMap[dayKey] = (simpleDailyMap[dayKey] ?? 0) + durationSeconds;
      }
    }

    final completedCount = allCompleted.length;
    final totalSeconds =
        allCompleted.fold<int>(0, (sum, s) => sum + s.durationMinutes * 60);
    final averageSeconds =
        completedCount > 0 ? totalSeconds ~/ completedCount : 0;

    final dailyFocus = <DailyFocusPoint>[];
    final focusDaily = <DailyFocusPoint>[];
    final simpleDaily = <DailyFocusPoint>[];
    for (int i = 6; i >= 0; i--) {
      final date = todayStart.subtract(Duration(days: i));
      final dayKey =
          '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      dailyFocus.add(DailyFocusPoint(
        date: date,
        totalSeconds: dailyMap[dayKey] ?? 0,
      ));
      focusDaily.add(DailyFocusPoint(
        date: date,
        totalSeconds: focusDailyMap[dayKey] ?? 0,
      ));
      simpleDaily.add(DailyFocusPoint(
        date: date,
        totalSeconds: simpleDailyMap[dayKey] ?? 0,
      ));
    }

    int streak = 0;
    for (int i = 0; i < 365; i++) {
      final date = todayStart.subtract(Duration(days: i));
      final dayKey =
          '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      if ((dailyMap[dayKey] ?? 0) > 0) {
        streak++;
      } else {
        break;
      }
    }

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
    );
  }
}
