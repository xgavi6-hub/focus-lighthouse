import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lighthouse/core/domain/entities/timer_status.dart';
import 'package:focus_lighthouse/core/storage/focus_session_collection.dart';
import 'package:focus_lighthouse/core/storage/isar_service.dart';
import 'package:focus_lighthouse/features/stats/data/repository_impl/stats_repository_impl.dart';
import 'package:isar_community/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Db extends Fake implements IsarService {
  @override
  final Isar isar;
  _Db(this.isar);
}

void main() {
  if (Abi.current() != Abi.linuxX64 && Abi.current() != Abi.windowsX64) {
    test(
      'native goal and weekly statistics',
      () {},
      skip: 'Needs packaged desktop Isar library',
    );
    return;
  }
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'real goal/week metrics only count completed genuine focus for owner',
    () async {
      SharedPreferences.setMockInitialValues({});
      final config = File('.dart_tool/package_config.json').absolute;
      final packages =
          jsonDecode(config.readAsStringSync())['packages'] as List;
      final entry = packages.singleWhere(
        (p) => p['name'] == 'isar_community_flutter_libs',
      );
      final root = config.uri.resolve(entry['rootUri'] as String);
      final base = root.path.endsWith('/')
          ? root
          : root.replace(path: '${root.path}/');
      final library = Platform.isWindows
          ? 'windows/libisar.dll'
          : 'linux/libisar.so';
      await Isar.initializeIsarCore(
        libraries: {Abi.current(): File.fromUri(base.resolve(library)).path},
      );
      final dir = await Directory.systemTemp.createTemp('focus_week_review_');
      final isar = await Isar.open(
        [FocusSessionCollectionSchema],
        directory: dir.path,
        name: 'weekly-review',
      );
      addTearDown(() async {
        await isar.close(deleteFromDisk: true);
        await dir.delete(recursive: true);
      });
      final now = DateTime(2026, 1, 1, 12);
      FocusSessionCollection session(
        String id,
        DateTime date,
        int minutes, {
        bool focus = true,
        String owner = 'A',
        TimerStatus status = TimerStatus.completed,
      }) => FocusSessionCollection(
        sessionId: id,
        userId: owner,
        durationMinutes: minutes,
        timerStatus: status,
        startedAt: date.subtract(const Duration(hours: 6)),
        pausedAt: date.subtract(const Duration(hours: 2)),
        completedAt: date,
        isFocusSession: focus,
      );
      await isar.writeTxn(
        () => isar.focusSessionCollections.putAll([
          // A six-hour wall-clock span with pauses still earns just 25 minutes.
          session('today', DateTime(2026, 1, 1, 10), 25),
          session('this', DateTime(2025, 12, 29), 40),
          session('same elapsed previous week', DateTime(2025, 12, 25, 12), 15),
          session('later previous week', DateTime(2025, 12, 25, 13), 999),
          session('future', DateTime(2026, 1, 1, 13), 999),
          session('simple', now, 60, focus: false),
          session('another owner', now, 75, owner: 'B'),
          session('paused', now, 60, status: TimerStatus.paused),
          session('running', now, 60, status: TimerStatus.running),
          session('idle', now, 60, status: TimerStatus.idle),
        ]),
      );
      final result = await withClock(
        Clock.fixed(now),
        () => StatsRepositoryImpl(_Db(isar)).getStats(userId: 'A'),
      );
      final report = result.weeklyReport!;
      expect(result.todayFocusSeconds, 85 * 60); // existing combined stats
      expect(report.todayMinutes, 25);
      expect(report.thisWeekMinutes, 65);
      expect(report.previousWeekMinutes, 15);
      expect(report.thisWeekSessions, 2);
      expect(report.previousWeekSessions, 1);
      expect(report.thisWeekActiveDays, 2);
    },
  );
}
