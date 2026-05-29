import '../entities/settings_entity.dart';
import '../repository/settings_repository.dart';

class SettingsUseCase {
  final SettingsRepository _repository;

  const SettingsUseCase(this._repository);

  Future<SettingsEntity> getSettings() => _repository.getSettings();
  Future<void> saveSettings(SettingsEntity settings) =>
      _repository.saveSettings(settings);
}
