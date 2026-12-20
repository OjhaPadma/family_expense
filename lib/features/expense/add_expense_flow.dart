import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../budget/budget_data.dart';
import '../history/history_query.dart';
import '../summary/month_balance.dart';

/// Opens the add-expense screen. After a save it refreshes the data that is not
/// live (history and the month total) and shows "Expense added".
Future<void> openAddExpense(BuildContext context, WidgetRef ref) async {
  final saved = await context.push<bool>('/expenses/new');
  if (saved != true) return;
  ref.invalidate(historyProvider);
  ref.invalidate(monthBalanceProvider);
  ref.invalidate(budgetStatusProvider);
  if (context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Expense added')));
  }
}
