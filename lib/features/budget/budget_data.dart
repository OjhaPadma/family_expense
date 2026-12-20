import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../main.dart';

// The budget figures (remaining, overspend, percent and the alert level) are all
// computed by the SQL function `budget_status`. Dart only shows them: never add
// or compare amounts here.

/// Where spending stands against the month's budget. The alert thresholds
/// (90% and 100%) live in the database function, not in the app.
enum BudgetState { none, ok, warning, over }

class BudgetStatus {
  const BudgetStatus({
    required this.budget,
    required this.spent,
    required this.remaining,
    required this.overBy,
    required this.usedPercent,
    required this.state,
  });

  /// Null when no budget is set for the month.
  final num? budget;
  final num spent;

  /// What is left, never below zero. Null with no budget.
  final num? remaining;

  /// How far past the budget, never below zero. Null with no budget.
  final num? overBy;

  /// Share of the budget used, rounded to 1 decimal. May exceed 100.
  final num? usedPercent;
  final BudgetState state;

  bool get hasBudget => budget != null;

  factory BudgetStatus.fromRow(Map<String, dynamic> r) {
    num? n(Object? v) => v == null ? null : num.parse('$v');
    return BudgetStatus(
      budget: n(r['budget']),
      spent: n(r['spent']) ?? 0,
      remaining: n(r['remaining']),
      overBy: n(r['over_by']),
      usedPercent: n(r['used_percent']),
      state: switch (r['status']) {
        'ok' => BudgetState.ok,
        'warning' => BudgetState.warning,
        'over' => BudgetState.over,
        _ => BudgetState.none,
      },
    );
  }
}

class BudgetRepository {
  String _firstOfMonth(DateTime m) =>
      DateTime(m.year, m.month, 1).toIso8601String().substring(0, 10);

  Future<BudgetStatus> status(String familyId, DateTime month) async {
    final rows =
        await supabase.rpc(
              'budget_status',
              params: {'fid': familyId, 'month_start': _firstOfMonth(month)},
            )
            as List;
    return BudgetStatus.fromRow(rows.first as Map<String, dynamic>);
  }

  /// Sets the family's budget for [month], replacing any earlier one.
  /// [amount] is a `double` only to cross into the `numeric` column.
  Future<void> save(String familyId, DateTime month, double amount) async {
    await supabase.from('monthly_budgets').upsert({
      'family_id': familyId,
      'month': _firstOfMonth(month),
      'amount': amount,
    }, onConflict: 'family_id,month');
  }

  Future<void> remove(String familyId, DateTime month) async {
    await supabase
        .from('monthly_budgets')
        .delete()
        .eq('family_id', familyId)
        .eq('month', _firstOfMonth(month));
  }
}

final budgetRepositoryProvider = Provider<BudgetRepository>(
  (ref) => BudgetRepository(),
);

/// The budget status of a family for a month (any day in it).
final budgetStatusProvider = FutureProvider.autoDispose
    .family<BudgetStatus, ({String familyId, DateTime month})>(
      (ref, key) =>
          ref.watch(budgetRepositoryProvider).status(key.familyId, key.month),
    );
