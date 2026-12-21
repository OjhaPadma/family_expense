import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/theme.dart';
import '../../core/colors.dart';
import '../../core/dates.dart';
import '../../core/money.dart';
import '../auth/auth_repository.dart';
import '../budget/budget_data.dart';
import '../expense/add_expense_flow.dart';
import '../expense/category_repository.dart';
import '../expense/expense.dart';
import '../expense/expense_actions.dart';
import '../expense/expense_repository.dart';
import '../family/family_repository.dart';
import '../family/invite_dialog.dart';
import '../family/member_names.dart';
import '../summary/month_balance.dart';
import '../summary/month_picker.dart';

/// How many recent expenses the dashboard lists. The rest are in History.
const recentCount = 5;

/// The dashboard (Stitch "Home"): family header, month picker, income and
/// spending cards, the savings banner, the budget card and the latest few
/// expenses grouped by day. Every figure is computed by the database. The full
/// list is on the History tab.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final family = ref.watch(myFamilyProvider);

    return Scaffold(
      body: SafeArea(
        child: family.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => _Retry(
            message: 'Could not load your family.',
            onRetry: () => ref.invalidate(myFamilyProvider),
          ),
          data: (f) {
            if (f == null) return const SizedBox.shrink();
            return _Dashboard(
              familyId: f['id'] as String,
              familyName: f['name'] as String? ?? 'Family Expense',
              inviteCode: f['invite_code'] as String?,
              currency: f['currency'] as String? ?? '',
            );
          },
        ),
      ),
    );
  }
}

class _Dashboard extends ConsumerStatefulWidget {
  const _Dashboard({
    required this.familyId,
    required this.familyName,
    required this.inviteCode,
    required this.currency,
  });

  final String familyId;
  final String familyName;
  final String? inviteCode;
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
    final key = (familyId: familyId, month: _month);
    final balance = ref.watch(monthBalanceProvider(key));
    final budget = ref.watch(budgetStatusProvider(key));
    final isCurrentMonth = _month == firstOfMonth(DateTime.now());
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
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          _Header(
            familyName: widget.familyName,
            onInvite: widget.inviteCode == null
                ? null
                : () => showInviteDialog(context, code: widget.inviteCode!),
          ),
          const SizedBox(height: 16),
          _MonthBar(
            month: _month,
            canGoForward: !isCurrentMonth,
            onPrevious: () => setState(
              () => _month = DateTime(_month.year, _month.month - 1),
            ),
            onNext: () => setState(
              () => _month = DateTime(_month.year, _month.month + 1),
            ),
          ),
          const SizedBox(height: 16),
          balance.when(
            loading: () => const _SummarySkeleton(),
            error: (_, _) => Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Expanded(child: Text('Could not load the totals.')),
                    TextButton(
                      onPressed: () => ref.invalidate(monthBalanceProvider),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
            data: (b) => _Summary(
              balance: b,
              currency: widget.currency,
              monthName: monthName,
              onOpenIncome: () => context.push('/income'),
            ),
          ),
          const SizedBox(height: 16),
          _BudgetSection(
            status: budget,
            currency: widget.currency,
            monthName: monthName,
            onOpen: () => context.push('/budgets'),
            onRetry: () => ref.invalidate(budgetStatusProvider),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Recent expenses',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              TextButton(
                onPressed: () => context.go('/transactions'),
                child: const Text('View all'),
              ),
            ],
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
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Icon(Icons.receipt_long, size: 48),
                    const SizedBox(height: 12),
                    Text(
                      'No expenses yet.',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Start tracking together. Whatever you add is visible '
                      'to everyone in ${widget.familyName}.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => openAddExpense(context, ref),
                      icon: const Icon(Icons.add),
                      label: const Text('Add your first expense'),
                    ),
                  ],
                ),
              ),
            ),
          ];
        }
        final names = ref.watch(memberNamesProvider).value ?? const {};
        final cats =
            ref.watch(categoriesProvider(familyId)).value ?? const <Category>[];
        final categoryNames = {for (final c in cats) c.id: c.name};
        final categoryColors = {
          for (final c in cats) c.id: colorFromHex(c.color),
        };
        final me = ref.watch(currentUserIdProvider);
        final recent = rows
            .map(Expense.fromMap)
            .where((e) => !hidden.contains(e.id))
            .take(recentCount)
            .toList();

        // One bordered card per day, under the day's label.
        final days = <DateTime, List<Expense>>{};
        for (final e in recent) {
          days.putIfAbsent(e.spentOn, () => []).add(e);
        }
        final scheme = Theme.of(context).colorScheme;
        return [
          for (final entry in days.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
              child: Text(
                formatDayHeader(entry.key),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            Card(
              child: Column(
                children: [
                  for (var i = 0; i < entry.value.length; i++) ...[
                    if (i > 0) const Divider(),
                    expenseTile(
                      context,
                      expense: entry.value[i],
                      category: entry.value[i].categoryId == null
                          ? null
                          : categoryNames[entry.value[i].categoryId],
                      payer: entry.value[i].userId == me
                          ? 'You'
                          : (names[entry.value[i].userId] ?? 'Member'),
                      currency: widget.currency,
                      mine: entry.value[i].userId == me,
                      paidBy: true,
                      categoryColor: entry.value[i].categoryId == null
                          ? null
                          : categoryColors[entry.value[i].categoryId],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ];
      },
    );
  }
}

/// App bar: logo, family name with its member count, and the invite button.
class _Header extends ConsumerWidget {
  const _Header({required this.familyName, required this.onInvite});

  final String familyName;
  final VoidCallback? onInvite;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final count = ref.watch(familyMembersProvider).value?.length;
    final sub = count == null
        ? 'Shared ledger'
        : '$count ${count == 1 ? 'member' : 'members'} · Shared ledger';
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Image.asset(
            'assets/expenz_symbol.png',
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) =>
                Icon(Icons.account_balance_wallet, color: scheme.primary),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                familyName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.headlineMedium?.copyWith(fontSize: 22),
              ),
              Text(
                sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Invite family member',
          onPressed: onInvite,
          style: IconButton.styleFrom(
            minimumSize: const Size(48, 48),
            backgroundColor: Theme.of(
              context,
            ).colorScheme.surfaceContainerLowest,
            side: BorderSide(color: scheme.outlineVariant),
          ),
          icon: const Icon(Icons.person_add_outlined),
        ),
      ],
    );
  }
}

/// "‹ December 2026 ›" in a bordered bar. The forward arrow is disabled on the
/// current month.
class _MonthBar extends StatelessWidget {
  const _MonthBar({
    required this.month,
    required this.canGoForward,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime month;
  final bool canGoForward;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Previous month',
            icon: const Icon(Icons.chevron_left),
            onPressed: onPrevious,
          ),
          Expanded(
            child: Text(
              DateFormat.yMMMM().format(month),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          IconButton(
            tooltip: 'Next month',
            icon: const Icon(Icons.chevron_right),
            onPressed: canGoForward ? onNext : null,
          ),
        ],
      ),
    );
  }
}

/// Placeholder shapes while the month's totals load.
class _SummarySkeleton extends StatelessWidget {
  const _SummarySkeleton();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    Widget box(double h) => Container(
      height: h,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
      ),
    );
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: box(96)),
            const SizedBox(width: 8),
            Expanded(child: box(96)),
          ],
        ),
        const SizedBox(height: 8),
        box(64),
      ],
    );
  }
}

/// Income and Spent side by side, then the savings banner. Every figure comes
/// from SQL (`month_balance`); nothing is added up here.
class _Summary extends StatelessWidget {
  const _Summary({
    required this.balance,
    required this.currency,
    required this.monthName,
    required this.onOpenIncome,
  });

  final MonthBalance balance;
  final String currency;
  final String monthName;
  final VoidCallback onOpenIncome;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final money = context.money;
    final theme = Theme.of(context).textTheme;
    final saved = balance.saved;
    final count = balance.expenseCount;

    const amountStyle = TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.w700,
      fontFeatures: tabularFigures,
    );

    return Column(
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Material(
                  color: money.savedContainer,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: scheme.outlineVariant),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: onOpenIncome,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Income',
                                  style: theme.bodySmall?.copyWith(
                                    color: money.onSavedContainer,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.chevron_right,
                                size: 18,
                                color: money.saved,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '+$currency ${formatAmount(balance.income)}',
                              style: amountStyle.copyWith(color: money.saved),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Spent in $monthName', style: theme.bodySmall),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            '$currency ${formatAmount(balance.spent)}',
                            style: amountStyle,
                          ),
                        ),
                        Text(
                          '$count ${count == 1 ? 'expense' : 'expenses'}',
                          style: theme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Material(
          color: saved ? money.savedContainer : money.overContainer,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: scheme.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(
                  saved ? Icons.savings_outlined : Icons.trending_down,
                  color: saved ? money.saved : money.over,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    saved ? 'Saved this month' : 'Overspent this month',
                    style: theme.titleMedium?.copyWith(
                      fontSize: 16,
                      color: saved
                          ? money.onSavedContainer
                          : money.onOverContainer,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      '${saved ? '+' : ''}$currency '
                      '${formatAmount(balance.balance)}',
                      style: amountStyle.copyWith(
                        color: saved ? money.saved : money.over,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The month's budget: left or over, a progress bar, spent against the limit
/// and, from 90% and past 100%, a coloured message. Tapping opens the Budget
/// screen. Numbers come from SQL (`budget_status`).
class _BudgetSection extends StatelessWidget {
  const _BudgetSection({
    required this.status,
    required this.currency,
    required this.monthName,
    required this.onOpen,
    required this.onRetry,
  });

  final AsyncValue<BudgetStatus> status;
  final String currency;
  final String monthName;
  final VoidCallback onOpen;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final money = context.money;

    return Card(
      child: status.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(16),
          child: SizedBox(
            height: 56,
            child: Center(child: LinearProgressIndicator()),
          ),
        ),
        error: (_, _) => Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const Expanded(child: Text('Could not load the budget.')),
              TextButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ),
        ),
        data: (s) {
          if (!s.hasBudget) {
            return InkWell(
              onTap: onOpen,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(Icons.savings_outlined),
                    const SizedBox(width: 12),
                    Expanded(child: Text('No budget set for $monthName')),
                    const Icon(Icons.add),
                  ],
                ),
              ),
            );
          }
          final over = s.state == BudgetState.over;
          final warn = s.state == BudgetState.warning;
          final barColor = switch (s.state) {
            BudgetState.over => money.over,
            BudgetState.warning => const Color(0xFFF9A825),
            _ => money.saved,
          };
          final progress = ((s.usedPercent ?? 0) / 100).clamp(0, 1).toDouble();
          final pct = NumberFormat('0.#').format(s.usedPercent);
          final (bg, fg, icon, message) = over
              ? (
                  money.overContainer,
                  money.onOverContainer,
                  Icons.error_outline,
                  "You've exceeded your $monthName budget by "
                      '$currency ${formatAmount(s.overBy)}',
                )
              : (
                  money.warningContainer,
                  money.onWarningContainer,
                  Icons.warning_amber,
                  "You've used $pct% of your $monthName budget",
                );

          return InkWell(
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '$monthName budget',
                          style: theme.titleMedium?.copyWith(fontSize: 16),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          over
                              ? '$currency ${formatAmount(s.overBy)} over'
                              : '$currency ${formatAmount(s.remaining)} left',
                          textAlign: TextAlign.end,
                          style: theme.bodySmall?.copyWith(
                            fontFeatures: tabularFigures,
                            color: over ? money.over : null,
                            fontWeight: over ? FontWeight.w600 : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 12,
                      color: barColor,
                      backgroundColor: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          '$currency ${formatAmount(s.spent)} spent',
                          style: theme.bodySmall?.copyWith(
                            fontFeatures: tabularFigures,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '$currency ${formatAmount(s.budget)} limit',
                          textAlign: TextAlign.end,
                          style: theme.bodySmall?.copyWith(
                            fontFeatures: tabularFigures,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (warn || over) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(icon, size: 18, color: fg),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              message,
                              style: TextStyle(color: fg, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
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
