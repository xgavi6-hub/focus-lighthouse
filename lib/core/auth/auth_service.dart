import 'dart:async';

/// Lightweight representation of an authenticated user exposed by [AuthService].
class AuthUser {
  final String uid;
  final String? displayName;
  final String? email;
  final String? photoURL;
  final bool isAnonymous;

  const AuthUser({
    required this.uid,
    this.displayName,
    this.email,
    this.photoURL,
    this.isAnonymous = false,
  });
}

/// Abstract authentication service.
/// Implementations wrap Supabase Auth or a test double.
abstract class AuthService {
  /// Emits the current user on every auth state change.
  /// Emits `null` when signed out.
  Stream<AuthUser?> get authStateChanges;

  /// The currently signed-in user, or `null`.
  AuthUser? get currentUser;

  /// Signs in anonymously. Returns the new user.
  Future<AuthUser> signInAnonymously();

  /// Signs in with email and password. Throws on invalid credentials.
  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  });

  /// Creates a new account with email and password.
  Future<AuthUser> createAccountWithEmail({
    required String email,
    required String password,
  });

  /// Signs out and clears any cached credentials.
  Future<void> signOut();

  /// Release resources held by the service.
  void dispose();
}
