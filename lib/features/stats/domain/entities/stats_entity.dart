import 'weekly_focus_report.dart';

class DailyFocusPoint {
  final DateTime date;
  final int totalSeconds;

  const DailyFocusPoint({
    required this.date,
    required this.totalSeconds,
  });
}

class StatsEntity {
  final int todayFocusSeconds;
  final int weekFocusSeconds;
  final int monthFocusSeconds;
  final int totalCompletedSessions;
  final int averageFocusSeconds;
  final Map<int, int> hourlyDistribution;
  final int streakDays;
  final List<DailyFocusPoint> dailyFocus;
  final List<DailyFocusPoint> focusDaily;
  final List<DailyFocusPoint> simpleDaily;
  final WeeklyFocusReport? weeklyReport;

  const StatsEntity({
    required this.todayFocusSeconds,
    required this.weekFocusSeconds,
    required this.monthFocusSeconds,
    required this.totalCompletedSessions,
    required this.averageFocusSeconds,
    required this.hourlyDistribution,
    required this.streakDays,
    required this.dailyFocus,
    required this.focusDaily,
    required this.simpleDaily,
    this.weeklyReport,
  });

  String formatSeconds(int totalSeconds) {
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    if (hours > 0) {
      return '${hours}h ${minutes}m';
    }
    return '${minutes}m';
  }

  String get todayFormatted => formatSeconds(todayFocusSeconds);
  String get weekFormatted => formatSeconds(weekFocusSeconds);
  String get monthFormatted => formatSeconds(monthFocusSeconds);
  String get averageFormatted => formatSeconds(averageFocusSeconds);
}
