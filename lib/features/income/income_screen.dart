import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/money.dart';
import '../../core/undo_delete.dart';
import '../auth/auth_repository.dart';
import '../../app/theme.dart';
import '../expense/expense_actions.dart' show DayHeader;
import '../family/member_names.dart';
import '../summary/month_balance.dart';
import 'add_income_flow.dart';
import 'income.dart';

/// The family's income, newest first, grouped by day. The person who added an
/// entry can edit it (tap) or delete it (swipe or long-press, with Undo).
class IncomeScreen extends ConsumerStatefulWidget {
  const IncomeScreen({
    super.key,
    required this.familyId,
    required this.currency,
  });

  final String familyId;
  final String currency;

  @override
  ConsumerState<IncomeScreen> createState() => _IncomeScreenState();
}

class _IncomeScreenState extends ConsumerState<IncomeScreen> {
  final _hidden = <String>{};

  Future<void> _edit(Income i) async {
    final saved = await context.push<bool>('/income/${i.id}/edit');
    if (saved == true && mounted) {
      incomeChanged(ref);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Income updated')));
    }
  }

  Future<void> _delete(Income i) async {
    final ok = await confirmDeleteDialog(context, title: 'Delete this income?');
    if (!ok) return;
    if (!mounted) return;
    _hideAndDelete(i);
  }

  void _hideAndDelete(Income i) {
    final repo = ref.read(incomeRepositoryProvider);
    // Outlives this screen, unlike ref.
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _hidden.add(i.id));
    deleteAfterUndoWindow(
      ScaffoldMessenger.of(context),
      deletedText: 'Income deleted',
      failureText: 'Could not delete the income. Try again.',
      delete: () => repo.delete(i.id),
      onUndo: () => setState(() => _hidden.remove(i.id)),
      onDeleted: () {
        container.invalidate(incomeListProvider);
        container.invalidate(monthBalanceProvider);
      },
      isMounted: () => mounted,
    );
  }

  Future<void> _showActions(Income i) async {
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
    if (action == 'edit') await _edit(i);
    if (action == 'delete') await _delete(i);
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(incomeListProvider(widget.familyId));
    return Scaffold(
      appBar: AppBar(title: const Text('Income')),
      floatingActionButton: FloatingActionButton.extended(
        // The theme's round shape is for icon-only buttons and clips the label.
        shape: const StadiumBorder(),
        onPressed: () => openAddIncome(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Add income'),
      ),
      body: list.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Could not load income.'),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => ref.invalidate(incomeListProvider),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (all) {
          final rows = all.where((i) => !_hidden.contains(i.id)).toList();
          if (rows.isEmpty) {
            return const Center(child: Text('No income yet. Tap Add income.'));
          }
          final names = ref.watch(memberNamesProvider).value ?? const {};
          final me = ref.watch(currentUserIdProvider);
          final items = <Object>[];
          DateTime? day;
          for (final i in rows) {
            if (day != i.receivedOn) {
              day = i.receivedOn;
              items.add(day);
            }
            items.add(i);
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(incomeListProvider),
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 96),
              itemCount: items.length + (all.length >= incomeListLimit ? 1 : 0),
              itemBuilder: (context, n) {
                if (n == items.length) {
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Showing the latest $incomeListLimit entries.',
                      textAlign: TextAlign.center,
                    ),
                  );
                }
                final item = items[n];
                if (item is DateTime) return DayHeader(item);
                final i = item as Income;
                final mine = i.userId == me;
                final payer = mine ? 'You' : (names[i.userId] ?? 'Member');
                final tile = ListTile(
                  title: Text(i.note ?? i.source),
                  subtitle: Text('${i.source} · $payer'),
                  trailing: Text(
                    '+${widget.currency} ${formatAmount(i.amount)}',
                    style: TextStyle(
                      fontFeatures: tabularFigures,
                      color: context.money.saved,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: mine ? () => _edit(i) : null,
                  onLongPress: mine ? () => _showActions(i) : null,
                );
                if (!mine) return tile;
                return Dismissible(
                  key: ValueKey(i.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    color: Theme.of(context).colorScheme.error,
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: const Icon(Icons.delete, color: Colors.white),
                  ),
                  confirmDismiss: (_) => confirmDeleteDialog(
                    context,
                    title: 'Delete this income?',
                  ),
                  onDismissed: (_) => _hideAndDelete(i),
                  child: tile,
                );
              },
            ),
          );
        },
      ),
    );
  }
}
