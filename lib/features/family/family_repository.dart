// features/family/family_repository.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../main.dart';
import '../auth/auth_repository.dart';

class FamilyRepository {
  Future<String> create(String name) async =>
      await supabase.rpc('create_family', params: {'family_name': name})
          as String;

  Future<String> join(String code) async =>
      await supabase.rpc('join_family', params: {'code': code.trim()})
          as String;

  /// Changes the family's currency code (display only; amounts are not
  /// converted). The database function allows only the family admin.
  Future<void> setCurrency(String familyId, String code) async {
    await supabase.rpc(
      'set_family_currency',
      params: {'fid': familyId, 'new_currency': code},
    );
  }

  /// Returns the first family of the current user, or null if none.
  Future<Map<String, dynamic>?> myFamily() async {
    final rows = await supabase.from('families').select().limit(1);
    return rows.isEmpty ? null : rows.first;
  }
}

final familyRepositoryProvider = Provider<FamilyRepository>(
  (ref) => FamilyRepository(),
);

/// The signed-in user's first family, or null if they have none (or are signed
/// out). Rebuilds when the signed-in user changes.
final myFamilyProvider = FutureProvider<Map<String, dynamic>?>((ref) {
  final userId =
      ref.watch(authStateProvider.select((s) => s.value?.session?.user.id)) ??
      supabase.auth.currentUser?.id;
  if (userId == null) return null;
  return ref.watch(familyRepositoryProvider).myFamily();
});
