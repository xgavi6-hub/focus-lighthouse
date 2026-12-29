import 'package:focus_lighthouse/core/providers/local_day_provider.dart';
import 'package:focus_lighthouse/core/services/cloud/account_sync_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/storage/isar_provider.dart';
import 'package:focus_lighthouse/features/stats/data/repository_impl/stats_repository_impl.dart';
import 'package:focus_lighthouse/features/stats/domain/entities/stats_entity.dart';
import 'package:focus_lighthouse/features/stats/domain/usecases/stats_use_case.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';

final statsRepositoryProvider = Provider<StatsRepositoryImpl>((ref) {
  final isarService = ref.watch(isarServiceProvider);
  return StatsRepositoryImpl(isarService);
});

final statsUseCaseProvider = Provider<StatsUseCase>((ref) {
  final repository = ref.watch(statsRepositoryProvider);
  return StatsUseCase(repository);
});

class StatsNotifier extends AsyncNotifier<StatsEntity> {
  @override
  Future<StatsEntity> build() async {
    final account = ref.watch(accountSessionProvider);
    ref.watch(sessionRevisionProvider);
    const empty = StatsEntity(
      todayFocusSeconds: 0,
      weekFocusSeconds: 0,
      monthFocusSeconds: 0,
      totalCompletedSessions: 0,
      averageFocusSeconds: 0,
      hourlyDistribution: {},
      streakDays: 0,
      dailyFocus: [],
      focusDaily: [],
      simpleDaily: [],
    );
    if (!account.active) return empty;
    ref.watch(localDayProvider);
    final useCase = ref.watch(statsUseCaseProvider);
    await ref.watch(initialPullProvider.future);
    if (!account.active) return empty;
    return useCase.getStats(userId: account.userId);
  }

  Future<void> refresh() async {
    final account = ref.read(accountSessionProvider);
    if (!account.active) return;
    await ref.read(cloudSyncServiceProvider).pullAll(account.userId);
    if (!account.active) return;
    ref.invalidateSelf();
    await future;
  }
}

final statsProvider = AsyncNotifierProvider<StatsNotifier, StatsEntity>(
  StatsNotifier.new,
);
