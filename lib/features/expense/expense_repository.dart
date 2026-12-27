// features/expenses/expense_repository.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../main.dart';

/// Stands for "no category" in a list of category ids to filter by.
const uncategorizedId = 'none';

class ExpenseRepository {
  /// [amount] is a `double` only to cross into Supabase's `numeric` column. The
  /// form limits it to two decimals. Do not do arithmetic on it.
  Future<void> add({
    required String familyId,
    required double amount,
    String? categoryId,
    String? note,
    DateTime? date,
  }) async {
    await supabase.from('expenses').insert({
      'family_id': familyId,
      'amount': amount,
      'category_id': categoryId,
      'note': note,
      'spent_on': (date ?? DateTime.now()).toIso8601String().substring(0, 10),
    });
  }

  /// Changes one expense. Row security lets only the payer update, and a
  /// blocked update changes zero rows without an error, so that case is turned
  /// into a permission error here.
  Future<void> edit({
    required String id,
    required double amount,
    required String? categoryId,
    required String? note,
    required DateTime date,
  }) async {
    final rows = await supabase
        .from('expenses')
        .update({
          'amount': amount,
          'category_id': categoryId,
          'note': note,
          'spent_on': date.toIso8601String().substring(0, 10),
        })
        .eq('id', id)
        .select('id');
    if (rows.isEmpty) _throwNothingChanged();
  }

  /// Deletes one expense. Same zero-row rule as [edit].
  Future<void> delete(String id) async {
    final rows = await supabase
        .from('expenses')
        .delete()
        .eq('id', id)
        .select('id');
    if (rows.isEmpty) _throwNothingChanged();
  }

  Never _throwNothingChanged() => throw const PostgrestException(
    message: 'No row was changed',
    code: '42501', // the SQLSTATE for a permission denial; AppFailure maps it
  );

  /// One expense by id, or null if it does not exist or is not visible.
  Future<Map<String, dynamic>?> byId(String id) =>
      supabase.from('expenses').select().eq('id', id).maybeSingle();

  /// Filtered, sorted expenses for the history screen. Unlike [watch] this is a
  /// one-off query with no 200-row cap.
  ///
  /// [search] matches the note (case-insensitive) or any category in
  /// [searchCategoryIds] (the ids of categories whose name matches; the caller
  /// resolves names to ids). [categoryIds] restricts to those categories
  /// ([uncategorizedId] for expenses without one). [from]
  /// and [to] are inclusive days. [limit] caps the rows returned.
  Future<List<Map<String, dynamic>>> search({
    required String familyId,
    String search = '',
    List<String> searchCategoryIds = const [],
    List<String> categoryIds = const [],
    DateTime? from,
    DateTime? to,
    bool byAmount = false,
    bool ascending = false,
    int limit = 50,
  }) async {
    var q = supabase.from('expenses').select().eq('family_id', familyId);
    final ids = [
      for (final id in categoryIds)
        if (id != uncategorizedId) id,
    ];
    if (ids.length == categoryIds.length) {
      if (ids.isNotEmpty) q = q.inFilter('category_id', ids);
    } else if (ids.isEmpty) {
      q = q.isFilter('category_id', null);
    } else {
      q = q.or('category_id.is.null,category_id.in.(${ids.join(',')})');
    }
    if (from != null) q = q.gte('spent_on', _day(from));
    if (to != null) q = q.lte('spent_on', _day(to));
    final term = search.trim();
    if (term.isNotEmpty) {
      final parts = ['note.ilike.${_likeValue(term)}'];
      if (searchCategoryIds.isNotEmpty) {
        parts.add('category_id.in.(${searchCategoryIds.join(',')})');
      }
      q = q.or(parts.join(','));
    }
    final primary = byAmount ? 'amount' : 'spent_on';
    return q
        .order(primary, ascending: ascending)
        .order('created_at', ascending: ascending)
        .limit(limit);
  }

  String _day(DateTime d) => d.toIso8601String().substring(0, 10);

  /// Live feed: emits a fresh list whenever anyone in the family changes data.
  Stream<List<Map<String, dynamic>>> watch(String familyId) => supabase
      .from('expenses')
      .stream(primaryKey: ['id'])
      .eq('family_id', familyId)
      .order('spent_on', ascending: false)
      .limit(200);
}

final expenseRepositoryProvider = Provider<ExpenseRepository>(
  (ref) => ExpenseRepository(),
);

final expensesProvider =
    StreamProvider.family<List<Map<String, dynamic>>, String>(
      (ref, familyId) => ExpenseRepository().watch(familyId),
    );

/// One expense by id (null if missing or not visible). Used by the edit screen,
/// so it works for expenses older than the live feed's 200 rows.
final expenseByIdProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>?, String>(
      (ref, id) => ref.watch(expenseRepositoryProvider).byId(id),
    );

/// Turns user text into a PostgREST `ilike` value that matches it anywhere.
/// The characters that act as wildcards or escapes (`*`, `%`, `_`, `\`, `"`)
/// are dropped, so a search never behaves as a pattern. The result is
/// double-quoted so commas and brackets in the text cannot break the
/// surrounding `or(...)`.
String likeValueFor(String text) => _likeValue(text);

String _likeValue(String text) {
  final cleaned = text.replaceAll(RegExp(r'[*%_\\"]'), '').trim();
  return '"*$cleaned*"';
}
