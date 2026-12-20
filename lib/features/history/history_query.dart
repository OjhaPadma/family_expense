import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../expense/category_repository.dart';
import '../expense/expense.dart';
import '../expense/expense_repository.dart';

enum HistorySort {
  newest('Newest first'),
  oldest('Oldest first'),
  highest('Highest amount'),
  lowest('Lowest amount');

  const HistorySort(this.label);
  final String label;

  bool get byAmount => this == highest || this == lowest;
  bool get ascending => this == oldest || this == lowest;
}

/// Everything that decides which expenses the history screen shows. It is the
/// key of [historyProvider], so it needs value equality.
@immutable
class HistoryQuery {
  const HistoryQuery({
    required this.familyId,
    this.search = '',
    this.categoryIds = const [],
    this.from,
    this.to,
    this.sort = HistorySort.newest,
    this.limit = pageSize,
  });

  static const pageSize = 50;

  final String familyId;
  final String search;
  final List<String> categoryIds;
  final DateTime? from;
  final DateTime? to;
  final HistorySort sort;
  final int limit;

  /// True when something narrows the results (sorting alone does not).
  bool get hasFilters =>
      search.trim().isNotEmpty ||
      categoryIds.isNotEmpty ||
      from != null ||
      to != null;

  @override
  bool operator ==(Object other) =>
      other is HistoryQuery &&
      other.familyId == familyId &&
      other.search == search &&
      listEquals(other.categoryIds, categoryIds) &&
      other.from == from &&
      other.to == to &&
      other.sort == sort &&
      other.limit == limit;

  @override
  int get hashCode => Object.hash(
    familyId,
    search,
    Object.hashAll(categoryIds),
    from,
    to,
    sort,
    limit,
  );
}

/// The expenses matching a [HistoryQuery], read from the database with no
/// 200-row cap. Search matches the note or the category name.
final historyProvider = FutureProvider.autoDispose
    .family<List<Expense>, HistoryQuery>((ref, q) async {
      final term = q.search.trim().toLowerCase();
      var matchingCategoryIds = <String>[];
      if (term.isNotEmpty) {
        final categories = await ref.watch(
          categoriesProvider(q.familyId).future,
        );
        matchingCategoryIds = [
          for (final c in categories)
            if (c.name.toLowerCase().contains(term)) c.id,
        ];
      }
      final rows = await ref
          .watch(expenseRepositoryProvider)
          .search(
            familyId: q.familyId,
            search: q.search,
            searchCategoryIds: matchingCategoryIds,
            categoryIds: q.categoryIds,
            from: q.from,
            to: q.to,
            byAmount: q.sort.byAmount,
            ascending: q.sort.ascending,
            limit: q.limit,
          );
      return rows.map(Expense.fromMap).toList();
    });
