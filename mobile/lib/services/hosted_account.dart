import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SecureSessionStorage extends LocalStorage {
  const SecureSessionStorage(this.projectHost);
  final String projectHost;
  static const _storage = FlutterSecureStorage();
  String get _key => 'smartsol-hosted-session-$projectHost';

  @override
  Future<void> initialize() async {}
  @override
  Future<String?> accessToken() => _storage.read(key: _key);
  @override
  Future<bool> hasAccessToken() => _storage.containsKey(key: _key);
  @override
  Future<void> persistSession(String value) =>
      _storage.write(key: _key, value: value);
  @override
  Future<void> removePersistedSession() => _storage.delete(key: _key);
}

class HostedAccount {
  HostedAccount(this._auth);
  final GoTrueClient _auth;

  bool get signedIn => userId != null;
  String? get userId => _auth.currentSession?.user.id;
  Stream<AuthState> get changes => _auth.onAuthStateChange;
  Future<AuthResponse>? _refresh;

  Future<String?> accessToken() async {
    final session = _auth.currentSession;
    if (session == null || session.expiresAt == null) return null;
    if (!session.isExpired) return session.accessToken;
    final refresh = _refresh ??= _auth.refreshSession();
    try {
      final renewed = (await refresh).session;
      final current = _auth.currentSession;
      if (renewed == null ||
          renewed.isExpired ||
          current?.accessToken != renewed.accessToken ||
          renewed.user.id != session.user.id) {
        return null;
      }
      return renewed.accessToken;
    } finally {
      if (identical(_refresh, refresh)) _refresh = null;
    }
  }

  Future<void> signIn(String email, String password) async {
    await _auth.signInWithPassword(email: email, password: password);
  }

  Future<bool> signUp(String email, String password) async {
    final result = await _auth.signUp(email: email, password: password);
    return result.session != null;
  }

  Future<void> signOut() async {
    // Let any ongoing refresh settle before clearing the current session.
    try {
      await _refresh;
    } catch (_) {
      // A failed refresh does not prevent local sign-out.
    }
    await _auth.signOut(scope: SignOutScope.local);
  }
}
