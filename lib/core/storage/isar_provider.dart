import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/storage/isar_service.dart';

final isarServiceProvider = Provider<IsarService>((ref) {
  final service = IsarService();
  ref.onDispose(() async {
    await service.close();
  });
  return service;
});

final isarInitializedProvider = FutureProvider<void>((ref) async {
  final service = ref.watch(isarServiceProvider);
  await service.initialize();
});
