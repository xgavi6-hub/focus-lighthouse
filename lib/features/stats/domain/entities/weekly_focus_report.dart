import 'package:focus_lighthouse/core/domain/focus_calendar.dart';

/// A completed, genuine focus session, credited to its local completion day.
/// The statistics repository is responsible for selecting eligible records.
typedef FocusCredit = ({DateTime completedAt, int minutes});

/// Local calendar-week review: compare only equally elapsed parts of each
/// week. It never treats the rest of an in-progress week as zero activity.
class WeeklyFocusReport {
  final String ownerId;
  final DateTime asOf;
  final DateTime weekStart;
  final DateTime previousWeekStart;
  final DateTime previousAsOf;
  final int todayMinutes;
  final int thisWeekMinutes;
  final int previousWeekMinutes;
  final int thisWeekSessions;
  final int previousWeekSessions;
  final int thisWeekActiveDays;
  final int previousWeekActiveDays;

  const WeeklyFocusReport._({
    required this.ownerId,
    required this.asOf,
    required this.weekStart,
    required this.previousWeekStart,
    required this.previousAsOf,
    required this.todayMinutes,
    required this.thisWeekMinutes,
    required this.previousWeekMinutes,
    required this.thisWeekSessions,
    required this.previousWeekSessions,
    required this.thisWeekActiveDays,
    required this.previousWeekActiveDays,
  });

  int get elapsedDays => asOf.weekday;
  int get minutesChange => thisWeekMinutes - previousWeekMinutes;

  factory WeeklyFocusReport.calculate({
    required String ownerId,
    required DateTime now,
    required Iterable<FocusCredit> credits,
  }) {
    now = now.toLocal();
    final today = localDay(now);
    final start = localDay(now, 1 - now.weekday);
    final previousStart = localDay(start, -7);
    // Use the same local weekday and clock time, not a 168-hour subtraction,
    // which would move the cutoff when daylight saving time changes.
    final previousAsOf = DateTime(
      now.year,
      now.month,
      now.day - 7,
      now.hour,
      now.minute,
      now.second,
      now.millisecond,
      now.microsecond,
    );

    int todayMinutes = 0;
    int thisWeekMinutes = 0;
    int previousWeekMinutes = 0;
    int thisWeekSessions = 0;
    int previousWeekSessions = 0;
    final thisDays = <DateTime>{};
    final previousDays = <DateTime>{};

    for (final credit in credits) {
      final completed = credit.completedAt.toLocal();
      if (credit.minutes <= 0 || completed.isAfter(now)) continue;
      if (!completed.isBefore(start)) {
        thisWeekMinutes += credit.minutes;
        thisWeekSessions++;
        final day = localDay(completed);
        thisDays.add(day);
        if (day == today) todayMinutes += credit.minutes;
      } else if (!completed.isBefore(previousStart) &&
          !completed.isAfter(previousAsOf)) {
        previousWeekMinutes += credit.minutes;
        previousWeekSessions++;
        previousDays.add(localDay(completed));
      }
    }

    return WeeklyFocusReport._(
      ownerId: ownerId,
      asOf: now,
      weekStart: start,
      previousWeekStart: previousStart,
      previousAsOf: previousAsOf,
      todayMinutes: todayMinutes,
      thisWeekMinutes: thisWeekMinutes,
      previousWeekMinutes: previousWeekMinutes,
      thisWeekSessions: thisWeekSessions,
      previousWeekSessions: previousWeekSessions,
      thisWeekActiveDays: thisDays.length,
      previousWeekActiveDays: previousDays.length,
    );
  }
}
