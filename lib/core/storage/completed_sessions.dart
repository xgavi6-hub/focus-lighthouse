import 'package:isar_community/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/entities/timer_status.dart';
import 'account_preferences.dart';
import 'focus_session_collection.dart';
import 'isar_service.dart';

/// One definition of a finished session for statistics, achievements and AI.
/// Resolve legacy flags in memory only after filtering by the owner.
Future<List<FocusSessionCollection>> completedSessions(
  IsarService service, {
  required String userId,
  required DateTime through,
  bool includeSimple = false,
  DateTime? from,
  DateTime? until,
}) async {
  if (userId.isEmpty) return [];
  final sessions = await service.isar.focusSessionCollections
      .where()
      .userIdEqualTo(userId)
      .filter()
      .timerStatusEqualTo(TimerStatus.completed)
      .durationMinutesGreaterThan(0)
      .completedAtIsNotNull()
      .completedAtLessThan(through, include: true)
      .optional(
        from != null,
        (q) => q.completedAtGreaterThan(from, include: true),
      )
      .optional(until != null, (q) => q.completedAtLessThan(until))
      .findAll();
  if (sessions.any((s) => s.isFocusSession == null)) {
    final prefs = AccountPreferences(
      await SharedPreferences.getInstance(),
      userId,
    );
    for (final session in sessions) {
      session.isFocusSession ??= prefs.isFocusSession(session.sessionId);
    }
  }
  return includeSimple
      ? sessions
      : sessions.where((s) => s.isFocusSession == true).toList();
}
