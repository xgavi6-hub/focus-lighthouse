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
    this.checkpointAt,
    this.completedAt,
    this.isFocusSession,
    this.keepTaskOpen,
    this.pendingSync = false,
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

  /// Local capture time for [remainingSeconds]. Null on legacy rows which
  /// cannot be distinguished from sessions abandoned before this migration.
  DateTime? checkpointAt;

  DateTime? completedAt;

  bool? isFocusSession;

  /// Local checkpoint preference. Missing on legacy or cloud sessions;
  /// only an explicit true suppresses automatic task completion.
  bool? keepTaskOpen;

  late bool pendingSync;

  @Index()
  late String userId;
}
