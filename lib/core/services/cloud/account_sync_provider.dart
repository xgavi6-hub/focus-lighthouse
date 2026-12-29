import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/services/cloud/cloud_data_service.dart';
import 'package:focus_lighthouse/core/services/cloud/cloud_sync_service.dart';
import 'package:focus_lighthouse/core/storage/isar_provider.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';

final cloudDataServiceProvider = Provider<CloudDataService>(
  (ref) => CloudDataService(),
);

// Visible data changes bump these counters. Acknowledging a pending write
// does not cause a list reload, and a refresh never triggers another pull.
final taskRevisionProvider = StateProvider<int>((ref) => 0);
final sessionRevisionProvider = StateProvider<int>((ref) => 0);

final cloudSyncServiceProvider = Provider<CloudSyncService>((ref) {
  final account = ref.watch(accountSessionProvider);
  final sync = CloudSyncService(
    ref.watch(isarServiceProvider),
    ref.watch(cloudDataServiceProvider),
  );
  sync.onTasksChanged = () {
    if (account.active) ref.read(taskRevisionProvider.notifier).state++;
  };
  sync.onSessionsChanged = () {
    if (account.active) ref.read(sessionRevisionProvider.notifier).state++;
  };
  ref.onDispose(sync.dispose);
  return sync;
});

/// The shell, stats and lighthouse share one initial pull per login.
final initialPullProvider = FutureProvider<void>((ref) async {
  final session = ref.watch(accountSessionProvider);
  if (!session.active) return;
  await ref.watch(cloudSyncServiceProvider).pullAll(session.userId);
});
