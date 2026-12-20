import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../main.dart';
import 'family_repository.dart';

class ProfileRepository {
  /// Display names by user id. Row security returns only the user's own profile
  /// and those of people who share a family with them.
  Future<Map<String, String>> displayNames() async {
    final rows = await supabase.from('profiles').select('id, display_name');
    return {
      for (final r in rows) r['id'] as String: r['display_name'] as String,
    };
  }

  /// Changes the signed-in user's own display name. Row security allows only
  /// your own profile; zero changed rows is turned into a permission error.
  Future<void> updateDisplayName(String userId, String name) async {
    final rows = await supabase
        .from('profiles')
        .update({'display_name': name})
        .eq('id', userId)
        .select('id');
    if (rows.isEmpty) {
      throw const PostgrestException(
        message: 'No row was changed',
        code: '42501',
      );
    }
  }

  /// The members of a family with their role, oldest member first.
  Future<List<FamilyMember>> members(String familyId) async {
    final rows = await supabase
        .from('family_members')
        .select('user_id, role, joined_at')
        .eq('family_id', familyId)
        .order('joined_at');
    return rows.map(FamilyMember.fromRow).toList();
  }
}

/// One person in the family. [isAdmin] is true for the family's creator.
class FamilyMember {
  const FamilyMember({required this.userId, required this.role});

  final String userId;
  final String role;

  bool get isAdmin => role == 'admin';

  factory FamilyMember.fromRow(Map<String, dynamic> r) =>
      FamilyMember(userId: r['user_id'] as String, role: r['role'] as String);
}

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(),
);

/// Display names of the people in the user's family. Reloads when the family
/// changes.
final memberNamesProvider = FutureProvider<Map<String, String>>((ref) {
  final familyId =
      ref.watch(myFamilyProvider.select((f) => f.value?['id'])) as String?;
  if (familyId == null) return const <String, String>{};
  return ref.watch(profileRepositoryProvider).displayNames();
});

/// The members of the user's family, with roles. Reloads when the family changes.
final familyMembersProvider = FutureProvider<List<FamilyMember>>((ref) {
  final familyId =
      ref.watch(myFamilyProvider.select((f) => f.value?['id'])) as String?;
  if (familyId == null) return const <FamilyMember>[];
  return ref.watch(profileRepositoryProvider).members(familyId);
});
