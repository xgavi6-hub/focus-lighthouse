/// Calendar arithmetic uses local date fields, including across 23/25 hour days.
DateTime localDay(DateTime value, [int offset = 0]) {
  final local = value.toLocal();
  return DateTime(local.year, local.month, local.day + offset);
}

int _ordinal(DateTime day) =>
    DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

/// Yesterday's streak is still alive until the end of today.
({int currentStreak, int bestStreak}) focusStreaks(
  Iterable<DateTime> completed, {
  required DateTime today,
}) {
  final todayOrdinal = _ordinal(localDay(today));
  final days =
      completed
          .map((date) => _ordinal(date.toLocal()))
          .where((day) => day <= todayOrdinal)
          .toSet()
          .toList()
        ..sort();
  int run = 0;
  int best = 0;
  int? previous;
  for (final day in days) {
    run = previous != null && day == previous + 1 ? run + 1 : 1;
    if (run > best) best = run;
    previous = day;
  }
  return (
    currentStreak: previous != null && previous >= todayOrdinal - 1 ? run : 0,
    bestStreak: best,
  );
}
