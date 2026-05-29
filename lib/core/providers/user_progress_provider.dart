import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:focus_lighthouse/core/domain/entities/user_progress.dart';

class UserProgressNotifier extends StateNotifier<UserProgress> {
  UserProgressNotifier() : super(const UserProgress()) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = UserProgress(
      currentXP: prefs.getInt('xp') ?? 0,
      currentLevel: prefs.getInt('level') ?? 1,
      totalFocusMinutes: prefs.getInt('focus_minutes') ?? 0,
      completedSessions: prefs.getInt('completed_sessions') ?? 0,
      streakDays: prefs.getInt('streak') ?? 0,
    );
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('xp', state.currentXP);
    await prefs.setInt('level', state.currentLevel);
    await prefs.setInt('focus_minutes', state.totalFocusMinutes);
    await prefs.setInt('completed_sessions', state.completedSessions);
    await prefs.setInt('streak', state.streakDays);
  }

  /// Called when a focus session completes normally.
  void addFocusSession({required int completedMinutes, required bool isFocusSession}) {
    // ignore: avoid_print
    print('[XP DEBUG] addFocusSession minutes=$completedMinutes isFocus=$isFocusSession');
    if (isFocusSession) {
      state = state.addXP(completedMinutes, streakDays: state.streakDays);
      // ignore: avoid_print
      print('[XP DEBUG] XP awarded, new total=${state.currentXP}');
    }
    _save();
  }

  void updateStreak(int days) {
    state = state.updateStreak(days);
    _save();
  }
}

final userProgressProvider =
    StateNotifierProvider<UserProgressNotifier, UserProgress>(
  (ref) => UserProgressNotifier(),
);
