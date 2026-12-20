import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../main.dart';

class AuthRepository {
  /// Returns true if the user is signed in right away. Returns false when the
  /// project requires email confirmation first (no session is issued yet).
  Future<bool> signUp(String email, String password, String name) async {
    final res = await supabase.auth.signUp(
      email: email,
      password: password,
      data: {'display_name': name},
    );
    return res.session != null;
  }

  Future<void> signIn(String email, String password) =>
      supabase.auth.signInWithPassword(email: email, password: password);

  Future<void> signOut() => supabase.auth.signOut();
}

final authStateProvider = StreamProvider<AuthState>(
  (ref) => supabase.auth.onAuthStateChange,
);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(),
);

/// The signed-in user's id, or null when signed out.
final currentUserIdProvider = Provider<String?>(
  (ref) =>
      ref.watch(authStateProvider.select((s) => s.value?.session?.user.id)) ??
      supabase.auth.currentUser?.id,
);

/// The signed-in user's email, or null when signed out.
final currentUserEmailProvider = Provider<String?>((ref) {
  ref.watch(authStateProvider);
  return supabase.auth.currentUser?.email;
});
