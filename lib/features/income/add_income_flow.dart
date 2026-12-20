import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../summary/month_balance.dart';
import 'income.dart';

/// Refreshes what shows income (the list and the month balance).
void incomeChanged(WidgetRef ref) {
  ref.invalidate(incomeListProvider);
  ref.invalidate(monthBalanceProvider);
}

/// Opens the add-income screen; after a save refreshes and shows "Income added".
Future<void> openAddIncome(BuildContext context, WidgetRef ref) async {
  final saved = await context.push<bool>('/income/new');
  if (saved != true) return;
  incomeChanged(ref);
  if (context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Income added')));
  }
}
