import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/services/cloud/cloud_sync_service.dart';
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
    final userId = ref.watch(currentUserIdProvider);
    final isar = ref.read(isarServiceProvider);
    await CloudSyncService(isar).pullAll(userId);
    final useCase = ref.watch(statsUseCaseProvider);
    return useCase.getStats(userId: userId);
  }

  Future<void> refresh() async {
    final userId = ref.read(currentUserIdProvider);
    final isar = ref.read(isarServiceProvider);
    await CloudSyncService(isar).pullAll(userId);
    ref.invalidateSelf();
    await future;
  }
}

final statsProvider =
    AsyncNotifierProvider<StatsNotifier, StatsEntity>(StatsNotifier.new);
