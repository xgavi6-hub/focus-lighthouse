import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;
import 'package:focus_lighthouse/core/auth/auth_service.dart';

/// Supabase-backed implementation of [AuthService].
class AuthServiceImpl implements AuthService {
  final SupabaseClient _client;

  AuthServiceImpl({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  @override
  Stream<AuthUser?> get authStateChanges =>
      _client.auth.onAuthStateChange.map((event) => _mapUser(event.session?.user));

  @override
  AuthUser? get currentUser => _mapUser(_client.auth.currentUser);

  @override
  Future<AuthUser> signInAnonymously() async {
    final response = await _client.auth.signInAnonymously();
    final user = response.user;
    if (user == null) throw Exception('Anonymous sign-in failed');
    return _mapUser(user)!;
  }

  @override
  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final response = await _client.auth.signInWithPassword(
      email: email,
      password: password,
    );
    final user = response.user;
    if (user == null) throw Exception('Email sign-in failed');
    return _mapUser(user)!;
  }

  @override
  Future<AuthUser> createAccountWithEmail({
    required String email,
    required String password,
  }) async {
    final response = await _client.auth.signUp(
      email: email,
      password: password,
    );
    final user = response.user;
    if (user == null) throw Exception('Account creation failed');
    return _mapUser(user)!;
  }

  @override
  Future<void> signOut() async {
    await _client.auth.signOut();
  }

  @override
  void dispose() {}

  AuthUser? _mapUser(User? user) {
    if (user == null) return null;
    return AuthUser(
      uid: user.id,
      displayName: user.userMetadata?['full_name'] as String? ?? user.email,
      email: user.email,
      photoURL: user.userMetadata?['avatar_url'] as String?,
      isAnonymous: user.isAnonymous,
    );
  }
}
