import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/services/cloud/account_sync_provider.dart';
import 'package:focus_lighthouse/core/storage/completed_sessions.dart';
import 'package:focus_lighthouse/core/storage/isar_provider.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';

/// Aggregate only completed, linked focus sessions, using the same eligibility
/// rule as Lighthouse insights. The map is shared across visible task cards.
/// Using the owner as the key avoids displaying cached A data to account B.
final taskFocusMinutesProvider = FutureProvider.autoDispose
    .family<Map<String, int>, String>((ref, owner) async {
      final account = ref.watch(accountSessionProvider);
      if (!account.active || account.userId != owner) return const {};
      ref.watch(sessionRevisionProvider);
      final store = ref.watch(isarServiceProvider);
      final sessions = await completedSessions(
        store,
        userId: owner,
        through: clock.now(),
      );
      if (!account.active) return const {};
      final totals = <String, int>{};
      for (final session in sessions) {
        final taskId = session.taskId;
        if (taskId != null && taskId.isNotEmpty) {
          totals.update(
            taskId,
            (minutes) => minutes + session.durationMinutes,
            ifAbsent: () => session.durationMinutes,
          );
        }
      }
      return Map.unmodifiable(totals);
    });
