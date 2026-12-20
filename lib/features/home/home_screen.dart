import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../auth/auth_repository.dart';
import '../budget/budget_card.dart';
import '../budget/budget_data.dart';
import '../expense/add_expense_flow.dart';
import '../expense/category_repository.dart';
import '../expense/expense.dart';
import '../expense/expense_actions.dart';
import '../expense/expense_repository.dart';
import '../family/family_repository.dart';
import '../family/invite_dialog.dart';
import '../family/member_names.dart';
import '../summary/month_picker.dart';
import '../summary/month_balance.dart';
import '../../core/money.dart';

/// How many recent expenses the dashboard lists. The rest are in History.
const recentCount = 5;

/// The dashboard: what the family spent in a chosen month (computed by the
/// database) and the latest few expenses. The full list is on the History tab.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final family = ref.watch(myFamilyProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(family.value?['name'] as String? ?? 'Family Expense'),
        backgroundColor: Colors.orangeAccent,
        actions: [
          if (family.value?['invite_code'] case final String code)
            IconButton(
              tooltip: 'Invite family',
              icon: const Icon(Icons.person_add),
              onPressed: () => showInviteDialog(context, code: code),
            ),
        ],
      ),
      body: family.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => _Retry(
          message: 'Could not load your family.',
          onRetry: () => ref.invalidate(myFamilyProvider),
        ),
        data: (f) {
          if (f == null) return const SizedBox.shrink();
          return _Dashboard(
            familyId: f['id'] as String,
            currency: f['currency'] as String? ?? '',
          );
        },
      ),
    );
  }
}

class _Dashboard extends ConsumerStatefulWidget {
  const _Dashboard({required this.familyId, required this.currency});

  final String familyId;
  final String currency;

  @override
  ConsumerState<_Dashboard> createState() => _DashboardState();
}

class _DashboardState extends ConsumerState<_Dashboard>
    with ExpenseActions<_Dashboard> {
  DateTime _month = firstOfMonth(DateTime.now());

  String get familyId => widget.familyId;

  @override
  void expensesChanged() {
    ref.invalidate(expensesProvider(familyId));
    ref.invalidate(monthBalanceProvider);
    ref.invalidate(budgetStatusProvider);
  }

  @override
  Widget build(BuildContext context) {
    // The feed is live, the totals are not: reload them when the feed changes.
    ref.listen(expensesProvider(familyId), (_, _) {
      ref.invalidate(monthBalanceProvider);
      ref.invalidate(budgetStatusProvider);
    });
    final feed = ref.watch(expensesProvider(familyId));
    final balance = ref.watch(
      monthBalanceProvider((familyId: familyId, month: _month)),
    );
    final monthName = DateFormat.MMMM().format(_month);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(expensesProvider(familyId));
        ref.invalidate(monthBalanceProvider);
        ref.invalidate(budgetStatusProvider);
        ref.invalidate(memberNamesProvider);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          MonthPicker(
            month: _month,
            onChanged: (m) => setState(() => _month = m),
          ),
          balance.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(child: _SummaryCard.loading()),
                  SizedBox(width: 12),
                  Expanded(child: _SummaryCard.loading()),
                ],
              ),
            ),
            error: (_, _) => _Retry(
              message: 'Could not load the totals.',
              onRetry: () => ref.invalidate(monthBalanceProvider),
            ),
            data: (b) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _SummaryCard(
                          label: 'Income',
                          value: '${widget.currency} ${formatAmount(b.income)}',
                          caption: 'See income',
                          onTap: () => context.push('/income'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _SummaryCard(
                          label: 'Spent in $monthName',
                          value: '${widget.currency} ${formatAmount(b.spent)}',
                          caption:
                              '${b.expenseCount} ${b.expenseCount == 1 ? 'expense' : 'expenses'}',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _SummaryCard(
                    label: b.saved
                        ? 'Saved this month'
                        : 'Overspent this month',
                    value: '${widget.currency} ${formatAmount(b.balance)}',
                    valueColor: b.saved ? _savedColor : _overspentColor,
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: BudgetCard(
              familyId: familyId,
              month: _month,
              currency: widget.currency,
              onTap: () => context.push('/budgets'),
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Recent expenses',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton(
                  onPressed: () => context.go('/transactions'),
                  child: const Text('View all'),
                ),
              ],
            ),
          ),
          ..._recent(context, feed),
        ],
      ),
    );
  }

  List<Widget> _recent(
    BuildContext context,
    AsyncValue<List<Map<String, dynamic>>> feed,
  ) {
    return feed.when(
      loading: () => const [
        Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        ),
      ],
      error: (_, _) => [
        _Retry(
          message: 'Could not load expenses.',
          onRetry: () => ref.invalidate(expensesProvider(familyId)),
        ),
      ],
      data: (rows) {
        if (rows.isEmpty) {
          return [
            Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                children: [
                  const Icon(Icons.receipt_long, size: 48),
                  const SizedBox(height: 12),
                  const Text('No expenses yet.'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => openAddExpense(context, ref),
                    child: const Text('Add your first expense'),
                  ),
                ],
              ),
            ),
          ];
        }
        final names = ref.watch(memberNamesProvider).value ?? const {};
        final categories = {
          for (final c
              in ref.watch(categoriesProvider(familyId)).value ??
                  const <Category>[])
            c.id: c.name,
        };
        final me = ref.watch(currentUserIdProvider);
        final recent = rows
            .map(Expense.fromMap)
            .where((e) => !hidden.contains(e.id))
            .take(recentCount)
            .toList();
        return [
          for (final item in groupByDay(recent))
            if (item is DateTime)
              DayHeader(item)
            else
              expenseTile(
                context,
                expense: item as Expense,
                category: item.categoryId == null
                    ? null
                    : categories[item.categoryId],
                payer: item.userId == me
                    ? 'You'
                    : (names[item.userId] ?? 'Member'),
                currency: widget.currency,
                mine: item.userId == me,
              ),
        ];
      },
    );
  }
}

const _savedColor = Color(0xFF2E7D32);
const _overspentColor = Color(0xFFD32F2F);

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required String this.label,
    required String this.value,
    this.caption,
    this.valueColor,
    this.onTap,
  }) : loading = false;

  const _SummaryCard.loading()
    : label = null,
      value = null,
      caption = null,
      valueColor = null,
      onTap = null,
      loading = true;

  final String? label;
  final String? value;
  final String? caption;
  final Color? valueColor;
  final VoidCallback? onTap;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final grey = Theme.of(context).colorScheme.surfaceContainerHighest;
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: double.infinity,
            child: loading
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(height: 12, width: 80, color: grey),
                      const SizedBox(height: 12),
                      Container(height: 22, width: 110, color: grey),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label!,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        value!,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: valueColor,
                          fontFeatures: tabularFigures,
                        ),
                      ),
                      if (caption != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          caption!,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _Retry extends StatelessWidget {
  const _Retry({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
