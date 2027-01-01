import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/dates.dart';
import '../../core/money.dart';
import '../../core/undo_delete.dart';
import 'expense.dart';
import 'expense_repository.dart';

/// Edit and delete behaviour shared by every screen that lists expenses (Home
/// and History). Add it to a `ConsumerState` and implement [expensesChanged] to
/// refresh that screen's data.
mixin ExpenseActions<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  /// Expenses the user deleted. They are hidden at once; the real delete runs
  /// after the undo window. An id stays here after a successful delete because
  /// Realtime cannot filter DELETE events by family, so a live feed may not drop
  /// the row by itself.
  final hidden = <String>{};

  /// Called after an expense was edited or deleted, so the screen reloads.
  void expensesChanged();

  Future<bool> confirmDelete() =>
      confirmDeleteDialog(context, title: 'Delete this expense?');

  /// Hides [id] now and deletes it for real unless the user taps Undo within
  /// 5 seconds. If the app closes during that window, nothing is deleted.
  void deleteWithUndo(String id) {
    final repo = ref.read(expenseRepositoryProvider);
    setState(() => hidden.add(id));
    deleteAfterUndoWindow(
      ScaffoldMessenger.of(context),
      deletedText: 'Expense deleted',
      failureText: 'Could not delete the expense. Try again.',
      delete: () => repo.delete(id),
      onUndo: () => setState(() => hidden.remove(id)),
      onDeleted: () {
        if (mounted) expensesChanged();
      },
      isMounted: () => mounted,
    );
  }

  Future<void> editExpense(Expense e) async {
    final saved = await context.push<bool>('/expenses/${e.id}/edit');
    if (saved == true && mounted) {
      expensesChanged();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Expense updated')));
    }
  }

  /// Long-press menu (the same actions as the row's More button): an alternative to swiping, usable with a screen reader.
  Future<void> showExpenseActions(Expense e) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Edit'),
              onTap: () => Navigator.pop(ctx, 'edit'),
            ),
            ListTile(
              leading: const Icon(Icons.delete),
              title: const Text('Delete'),
              onTap: () => Navigator.pop(ctx, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (action == 'edit') {
      await editExpense(e);
    } else if (action == 'delete' && await confirmDelete()) {
      deleteWithUndo(e.id);
    }
  }

  /// One expense row. Only the payer ([mine]) can edit or delete it; row
  /// security enforces that on the server too.
  Widget expenseTile(
    BuildContext context, {
    required Expense expense,
    required String? category,
    required String payer,
    required String currency,
    required bool mine,
    Color? categoryColor,
    bool showDate = false,
    bool paidBy = false,
  }) {
    final tileColor = categoryColor ?? Theme.of(context).colorScheme.primary;
    final who = !paidBy
        ? payer
        : (payer == 'You' ? 'paid by you' : 'paid by $payer');
    final scheme = Theme.of(context).colorScheme;
    final tile = ListTile(
      minTileHeight: 64,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: tileColor.withValues(alpha: 0.15),
          shape: BoxShape.circle,
        ),
        child: Icon(Icons.receipt_long, size: 20, color: tileColor),
      ),
      title: Text(
        expense.note ?? category ?? 'Uncategorized',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '${category ?? 'Uncategorized'} · $who'
        '${showDate ? ' · ${formatDayHeader(expense.spentOn)}' : ''}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.5,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$currency ${formatAmount(expense.amount)}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontFeatures: tabularFigures,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            if (mine)
              PopupMenuButton<String>(
                tooltip: 'More actions',
                icon: Icon(Icons.more_vert, color: scheme.onSurfaceVariant),
                iconSize: 20,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 48),
                onSelected: (action) async {
                  if (action == 'edit') {
                    await editExpense(expense);
                  } else if (action == 'delete' && await confirmDelete()) {
                    deleteWithUndo(expense.id);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'edit',
                    child: ListTile(
                      leading: Icon(Icons.edit_outlined),
                      title: Text('Edit'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: ListTile(
                      leading: Icon(Icons.delete_outline),
                      title: Text('Delete'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
      onTap: mine ? () => editExpense(expense) : null,
      onLongPress: mine ? () => showExpenseActions(expense) : null,
    );
    if (!mine) return tile;
    return Dismissible(
      key: ValueKey(expense.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: Theme.of(context).colorScheme.error,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (_) => confirmDelete(),
      onDismissed: (_) => deleteWithUndo(expense.id),
      child: tile,
    );
  }
}

/// Flattens expenses (already ordered by day) into day headers ([DateTime])
/// followed by that day's [Expense]s.
List<Object> groupByDay(List<Expense> expenses) {
  final items = <Object>[];
  DateTime? current;
  for (final e in expenses) {
    if (current != e.spentOn) {
      current = e.spentOn;
      items.add(current);
    }
    items.add(e);
  }
  return items;
}

/// The grey day header above a group of expenses.
class DayHeader extends StatelessWidget {
  const DayHeader(this.day, {super.key});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        formatDayHeader(day),
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
      ),
    );
  }
}
