import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lighthouse/core/services/cloud/cloud_data_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Auth extends Fake implements GoTrueClient {
  @override
  User? currentUser = const User(
    id: 'A',
    appMetadata: {},
    userMetadata: {},
    aud: 'authenticated',
    createdAt: '',
  );
}

class _Client extends Fake implements SupabaseClient {
  @override
  final _Auth auth = _Auth();
  final SupabaseClient delegate;
  _Client(http.Client httpClient)
    : delegate = SupabaseClient(
        'https://test.invalid',
        'fake',
        httpClient: httpClient,
      );
  @override
  PostgrestFilterBuilder<T> rpc<T>(
    String fn, {
    Map<String, dynamic>? params,
    dynamic get = false,
  }) => delegate.rpc<T>(fn, params: params, get: get);

  @override
  SupabaseQueryBuilder from(String table) => delegate.from(table);
}

http.Response _json(http.Request request, Object value) => http.Response(
  jsonEncode(value),
  200,
  request: request,
  headers: {'content-type': 'application/json'},
);

void main() {
  test(
    'seed creation sends only identifiers and calendar date under original owner',
    () async {
      var calls = 0;
      final client = _Client(
        MockClient((request) async {
          calls++;
          expect(request.url.path, endsWith('/rpc/create_task_successor'));
          expect(jsonDecode(request.body), {
            'p_owner': 'A',
            'p_parent': 'P',
            'p_id': 'C',
            'p_due': '2027-01-02',
          });
          return _json(request, {
            'child': {'id': 'C', 'user_id': 'A'},
          });
        }),
      );
      addTearDown(client.delegate.dispose);
      final cloud = CloudDataService(client: client);
      final result = await cloud.createTaskSuccessor(
        'A',
        'P',
        'C',
        '2027-01-02',
      );
      expect(result['child']['id'], 'C');
      await expectLater(
        cloud.createTaskSuccessor('B', 'P', 'C', '2027-01-02'),
        throwsA(isA<AccountChanged>()),
      );
      expect(calls, 1);
    },
  );

  test(
    'fetches a second page by ID and keeps the owner filter on every page',
    () async {
      var calls = 0;
      final client = _Client(
        MockClient((request) async {
          final params = request.url.queryParameters;
          expect(params['user_id'], 'eq.A');
          expect(params['order'], startsWith('id.asc'));
          calls++;
          if (calls == 1) {
            return _json(
              request,
              List.generate(
                500,
                (i) => {'id': i.toString().padLeft(3, '0'), 'user_id': 'A'},
              ),
            );
          }
          expect(params['id'], 'gt.499');
          return _json(request, [
            {'id': '500', 'user_id': 'A'},
          ]);
        }),
      );
      addTearDown(client.delegate.dispose);
      final rows = await CloudDataService(client: client).fetchTasks('A');
      expect(rows.length, 501);
      expect(calls, 2);
    },
  );

  test(
    'a skipped upsert reads the winning row under the original account',
    () async {
      final client = _Client(
        MockClient((request) async {
          if (request.method == 'POST') {
            expect(
              request.headers['Prefer'],
              contains('return=representation'),
            );
            return _json(request, []);
          }
          expect(request.url.queryParameters['user_id'], 'eq.A');
          expect(request.url.queryParameters['id'], 'eq.T');
          return _json(request, {'id': 'T', 'user_id': 'A', 'title': 'winner'});
        }),
      );
      addTearDown(client.delegate.dispose);
      final cloud = CloudDataService(client: client);
      await expectLater(
        cloud.upsertTask({'id': 'T', 'user_id': 'A', 'title': 'late'}),
        throwsA(
          isA<CloudConflict>().having(
            (e) => e.current['title'],
            'title',
            'winner',
          ),
        ),
      );
    },
  );

  test('a login change blocks retries before any request is sent', () async {
    final client = _Client(MockClient((_) async => fail('unexpected request')));
    addTearDown(client.delegate.dispose);
    final cloud = CloudDataService(client: client);
    client.auth.currentUser = null;
    await expectLater(
      cloud.upsertTask({'id': 'T', 'user_id': 'A'}),
      throwsA(isA<AccountChanged>()),
    );
    await expectLater(cloud.fetchSessions('A'), throwsA(isA<AccountChanged>()));
  });
}
