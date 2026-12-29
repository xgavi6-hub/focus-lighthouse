import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lighthouse/core/services/ai/ai_streaming_response.dart';
import 'package:focus_lighthouse/core/services/diagnostics.dart';
import 'package:focus_lighthouse/core/services/firebase/fortress_sync_service_impl.dart';
import 'package:focus_lighthouse/features/fortress/data/repository_impl/fortress_repository_impl.dart';
import 'package:focus_lighthouse/features/fortress/presentation/providers/fortress_provider.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';
import 'package:focus_lighthouse/shared/widgets/app_error_widget.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Channel extends Fake implements RealtimeChannel {
  @override
  RealtimeChannel onPostgresChanges({
    required PostgresChangeEvent event,
    String? schema,
    String? table,
    PostgresChangeFilter? filter,
    required void Function(PostgresChangePayload payload) callback,
  }) => this;

  @override
  RealtimeChannel subscribe([
    void Function(RealtimeSubscribeStatus, Object?)? callback,
    Duration? timeout,
  ]) => this;
}

class _Realtime extends Fake implements RealtimeClient {}

class _Client extends Fake implements SupabaseClient {
  final http.Client httpClient;
  _Client(this.httpClient);
  @override
  SupabaseQueryBuilder from(String table) => SupabaseQueryBuilder(
    'https://test.invalid/$table',
    _Realtime(),
    schema: 'public',
    table: table,
    httpClient: httpClient,
    incrementId: 1,
    isolate: null,
  );
  @override
  RealtimeChannel channel(
    String name, {
    RealtimeChannelConfig opts = const RealtimeChannelConfig(),
  }) => _Channel();
  @override
  Future<String> removeChannel(RealtimeChannel channel) async => 'ok';
}

void main() {
  test('diagnostics omit raw exceptions and catch deferred failures', () async {
    final previous = debugPrint;
    final messages = <String>[];
    debugPrint = (String? message, {int? wrapWidth}) =>
        messages.add(message ?? '');
    try {
      await bestEffort('Reminder', () async {
        await Future<void>.delayed(Duration.zero);
        throw StateError('secret-token private-task');
      });
      expect(messages.single, contains('Reminder'));
      expect(messages.single, contains('StateError'));
      expect(messages.single, isNot(contains('secret-token')));
      expect(messages.single, isNot(contains('private-task')));
    } finally {
      debugPrint = previous;
    }
  });

  testWidgets('a retryable error never renders untrusted exception text', (
    tester,
  ) async {
    var attempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppErrorWidget(
            error: Exception('secret-token'),
            onRetry: () => attempts++,
          ),
        ),
      ),
    );
    expect(find.textContaining('secret-token'), findsNothing);
    await tester.tap(find.text('Retry'));
    expect(attempts, 1);
  });

  test('stream subscription failure reaches done instead of hanging', () async {
    final raw = Stream.value('text');
    await raw.drain<void>();
    final response = AiStreamingResponse<void>.fromRawStream(
      provider: 'test',
      requestId: 'test',
      rawStream: raw,
    );
    await expectLater(response.done, throwsStateError);
  });

  test('a malformed cumulative stream returns a controlled error', () async {
    final response = AiStreamingResponse<void>.fromRawStream(
      provider: 'test',
      requestId: 'test',
      rawStream: Stream.fromIterable(['private text', 'x']),
    );
    await expectLater(response.done, throwsFormatException);
  });

  testWidgets(
    'a failed lock poll preserves remote lock until a confirmed unlock',
    (tester) async {
      var calls = 0;
      final started = clock.now().toUtc();
      final client = _Client(
        MockClient((request) async {
          Object body = [];
          if (request.url.path.endsWith('/fortress_sessions')) {
            calls++;
            if (calls == 2) throw StateError('offline');
            body = [
              {
                'is_active': calls == 1,
                'started_by_device_id': 'other',
                'started_at': started.toIso8601String(),
                'duration_minutes': 20,
              },
            ];
          }
          return http.Response(
            jsonEncode(body),
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      final sync = FortressSyncServiceImpl(client: client);
      final c = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWithValue('A'),
          fortressRepositoryProvider.overrideWithValue(
            FortressRepositoryImpl(sync),
          ),
        ],
      );
      try {
        c.listen(fortressProvider, (_, _) {});
        await tester.pump();
        FortressState lock() => c.read(fortressProvider).requireValue;
        expect(lock().isLocked, isTrue);
        await tester.pump(const Duration(seconds: 15));
        expect(lock().isSynced, isFalse);
        expect(lock().isLocked, isTrue);
        expect(lock().remoteSession?.startedAt, started);
        expect(lock().remoteSession?.remainingAt(clock.now()), 20 * 60 - 15);
        await tester.pump(const Duration(seconds: 15));
        expect(lock().isSynced, isTrue);
        expect(lock().isLocked, isFalse);
      } finally {
        c.dispose();
        sync.dispose();
        client.httpClient.close();
      }
    },
  );
}
