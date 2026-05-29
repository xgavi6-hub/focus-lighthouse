import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
  StreamSubscription<FortressSessionEntity?>? _sessionSub;
  StreamSubscription<List<DeviceBindingEntity>>? _deviceSub;

  @override
  Future<FortressState> build() async {
    final useCase = ref.watch(fortressUseCaseProvider);
    final userId = ref.watch(currentUserIdProvider);
    final deviceId = ref.watch(currentDeviceIdProvider);

    _sessionSub?.cancel();
    _deviceSub?.cancel();

    // ── Wait for first emission so initial state is correct ──
    FortressSessionEntity? initialSession;
    // ignore: avoid_print
    print('[STREAM] FortressNotifier subscribing to watchActiveSession');
    try {
      final sessionStream = useCase.watchActiveSession(userId);
      initialSession = await sessionStream.first;
      // ignore: avoid_print
      print('[FORTRESS INIT] first session: active=${initialSession?.isActive}');
    } catch (e, st) {
      // ignore: avoid_print
      print('[STREAM FAIL] watchActiveSession initial fetch');
      // ignore: avoid_print
      print(e);
      // ignore: avoid_print
      print(st);
    }

    // Clear stale session from previous app kill
    final sess = initialSession;
    if (sess != null && sess.isActive && sess.startedByDeviceId != deviceId) {
      try { await useCase.endSession(userId: userId); } catch (_) {}
      initialSession = null;
    }

    final initialLock = FortressUseCase.computeLockStatus(
      session: initialSession,
      currentDeviceId: deviceId,
      currentStatus: FortressLockStatus.idle,
    );
    state = AsyncData(FortressState(
      currentDeviceId: deviceId,
      lockStatus: initialLock,
      remoteSession: initialSession,
      isSynced: true,
      lastSyncAt: DateTime.now(),
    ));

    // ── Listen for remote session changes ──
    try {
      _sessionSub = useCase.watchActiveSession(userId).listen((session) {
        // ignore: avoid_print
        print('[FORTRESS REALTIME] Session changed — active=${session?.isActive}');
        final current = state.valueOrNull ??
            FortressState(currentDeviceId: deviceId);
        final lockStatus = FortressUseCase.computeLockStatus(
          session: session,
          currentDeviceId: deviceId,
          currentStatus: current.lockStatus,
        );
        state = AsyncData(current.copyWith(
          remoteSession: session,
          lockStatus: lockStatus,
          isSynced: true,
          lastSyncAt: DateTime.now(),
        ));
        // Overlay show/hide handled by FortressOverlayController
      });
      // ignore: avoid_print
      print('[STREAM OK] watchActiveSession');
    } catch (e, st) {
      // ignore: avoid_print
      print('[STREAM FAIL] watchActiveSession listen');
      // ignore: avoid_print
      print(e);
      // ignore: avoid_print
      print(st);
    }

    // ── Device list ──
    try {
      _deviceSub = useCase.watchBoundDevices(userId).listen((devices) {
        if (state is AsyncData) {
          state = AsyncData(state.requireValue.copyWith(boundDevices: devices));
        }
      });
    } catch (e) {
      // ignore: avoid_print
      print('[STREAM FAIL] watchBoundDevices');
    }

    ref.onDispose(() {
      _sessionSub?.cancel();
      _deviceSub?.cancel();
    });

    ref.read(fortressBridgeProvider.notifier).register(
      onFocusStarted: ({
        required String taskId,
        required int durationMinutes,
      }) async {
        await onFocusStarted(taskId: taskId, durationMinutes: durationMinutes);
      },
      onFocusEnded: () async {
        await onFocusEnded();
      },
    );

    return state.requireValue;
  }

  // ── Session control (called by focus provider when starting/ending focus) ──

  Future<void> onFocusStarted({
    required String taskId,
    required int durationMinutes,
  }) async {
    // ignore: avoid_print
    print('[FORTRESS] onFocusStarted called taskId=$taskId duration=$durationMinutes');
    final useCase = ref.read(fortressUseCaseProvider);
    final userId = ref.read(currentUserIdProvider);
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
      // ignore: avoid_print
      print('[FORTRESS] startSession SUCCESS — wrote to Supabase');
    } catch (e, st) {
      // ignore: avoid_print
      print('[FORTRESS] startSession FAILED: $e');
      // ignore: avoid_print
      print(st);
    }
    // Overlay started by focus flow via fortressPlatformProvider
  }

  Future<void> onFocusEnded() async {
    final useCase = ref.read(fortressUseCaseProvider);
    final userId = ref.read(currentUserIdProvider);
    await useCase.endSession(userId: userId);
    // Overlay stopped by controller or focus flow via fortressPlatformProvider
  }

  // ── Device management ──

  Future<void> bindCurrentDevice({
    required String deviceName,
    required String platform,
  }) async {
    final useCase = ref.read(fortressUseCaseProvider);
    final userId = ref.read(currentUserIdProvider);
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
    final userId = ref.read(currentUserIdProvider);

    await useCase.unbindDevice(userId: userId, deviceId: deviceId);
  }

  // ── Emergency unlock ──

  Future<void> emergencyUnlock({required String reason}) async {
    final useCase = ref.read(fortressUseCaseProvider);
    final userId = ref.read(currentUserIdProvider);
    final current = state.requireValue;

    // Request unlock from the locking device
    if (current.remoteSession?.startedByDeviceId != null) {
      await useCase.requestEmergencyUnlock(
        userId: userId,
        deviceId: current.remoteSession!.startedByDeviceId!,
        reason: reason,
      );
    }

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
  return fortress.valueOrNull?.isLocked ?? false;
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
    List<DeviceBindingEntity>? boundDevices,
    bool? isSynced,
    DateTime? lastSyncAt,
  }) {
    return FortressState(
      currentDeviceId: currentDeviceId ?? this.currentDeviceId,
      lockStatus: lockStatus ?? this.lockStatus,
      remoteSession: remoteSession ?? this.remoteSession,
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
