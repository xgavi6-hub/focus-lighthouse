import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/storage/account_preferences.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';

/// The goal is optional and local to the signed-in account/device.
class DailyFocusGoalNotifier extends StateNotifier<int?> {
  static const storageKey = 'daily_focus_goal_minutes';
  static const maxMinutes = 1440;

  final AccountPreferences _preferences;
  final AccountSession _account;
  Future<void> _writes = Future.value();

  DailyFocusGoalNotifier(this._preferences, this._account)
    : super(_load(_preferences));

  static bool validMinutes(int? minutes) =>
      minutes != null && minutes > 0 && minutes <= maxMinutes;

  static int? _load(AccountPreferences preferences) {
    final minutes = int.tryParse(preferences.read(storageKey) ?? '', radix: 10);
    return validMinutes(minutes) ? minutes : null;
  }

  Future<void> setTarget(int? minutes) {
    if (minutes != null && !validMinutes(minutes)) {
      return Future.error(ArgumentError.value(minutes, 'minutes'));
    }
    // Serialize writes; failing one save must not prevent future saves.
    final write = _writes.then((_) async {
      if (!mounted || !_account.active) return;
      try {
        final saved = minutes == null
            ? await _preferences.removeChecked(storageKey)
            : await _preferences.writeChecked(storageKey, minutes.toString());
        if (!saved) throw StateError('Daily goal was not saved');
      } catch (_) {
        // SharedPreferences optimistically updates its cache even on failure.
        try {
          await _preferences.reload();
        } catch (_) {}
        rethrow;
      }
      if (mounted && _account.active) state = minutes;
    });
    _writes = write.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return write;
  }
}

final dailyFocusGoalProvider =
    StateNotifierProvider<DailyFocusGoalNotifier, int?>((ref) {
      final account = ref.watch(accountSessionProvider);
      return DailyFocusGoalNotifier(
        AccountPreferences(
          ref.watch(sharedPreferencesProvider),
          account.userId,
        ),
        account,
      );
    });
