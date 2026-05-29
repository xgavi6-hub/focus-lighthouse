import '../entities/stats_entity.dart';
import '../repository/stats_repository.dart';

class StatsUseCase {
  final StatsRepository _repository;

  const StatsUseCase(this._repository);

  Future<StatsEntity> getStats({required String userId}) {
    return _repository.getStats(userId: userId);
  }
}
