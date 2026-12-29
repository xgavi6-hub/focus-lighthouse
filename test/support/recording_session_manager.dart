import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lighthouse/core/domain/entities/focus_session_entity.dart';
import 'package:focus_lighthouse/core/services/fortress/fortress_session_manager.dart';

/// Record the focus UI's lock commands without starting a network connection.
class RecordingSessionManager extends Fake implements FortressSessionManager {
  final started = <String>[];
  final restored = <FocusSessionEntity>[];
  final updates = <(bool, int)>[];
  final ends = <SessionEndReason>[];
  int? minutes;
  Completer<void>? waitForStart;

  @override
  DateTime get nextStart => clock.now();

  @override
  Future<void> startSession({
    required String taskId,
    required int durationMinutes,
    required String deviceId,
    DateTime? startedAt,
  }) async {
    started.add(taskId);
    minutes = durationMinutes;
    await waitForStart?.future;
  }

  @override
  void restoreSession(FocusSessionEntity local) => restored.add(local);

  @override
  Future<void> updateTimer({
    required bool paused,
    required int remainingSeconds,
  }) async {
    updates.add((paused, remainingSeconds));
  }

  @override
  Future<void> endSession(SessionEndReason reason) async => ends.add(reason);
}
