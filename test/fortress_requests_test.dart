import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lighthouse/core/domain/entities/fortress_lock_status.dart';
import 'package:focus_lighthouse/core/domain/entities/fortress_session_entity.dart';
import 'package:focus_lighthouse/core/services/firebase/fortress_sync_service_impl.dart';
import 'package:focus_lighthouse/core/services/fortress/device_identity.dart';
import 'package:focus_lighthouse/features/fortress/domain/usecases/fortress_use_case.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'relaunch reuses installation identity and recognizes its own lock',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final id = await loadFortressDeviceId(prefs);
      await prefs.reload();
      final restored = await loadFortressDeviceId(prefs);
      expect(restored, id);
      expect(
        FortressUseCase.computeLockStatus(
          session: FortressSessionEntity(isActive: true, startedByDeviceId: id),
          currentDeviceId: restored,
          currentStatus: FortressLockStatus.idle,
        ),
        FortressLockStatus.idle,
      );
      SharedPreferences.setMockInitialValues({});
      expect(
        await loadFortressDeviceId(await SharedPreferences.getInstance()),
        isNot(id),
      );
    },
  );

  test(
    'real PostgREST requests restrict heartbeats and release to one lock generation',
    () async {
      final calls = <http.Request>[];
      final client = SupabaseClient(
        'https://test.invalid',
        'fake',
        httpClient: MockClient((request) async {
          calls.add(request);
          return http.Response('', 204, request: request);
        }),
      );
      addTearDown(client.dispose);
      final sync = FortressSyncServiceImpl(client: client);
      addTearDown(sync.dispose);
      final start = DateTime.parse(
        '2026-12-27T06:30:00.123456+08:00',
      ).toLocal();
      final session = FortressSessionEntity(
        isActive: true,
        startedAt: start,
        startedByDeviceId: 'device_a',
        taskId: 't',
        durationMinutes: 25,
      );
      await sync.startSession(userId: 'a', session: session);
      await sync.heartbeat(userId: 'a', session: session);
      await sync.endSession(userId: 'a', session: session);
      expect(calls.map((c) => c.method), ['POST', 'PATCH', 'PATCH']);
      const timestamp = '2026-12-26T22:30:00.123456Z';
      expect(jsonDecode(calls.first.body)['started_at'], timestamp);
      for (final call in calls.skip(1)) {
        expect(call.url.path, endsWith('/fortress_sessions'));
        expect(call.url.queryParameters, containsPair('user_id', 'eq.a'));
        expect(
          call.url.queryParameters,
          containsPair('started_by_device_id', 'eq.device_a'),
        );
        expect(
          call.url.queryParameters,
          containsPair('started_at', 'eq.$timestamp'),
        );
        expect(call.url.queryParameters, containsPair('is_active', 'eq.true'));
      }
      expect(jsonDecode(calls[1].body).keys, ['heartbeat_at']);
      expect(jsonDecode(calls[2].body)['is_active'], isFalse);
      await expectLater(
        sync.endSession(userId: 'a', session: const FortressSessionEntity()),
        throwsStateError,
      );
      expect(calls, hasLength(3));
    },
  );

  test(
    'expired or incomplete remote locks never become a default 25 minute lock',
    () async {
      final now = DateTime.utc(2026, 12, 26, 22, 30);
      final data = <String, dynamic>{
        'is_active': true,
        'started_by_device_id': 'device_a',
        'duration_minutes': 2,
        'started_at': now
            .subtract(const Duration(seconds: 90))
            .toIso8601String(),
        'heartbeat_at': now.toIso8601String(),
      };
      final client = SupabaseClient(
        'https://test.invalid',
        'fake',
        httpClient: MockClient(
          (request) async => http.Response(
            jsonEncode([data]),
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );
      addTearDown(client.dispose);
      final sync = FortressSyncServiceImpl(client: client);
      addTearDown(sync.dispose);
      await withClock(Clock.fixed(now), () async {
        expect((await sync.getActiveSession('a'))?.remainingAt(now), 30);
        data['heartbeat_at'] = now
            .subtract(const Duration(seconds: 40))
            .toIso8601String();
        expect(await sync.getActiveSession('a'), isNull);
        data['heartbeat_at'] = now.toIso8601String();
        data['started_at'] = now
            .subtract(const Duration(seconds: 120))
            .toIso8601String();
        expect(await sync.getActiveSession('a'), isNull);
        data['started_at'] = null;
        expect(await sync.getActiveSession('a'), isNull);
        data['is_active'] = false;
        expect((await sync.getActiveSession('a'))?.isActive, isFalse);
      });
    },
  );
  test(
    'a paused remote record survives its original deadline and resumes from the sample',
    () async {
      final start = DateTime.utc(2026, 12, 25);
      var now = start.add(const Duration(seconds: 150));
      final sample = <String, dynamic>{
        'lock_id': 'device_a:${start.microsecondsSinceEpoch}',
        'sampled_at': start.add(const Duration(seconds: 90)).toIso8601String(),
        'remaining_seconds': 30,
        'paused': true,
      };
      final row = <String, dynamic>{
        'is_active': true,
        'started_by_device_id': 'device_a',
        'duration_minutes': 2,
        'started_at': start.toIso8601String(),
        'heartbeat_at': now.toIso8601String(),
        'timer_state': sample,
      };
      final client = SupabaseClient(
        'https://test.invalid',
        'fake',
        httpClient: MockClient(
          (request) async => http.Response(
            jsonEncode([row]),
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );
      addTearDown(client.dispose);
      final sync = FortressSyncServiceImpl(client: client);
      addTearDown(sync.dispose);
      await withClock(Clock(() => now), () async {
        expect((await sync.getActiveSession('a'))?.remainingAt(now), 30);
        sample['paused'] = false;
        sample['sampled_at'] = now.toIso8601String();
        now = now.add(const Duration(seconds: 7));
        expect((await sync.getActiveSession('a'))?.remainingAt(now), 23);
        sample['lock_id'] = 'old-lock';
        expect(await sync.getActiveSession('a'), isNull);
        sample['lock_id'] = 'device_a:${start.microsecondsSinceEpoch}';
        sample['remaining_seconds'] = 9999;
        expect(await sync.getActiveSession('a'), isNull);
        sample['remaining_seconds'] = 30;
        sample['paused'] = true;
        now = now.add(const Duration(minutes: 1));
        expect(await sync.getActiveSession('a'), isNull);
      });
    },
  );

  for (final migrated in [true, false]) {
    test(
      'clock updates use the active lock filter and retain legacy heartbeats, migrated=$migrated',
      () async {
        final calls = <http.Request>[];
        final client = SupabaseClient(
          'https://test.invalid',
          'fake',
          httpClient: MockClient((request) async {
            calls.add(request);
            if (!migrated && jsonDecode(request.body)['timer_state'] != null) {
              return http.Response(
                jsonEncode({
                  'message': 'missing column timer_state',
                  'code': 'PGRST204',
                }),
                400,
                request: request,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response('', 204, request: request);
          }),
        );
        addTearDown(client.dispose);
        final sync = FortressSyncServiceImpl(client: client);
        addTearDown(sync.dispose);
        final now = DateTime.utc(2026, 12, 25);
        final lock = FortressSessionEntity(
          isActive: true,
          startedByDeviceId: 'owner',
          startedAt: now.subtract(const Duration(seconds: 90)),
          durationMinutes: 2,
          timerSample: (sampledAt: now, remainingSeconds: 30, paused: true),
        );
        await sync.heartbeat(userId: 'a', session: lock);
        final body = jsonDecode(calls.first.body);
        expect(body['timer_state'], {
          'lock_id': lock.lockId,
          'sampled_at': now.toIso8601String(),
          'remaining_seconds': 30,
          'paused': true,
        });
        for (final request in calls) {
          expect(
            request.url.queryParameters['started_at'],
            'eq.${lock.startedAt!.toIso8601String()}',
          );
          expect(
            request.url.queryParameters['started_by_device_id'],
            'eq.owner',
          );
          expect(request.url.queryParameters['is_active'], 'eq.true');
          expect(request.url.queryParameters['user_id'], 'eq.a');
        }
        expect(calls, hasLength(migrated ? 1 : 2));
        if (!migrated) {
          expect(jsonDecode(calls.last.body).keys, ['heartbeat_at']);
          await sync.heartbeat(userId: 'a', session: lock);
          expect(calls, hasLength(3));
          expect(jsonDecode(calls.last.body).keys, ['heartbeat_at']);
        }
      },
    );
  }
}
