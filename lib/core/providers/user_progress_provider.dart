import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/domain/entities/user_progress.dart';
import 'package:focus_lighthouse/core/storage/account_preferences.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';

class UserProgressNotifier extends StateNotifier<UserProgress> {
  UserProgressNotifier(this._prefs) : super(_load(_prefs));
  final AccountPreferences _prefs;

  static UserProgress _load(AccountPreferences prefs) {
    // Legacy device-wide XP has no reliable owner. Leave it untouched.
    final raw = prefs.read('progress');
    if (raw == null) return const UserProgress();
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      return UserProgress(
        currentXP: data['xp'] as int,
        currentLevel: data['level'] as int,
        totalFocusMinutes: data['focus_minutes'] as int,
        completedSessions: data['completed_sessions'] as int,
        streakDays: data['streak'] as int,
      );
    } on FormatException {
      return const UserProgress();
    } on TypeError {
      return const UserProgress();
    }
  }

  void _save() {
    _prefs.write(
      'progress',
      jsonEncode({
        'xp': state.currentXP,
        'level': state.currentLevel,
        'focus_minutes': state.totalFocusMinutes,
        'completed_sessions': state.completedSessions,
        'streak': state.streakDays,
      }),
    );
  }

  void addFocusSession({
    required int completedMinutes,
    required bool isFocusSession,
  }) {
    if (!mounted || !isFocusSession || _prefs.userId.isEmpty) return;
    state = state.addXP(completedMinutes, streakDays: state.streakDays);
    _save();
  }

  void updateStreak(int days) {
    if (!mounted || _prefs.userId.isEmpty) return;
    state = state.updateStreak(days);
    _save();
  }
}

final userProgressProvider =
    StateNotifierProvider<UserProgressNotifier, UserProgress>((ref) {
      return UserProgressNotifier(
        AccountPreferences(
          ref.watch(sharedPreferencesProvider),
          ref.watch(currentUserIdProvider),
        ),
      );
    });
