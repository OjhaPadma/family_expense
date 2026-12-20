import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../main.dart';

/// The PRD's income sources. "Other" lets the user type their own.
const incomeSources = [
  'Salary',
  'Freelance',
  'Business',
  'Gift',
  'Interest',
  'Other',
];

/// One row of the `income` table. Visible to the whole family; only the person
/// who added it can change it. [amount] is for display only.
class Income {
  const Income({
    required this.id,
    required this.userId,
    required this.amount,
    required this.source,
    required this.note,
    required this.receivedOn,
  });

  final String id;
  final String userId;
  final num amount;
  final String source;
  final String? note;

  /// The calendar day, with no time of day.
  final DateTime receivedOn;

  factory Income.fromMap(Map<String, dynamic> row) {
    final day = DateTime.parse(row['received_on'] as String);
    final note = (row['note'] as String?)?.trim();
    return Income(
      id: row['id'] as String,
      userId: row['user_id'] as String,
      amount: num.parse('${row['amount']}'),
      source: row['source'] as String,
      note: (note == null || note.isEmpty) ? null : note,
      receivedOn: DateTime(day.year, day.month, day.day),
    );
  }
}

class IncomeRepository {
  String _day(DateTime d) => d.toIso8601String().substring(0, 10);

  /// [amount] is a `double` only to cross into the `numeric` column.
  Future<void> add({
    required String familyId,
    required double amount,
    required String source,
    String? note,
    required DateTime date,
  }) async {
    await supabase.from('income').insert({
      'family_id': familyId,
      'amount': amount,
      'source': source,
      'note': note,
      'received_on': _day(date),
    });
  }

  /// Row security lets only the person who added it update; a blocked update
  /// changes zero rows without an error, so that is turned into a permission
  /// error (as for expenses).
  Future<void> edit({
    required String id,
    required double amount,
    required String source,
    required String? note,
    required DateTime date,
  }) async {
    final rows = await supabase
        .from('income')
        .update({
          'amount': amount,
          'source': source,
          'note': note,
          'received_on': _day(date),
        })
        .eq('id', id)
        .select('id');
    if (rows.isEmpty) _throwNothingChanged();
  }

  Future<void> delete(String id) async {
    final rows = await supabase
        .from('income')
        .delete()
        .eq('id', id)
        .select('id');
    if (rows.isEmpty) _throwNothingChanged();
  }

  /// The family's income, newest first, at most [limit] rows.
  Future<List<Income>> list(
    String familyId, {
    int limit = incomeListLimit,
  }) async {
    final rows = await supabase
        .from('income')
        .select()
        .eq('family_id', familyId)
        .order('received_on', ascending: false)
        .order('created_at', ascending: false)
        .limit(limit);
    return rows.map(Income.fromMap).toList();
  }

  Future<Income?> byId(String id) async {
    final row = await supabase
        .from('income')
        .select()
        .eq('id', id)
        .maybeSingle();
    return row == null ? null : Income.fromMap(row);
  }

  Never _throwNothingChanged() => throw const PostgrestException(
    message: 'No row was changed',
    code: '42501',
  );
}

/// How many income entries the list loads.
const incomeListLimit = 200;

final incomeRepositoryProvider = Provider<IncomeRepository>(
  (ref) => IncomeRepository(),
);

/// The family's income list. Not live: refreshed after add, edit and delete,
/// and on pull to refresh.
final incomeListProvider = FutureProvider.autoDispose
    .family<List<Income>, String>(
      (ref, familyId) => ref.watch(incomeRepositoryProvider).list(familyId),
    );

final incomeByIdProvider = FutureProvider.autoDispose.family<Income?, String>(
  (ref, id) => ref.watch(incomeRepositoryProvider).byId(id),
);
