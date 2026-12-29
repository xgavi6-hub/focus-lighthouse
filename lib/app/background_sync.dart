import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:focus_lighthouse/core/services/cloud/account_sync_provider.dart';
import 'package:focus_lighthouse/core/services/firebase/firebase_provider.dart';
import 'package:focus_lighthouse/features/task/presentation/providers/task_group_provider.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';

/// Only the signed-in shell owns realtime subscriptions and retry timers.
final backgroundSyncProvider = Provider.autoDispose<void>((ref) {
  final account = ref.watch(accountSessionProvider);
  if (!account.active) return;
  final uid = account.userId;
  final sync = ref.watch(cloudSyncServiceProvider);
  final groups = ref.watch(taskGroupProvider.notifier);
  final client = ref.watch(supabaseClientProvider);
  var disposed = false;
  var refreshing = false;
  var subscribed = false;

  Future<void> refresh() async {
    if (disposed || !account.active || refreshing) return;
    refreshing = true;
    try {
      await sync.pullAll(uid);
      if (!disposed && account.active) await groups.refresh();
    } finally {
      refreshing = false;
    }
  }

  final lifecycle = AppLifecycleListener(onResume: refresh);
  final retry = Timer.periodic(const Duration(seconds: 30), (timer) {
    if (disposed || !account.active || refreshing) return;
    // Periodic catch-up also covers an unavailable realtime publication.
    if (sync.needsCatchUp || timer.tick % 6 == 0) {
      unawaited(refresh());
    } else {
      unawaited(sync.pushPending(uid));
      if (groups.hasPending) unawaited(groups.pushPending());
    }
  });

  final channel = client.channel('account-sync-$uid');
  for (final table in ['tasks', 'focus_sessions', 'task_group_state']) {
    channel.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: table,
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'user_id',
        value: uid,
      ),
      callback: (event) async {
        if (disposed || !account.active) return;
        final row = event.newRecord;
        if (row['user_id'] != uid) return;
        switch (table) {
          case 'tasks':
            await sync.mergeTasks(uid, [row]);
          case 'focus_sessions':
            await sync.mergeSessions(uid, [row]);
          case 'task_group_state':
            final data = row['data'];
            if (data is Map<String, dynamic>) {
              groups.applyCloudState({
                ...data,
                '_updated_at': row['updated_at'],
              });
            }
        }
      },
    );
  }
  channel.subscribe((status, _) {
    if (status != RealtimeSubscribeStatus.subscribed) return;
    if (disposed || !account.active) return;
    if (subscribed || sync.needsCatchUp) unawaited(refresh());
    subscribed = true;
  });

  ref.onDispose(() {
    disposed = true;
    retry.cancel();
    lifecycle.dispose();
    client.removeChannel(channel);
  });
});
