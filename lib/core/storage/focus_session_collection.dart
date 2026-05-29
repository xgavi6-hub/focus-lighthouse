import 'package:isar_community/isar.dart';
import 'package:focus_lighthouse/core/domain/entities/timer_status.dart';

part 'focus_session_collection.g.dart';

@collection
class FocusSessionCollection {
  FocusSessionCollection({
    this.id = Isar.autoIncrement,
    required this.sessionId,
    this.taskId,
    this.durationMinutes = 25,
    this.remainingSeconds = 25 * 60,
    this.timerStatus = TimerStatus.idle,
    this.startedAt,
    this.pausedAt,
    this.completedAt,
    required this.userId,
  });

  Id id = Isar.autoIncrement;

  @Index(unique: true)
  late String sessionId;

  String? taskId;

  late int durationMinutes;

  late int remainingSeconds;

  @enumerated
  late TimerStatus timerStatus;

  DateTime? startedAt;

  DateTime? pausedAt;

  DateTime? completedAt;

  @Index()
  late String userId;
}
