import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focus_lighthouse/core/auth/auth_provider.dart';

final currentUserIdProvider = Provider<String>((ref) {
  final authState = ref.watch(authStateProvider);
  return authState.asData?.value?.uid ?? '';
});

/// A new lifetime for each sign-in, including A → sign out → A.
/// Async work must keep its original owner and discard late UI effects.
class AccountSession {
  AccountSession(this.userId);
  final String userId;
  bool _disposed = false;

  bool get active => !_disposed && userId.isNotEmpty;
}

final accountSessionProvider = Provider<AccountSession>((ref) {
  final session = AccountSession(ref.watch(currentUserIdProvider));
  ref.onDispose(() => session._disposed = true);
  return session;
});
