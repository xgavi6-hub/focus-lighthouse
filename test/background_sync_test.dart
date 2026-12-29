import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_lighthouse/app/background_sync.dart';
import 'package:focus_lighthouse/core/services/cloud/account_sync_provider.dart';
import 'package:focus_lighthouse/core/services/cloud/cloud_data_service.dart';
import 'package:focus_lighthouse/core/services/cloud/cloud_sync_service.dart';
import 'package:focus_lighthouse/core/services/firebase/firebase_provider.dart';
import 'package:focus_lighthouse/core/storage/account_preferences.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Channel extends Fake implements RealtimeChannel {
  late void Function(RealtimeSubscribeStatus, Object?) status;
  final callbacks = <String, void Function(PostgresChangePayload)>{};

  @override
  RealtimeChannel onPostgresChanges({
    required PostgresChangeEvent event,
    String? schema,
    String? table,
    PostgresChangeFilter? filter,
    required void Function(PostgresChangePayload payload) callback,
  }) {
    callbacks[table!] = callback;
    return this;
  }

  @override
  RealtimeChannel subscribe([
    void Function(RealtimeSubscribeStatus, Object?)? callback,
    Duration? timeout,
  ]) {
    status = callback!;
    return this;
  }

  void emit(String uid) {
    callbacks['tasks']!(
      PostgresChangePayload(
        schema: 'public',
        table: 'tasks',
        commitTimestamp: DateTime.now(),
        eventType: PostgresChangeEvent.update,
        newRecord: {'user_id': uid, 'id': 'T'},
        oldRecord: {},
        errors: null,
      ),
    );
  }
}

class _Client extends Fake implements SupabaseClient {
  final live = _Channel();
  int removed = 0;
  @override
  RealtimeChannel channel(
    String name, {
    RealtimeChannelConfig opts = const RealtimeChannelConfig(),
  }) => live;
  @override
  Future<String> removeChannel(RealtimeChannel channel) async {
    removed++;
    return 'ok';
  }
}

class _Cloud extends Fake implements CloudDataService {
  @override
  Future<CloudRow?> fetchGroupState(String userId) async => null;
}

class _Sync extends Fake implements CloudSyncService {
  int pulls = 0;
  int retries = 0;
  int changes = 0;
  @override
  bool needsCatchUp = true;
  @override
  Future<void> pullAll(String userId) async {
    needsCatchUp = false;
    pulls++;
  }

  @override
  Future<void> pushPending(String uid) async {
    retries++;
  }

  @override
  Future<void> mergeTasks(String uid, List<CloudRow> rows) async {
    changes++;
  }
}

void main() {
  testWidgets(
    'offline start, retry timer, reconnect and cancellation at logout',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final sync = _Sync();
      final client = _Client();
      final uid = StateProvider((ref) => 'A');
      final c = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => ref.watch(uid)),
          sharedPreferencesProvider.overrideWithValue(prefs),
          cloudDataServiceProvider.overrideWithValue(_Cloud()),
          cloudSyncServiceProvider.overrideWithValue(sync),
          supabaseClientProvider.overrideWithValue(client),
        ],
      );
      addTearDown(c.dispose);
      c.listen(backgroundSyncProvider, (_, _) {});
      final live = client.live;
      expect(
        live.callbacks.keys,
        containsAll(['tasks', 'focus_sessions', 'task_group_state']),
      );
      live.status(RealtimeSubscribeStatus.subscribed, null);
      await tester.pump();
      expect(sync.pulls, 1);
      live.emit('other');
      live.emit('A');
      expect(sync.changes, 1);
      await tester.pump(const Duration(seconds: 30));
      expect(sync.retries, 1);
      live.status(RealtimeSubscribeStatus.subscribed, null);
      await tester.pump();
      expect(sync.pulls, 2);

      c.read(uid.notifier).state = '';
      // Standalone Riverpod containers schedule refresh on the next event turn.
      await tester.pump(const Duration(milliseconds: 1));
      expect(client.removed, 1);
      live.emit('A');
      live.status(RealtimeSubscribeStatus.subscribed, null);
      await tester.pump(const Duration(minutes: 4));
      expect([sync.retries, sync.pulls, sync.changes], [1, 2, 1]);
    },
  );
}
