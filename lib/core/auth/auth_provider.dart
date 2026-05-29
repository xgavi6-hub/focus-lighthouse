import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/auth/auth_service.dart';
import 'package:focus_lighthouse/core/auth/auth_service_impl.dart';
import 'package:focus_lighthouse/core/auth/user_profile.dart';

final authServiceProvider = Provider<AuthService>((ref) {
  final service = AuthServiceImpl();
  ref.onDispose(() => service.dispose());
  return service;
});

/// Emits [AuthService.currentUser] immediately (avoiding infinite loading),
/// then follows with live [AuthService.authStateChanges].
final authStateProvider = StreamProvider<AuthUser?>((ref) async* {
  final service = ref.watch(authServiceProvider);
  yield service.currentUser;
  yield* service.authStateChanges;
});

final currentUserProfileProvider = Provider<UserProfile?>((ref) {
  final authState = ref.watch(authStateProvider).valueOrNull;
  if (authState == null) return null;
  return UserProfile.fromAuthUser(authState);
});
