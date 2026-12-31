import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:focus_lighthouse/core/storage/account_preferences.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';
import 'package:focus_lighthouse/core/storage/focus_interruption_history.dart';
import 'package:focus_lighthouse/core/domain/entities/focus_interruption.dart';
import 'package:focus_lighthouse/features/stats/presentation/providers/daily_focus_goal_provider.dart';

class _Storage extends Fake implements SharedPreferences {
  String? saved;
  bool accept = true;
  Completer<bool>? delayed;
  @override
  String? getString(String key) => saved;
  @override
  Future<bool> setString(String key, String value) async {
    final ok = await (delayed?.future ?? Future.value(accept));
    if (ok) saved = value;
    return ok;
  }

  @override
  Future<bool> remove(String key) async {
    if (accept) saved = null;
    return accept;
  }

  @override
  Future<void> reload() async {}
}

void main() {
  test(
    'goal remains at confirmed value after failed update or clear',
    () async {
      final store = _Storage();
      final goal = DailyFocusGoalNotifier(
        AccountPreferences(store, 'A'),
        AccountSession('A'),
      );
      await goal.setTarget(30);
      store.accept = false;
      await expectLater(goal.setTarget(60), throwsStateError);
      await expectLater(goal.setTarget(null), throwsStateError);
      expect(goal.state, 30);
      store.accept = true;
      await goal.setTarget(null);
      expect(goal.state, isNull);
    },
  );
  test('failed or superseded grant never enables AI sharing', () async {
    final store = _Storage();
    final h = FocusInterruptionNotifier(
      AccountPreferences(store, 'A'),
      AccountSession('A'),
    );
    await h.setEnabled(true);
    await h.record(
      FocusInterruption(
        sessionId: 'x',
        endedAt: DateTime(2026),
        plannedSeconds: 120,
        activeSeconds: 100,
      ),
    );
    store.accept = false;
    expect(await h.setShareTotalsWithAi(true), isFalse);
    expect(
      h.state.aiSummary(from: DateTime(2025), until: DateTime(2027)),
      isNull,
    );
    store.accept = true;
    final delayed = store.delayed = Completer<bool>();
    final grant = h.setShareTotalsWithAi(true);
    await Future<void>.delayed(Duration.zero);
    expect(h.state.shareTotalsWithAi, isFalse);
    final revoke = h.setShareTotalsWithAi(false);
    delayed.complete(true);
    await Future.wait([grant, revoke]);
    expect(h.state.shareTotalsWithAi, isFalse);
    expect(
      FocusInterruptionHistory.decode(store.saved).shareTotalsWithAi,
      isFalse,
    );
    expect(await h.setShareTotalsWithAi(true), isTrue);
    expect(h.state.shareTotalsWithAi, isTrue);
    store.delayed = null;
    store.accept = false;
    expect(await h.setShareTotalsWithAi(false), isFalse);
    expect(h.state.shareTotalsWithAi, isFalse);
  });
}
