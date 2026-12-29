import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/services/diagnostics.dart';
import 'package:focus_lighthouse/core/providers/fortress_bridge.dart';
import 'package:focus_lighthouse/core/services/firebase/firebase_provider.dart';
import 'package:focus_lighthouse/features/fortress/data/repository_impl/fortress_repository_impl.dart';
import 'package:focus_lighthouse/features/fortress/domain/entities/device_binding_entity.dart';
import 'package:focus_lighthouse/features/fortress/domain/entities/fortress_session_entity.dart';
import 'package:focus_lighthouse/features/fortress/domain/usecases/fortress_use_case.dart';
import 'package:focus_lighthouse/shared/providers/current_user_provider.dart';

// ── Providers ──

final fortressRepositoryProvider = Provider<FortressRepositoryImpl>((ref) {
  final syncService = ref.watch(fortressSyncServiceProvider);
  return FortressRepositoryImpl(syncService);
});

final fortressUseCaseProvider = Provider<FortressUseCase>((ref) {
  final repository = ref.watch(fortressRepositoryProvider);
  return FortressUseCase(repository);
});

// ── Device info ──

final currentDeviceIdProvider = StateProvider<String>((ref) {
  return DeviceBindingEntity.generateDeviceId();
});

final currentDeviceNameProvider = StateProvider<String>((ref) {
  return 'Device';
});

// ── Fortress state notifier ──

class FortressNotifier extends AsyncNotifier<FortressState> {
  @override
  Future<FortressState> build() async {
    final account = ref.watch(accountSessionProvider);
    final deviceId = ref.watch(currentDeviceIdProvider);
    var current = FortressState(currentDeviceId: deviceId);
    if (!account.active) return current;
    final useCase = ref.watch(fortressUseCaseProvider);
    final first = Completer<void>();
    var disposed = false;
    StreamSubscription<FortressSessionEntity?>? sessionSub;
    StreamSubscription<List<DeviceBindingEntity>>? deviceSub;

    // Register cleanup before waiting for the first server response.
    ref.onDispose(() {
      disposed = true;
      sessionSub?.cancel();
      deviceSub?.cancel();
      if (!first.isCompleted) first.complete();
    });

    void receive(FortressSessionEntity? session) {
      if (disposed || !account.active) return;
      if (first.isCompleted) current = state.asData?.value ?? current;
      current = current.copyWith(
        remoteSession: session,
        clearRemoteSession: session == null,
        lockStatus: FortressUseCase.computeLockStatus(
          session: session,
          currentDeviceId: deviceId,
          currentStatus: current.lockStatus,
        ),
        isSynced: true,
        lastSyncAt: DateTime.now(),
      );
      if (!first.isCompleted) {
        first.complete();
      } else {
        state = AsyncData(current);
      }
    }

    void unavailable(Object error) {
      if (disposed || !account.active) return;
      current = (state.asData?.value ?? current).copyWith(isSynced: false);
      if (!first.isCompleted) {
        first.complete();
      } else {
        state = AsyncData(current);
      }
    }

    try {
      sessionSub = useCase.watchActiveSession(account.userId).listen(
        receive, onError: unavailable,
        onDone: () {
          if (!first.isCompleted) first.complete();
        },
      );
    } catch (error) {
      unavailable(error);
    }
    try {
      deviceSub = useCase.watchBoundDevices(account.userId).listen((devices) {
        if (disposed || !account.active) return;
        current = (state.asData?.value ?? current).copyWith(boundDevices: devices);
        if (first.isCompleted) state = AsyncData(current);
      }, onError: (Object error) => reportFailure('Refresh bound devices', error));
    } catch (error) {
      reportFailure('Subscribe to bound devices', error);
    }

    await first.future;
    if (disposed || !account.active) return current;
    ref.read(fortressBridgeProvider.notifier).register(
      onFocusStarted: ({required taskId, required durationMinutes}) async {
        if (!disposed && account.active) {
          await onFocusStarted(taskId: taskId, durationMinutes: durationMinutes);
        }
      },
      onFocusEnded: () async {
        if (!disposed && account.active) await onFocusEnded();
      },
    );
    return current;
  }

  // ── Session control (called by focus provider when starting/ending focus) ──

  Future<void> onFocusStarted({
    required String taskId,
    required int durationMinutes,
  }) async {
    final useCase = ref.read(fortressUseCaseProvider);
    final account = ref.read(accountSessionProvider);
    if (!account.active) return;
    final userId = account.userId;
    final deviceId = ref.read(currentDeviceIdProvider);

    final session = FortressSessionEntity(
      isActive: true,
      startedByDeviceId: deviceId,
      startedAt: DateTime.now(),
      taskId: taskId,
      durationMinutes: durationMinutes,
    );

    try {
      await useCase.startSession(userId: userId, session: session);
    } catch (error) {
      reportFailure('Start remote lock', error);
    }
    // Overlay started by focus flow via fortressPlatformProvider
  }

  Future<void> onFocusEnded() async {
    final useCase = ref.read(fortressUseCaseProvider);
    final account = ref.read(accountSessionProvider);
    if (!account.active) return;
    final userId = account.userId;
    final session = state.asData?.value.remoteSession;
    if (session == null || !session.isActive ||
        session.startedByDeviceId != ref.read(currentDeviceIdProvider)) {
      return;
    }
    await useCase.endSession(userId: userId, session: session);
    // Overlay stopped by controller or focus flow via fortressPlatformProvider
  }

  // ── Device management ──

  Future<void> bindCurrentDevice({
    required String deviceName,
    required String platform,
  }) async {
    final useCase = ref.read(fortressUseCaseProvider);
    final account = ref.read(accountSessionProvider);
    if (!account.active) return;
    final userId = account.userId;
    final deviceId = ref.read(currentDeviceIdProvider);

    final device = DeviceBindingEntity(
      deviceId: deviceId,
      deviceName: deviceName,
      platform: platform,
      addedAt: DateTime.now(),
    );

    await useCase.bindDevice(userId: userId, device: device);
  }

  Future<void> unbindDevice({required String deviceId}) async {
    final useCase = ref.read(fortressUseCaseProvider);
    final account = ref.read(accountSessionProvider);
    if (!account.active) return;
    final userId = account.userId;

    await useCase.unbindDevice(userId: userId, deviceId: deviceId);
  }

  // ── Emergency unlock ──

  Future<void> emergencyUnlock({required String reason}) async {
    final useCase = ref.read(fortressUseCaseProvider);
    final account = ref.read(accountSessionProvider);
    if (!account.active) return;
    final userId = account.userId;
    final current = state.requireValue;

    // Request unlock from the locking device
    if (current.remoteSession?.startedByDeviceId != null) {
      await useCase.requestEmergencyUnlock(
        userId: userId,
        deviceId: current.remoteSession!.startedByDeviceId!,
        reason: reason,
      );
    }

    if (!account.active) return;
    // Temporarily unlock locally (re-read to avoid TOCTOU)
    state = AsyncData(state.requireValue.copyWith(
      lockStatus: FortressLockStatus.emergencyUnlocked,
    ));
  }

  void clearEmergencyUnlock() {
    if (state case AsyncData(:final value)) {
      if (value.isEmergencyUnlocked) {
        // Re-read to avoid TOCTOU with stream listeners
        final fresh = state.requireValue;
        state = AsyncData(fresh.copyWith(
          lockStatus: FortressUseCase.computeLockStatus(
            session: fresh.remoteSession,
            currentDeviceId: fresh.currentDeviceId,
            currentStatus: FortressLockStatus.idle,
          ),
        ));
      }
    }
  }
}

final fortressProvider =
    AsyncNotifierProvider<FortressNotifier, FortressState>(FortressNotifier.new);

// ── Derived providers ──

final isFortressLockedProvider = Provider<bool>((ref) {
  final fortress = ref.watch(fortressProvider);
  return fortress.asData?.value.isLocked ?? false;
});

final fortressConnectionStatusProvider = StreamProvider<bool>((ref) {
  final useCase = ref.watch(fortressUseCaseProvider);
  return useCase.connectionStatus;
});

// ── Fortress state ──

class FortressState {
  final String currentDeviceId;
  final FortressLockStatus lockStatus;
  final FortressSessionEntity? remoteSession;
  final List<DeviceBindingEntity> boundDevices;
  final bool isSynced;
  final DateTime? lastSyncAt;

  const FortressState({
    required this.currentDeviceId,
    this.lockStatus = FortressLockStatus.idle,
    this.remoteSession,
    this.boundDevices = const [],
    this.isSynced = false,
    this.lastSyncAt,
  });

  FortressState copyWith({
    String? currentDeviceId,
    FortressLockStatus? lockStatus,
    FortressSessionEntity? remoteSession,
    bool clearRemoteSession = false,
    List<DeviceBindingEntity>? boundDevices,
    bool? isSynced,
    DateTime? lastSyncAt,
  }) {
    return FortressState(
      currentDeviceId: currentDeviceId ?? this.currentDeviceId,
      lockStatus: lockStatus ?? this.lockStatus,
      remoteSession: clearRemoteSession ? null : remoteSession ?? this.remoteSession,
      boundDevices: boundDevices ?? this.boundDevices,
      isSynced: isSynced ?? this.isSynced,
      lastSyncAt: lastSyncAt ?? this.lastSyncAt,
    );
  }

  bool get isLocked =>
      lockStatus == FortressLockStatus.locked;

  bool get isEmergencyUnlocked =>
      lockStatus == FortressLockStatus.emergencyUnlocked;

  bool get hasActiveRemoteSession =>
      remoteSession != null && remoteSession!.isActive;

  int get boundDeviceCount => boundDevices.length;
}
