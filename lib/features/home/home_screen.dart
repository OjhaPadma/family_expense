import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/colors.dart';
import '../../core/money.dart';
import '../auth/auth_repository.dart';
import '../budget/budget_data.dart';
import '../expense/add_expense_flow.dart';
import '../expense/category_repository.dart';
import '../expense/expense.dart';
import '../expense/expense_actions.dart';
import '../expense/expense_repository.dart';
import '../family/family_repository.dart';
import '../family/member_names.dart';
import '../summary/month_balance.dart';
import '../summary/month_picker.dart';

/// How many recent expenses the dashboard lists. The rest are in History.
const recentCount = 5;

/// The dashboard: a greeting, one card for the chosen month (what is left of
/// the budget, income and spending; all computed by the database) and the
/// latest few expenses. The full list is on the History tab.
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
    required this.currency,
  });

  final String familyId;
  final String familyName;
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
          const _Greeting(),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: _HeroCard(
              month: _month,
              canGoForward: !isCurrentMonth,
              onPrevious: () => setState(
                () => _month = DateTime(_month.year, _month.month - 1),
              ),
              onNext: () => setState(
                () => _month = DateTime(_month.year, _month.month + 1),
              ),
              balance: balance,
              budget: budget,
              currency: widget.currency,
              familyName: widget.familyName,
              onOpenBudget: () => context.push('/budgets'),
              onOpenIncome: () => context.push('/income'),
              onRetryBalance: () => ref.invalidate(monthBalanceProvider),
              onRetryBudget: () => ref.invalidate(budgetStatusProvider),
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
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
        return [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            child: Card(
              child: Column(
                children: [
                  for (var i = 0; i < recent.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        thickness: 0.5,
                        indent: 16,
                        endIndent: 16,
                        color: Theme.of(context).dividerColor,
                      ),
                    expenseTile(
                      context,
                      expense: recent[i],
                      category: recent[i].categoryId == null
                          ? null
                          : categoryNames[recent[i].categoryId],
                      payer: recent[i].userId == me
                          ? 'You'
                          : (names[recent[i].userId] ?? 'Member'),
                      currency: widget.currency,
                      mine: recent[i].userId == me,
                      showDate: true,
                      categoryColor: recent[i].categoryId == null
                          ? null
                          : categoryColors[recent[i].categoryId],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ];
      },
    );
  }
}

/// "Good evening, Padma" and an initial that opens Settings.
class _Greeting extends ConsumerWidget {
  const _Greeting();

  static String _hello(int hour) => hour < 12
      ? 'Good morning'
      : hour < 17
      ? 'Good afternoon'
      : 'Good evening';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserIdProvider);
    final name = ref.watch(memberNamesProvider).value?[me]?.trim() ?? '';
    final scheme = Theme.of(context).colorScheme;
    final hello = _hello(DateTime.now().hour);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name.isEmpty ? hello : '$hello,',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (name.isNotEmpty)
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
              ],
            ),
          ),
          if (name.isNotEmpty)
            Semantics(
              button: true,
              label: 'Open settings',
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => context.go('/settings'),
                child: CircleAvatar(
                  radius: 24,
                  backgroundColor: scheme.primary.withValues(alpha: 0.15),
                  child: Text(
                    name.characters.first.toUpperCase(),
                    style: TextStyle(
                      color: scheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

const _heroMuted = Color(0xFFBCCBF5);

/// The blue card: what is left of the month's budget (or, with no budget, what
/// was saved or overspent), the month switcher, income and spending. Every
/// figure comes from SQL; nothing is added up here.
class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.month,
    required this.canGoForward,
    required this.onPrevious,
    required this.onNext,
    required this.balance,
    required this.budget,
    required this.currency,
    required this.familyName,
    required this.onOpenBudget,
    required this.onOpenIncome,
    required this.onRetryBalance,
    required this.onRetryBudget,
  });

  final DateTime month;
  final bool canGoForward;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final AsyncValue<MonthBalance> balance;
  final AsyncValue<BudgetStatus> budget;
  final String currency;
  final String familyName;
  final VoidCallback onOpenBudget;
  final VoidCallback onOpenIncome;
  final VoidCallback onRetryBalance;
  final VoidCallback onRetryBudget;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = dark ? const Color(0xFF2547B8) : const Color(0xFF1E3FA8);
    final circleA = dark ? const Color(0xFF3158CC) : const Color(0xFF2A50C4);
    final circleB = dark ? const Color(0xFF2B4FC0) : const Color(0xFF2547B8);
    final monthName = DateFormat.MMMM().format(month);

    return Material(
      color: base,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -36,
            top: -36,
            child: CircleAvatar(radius: 75, backgroundColor: circleA),
          ),
          Positioned(
            right: 20,
            bottom: -60,
            child: CircleAvatar(radius: 65, backgroundColor: circleB),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Colors.white),
              child: balance.when(
                loading: () => _frame(
                  label: 'Loading…',
                  body: const SizedBox(
                    height: 88,
                    child: Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    ),
                  ),
                ),
                error: (_, _) => _frame(
                  label: monthName,
                  body: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 8),
                      const Text('Could not load the totals.'),
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.zero,
                        ),
                        onPressed: onRetryBalance,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
                data: (b) => _data(b, monthName),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The label row with the month switcher, then [body].
  Widget _frame({required String label, required Widget body}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(color: _heroMuted, fontSize: 12),
              ),
            ),
            _Chevron(
              icon: Icons.chevron_left,
              tooltip: 'Previous month',
              onPressed: onPrevious,
            ),
            _Chevron(
              icon: Icons.chevron_right,
              tooltip: 'Next month',
              onPressed: canGoForward ? onNext : null,
            ),
          ],
        ),
        body,
      ],
    );
  }

  Widget _data(MonthBalance b, String monthName) {
    final status = budget.value;
    final hasBudget = status != null && status.hasBudget;
    final over = hasBudget && status.state == BudgetState.over;

    final label = hasBudget
        ? (over ? 'Over budget · $monthName' : 'Left to spend · $monthName')
        : (b.saved ? 'Saved in $monthName' : 'Overspent in $monthName');
    final num? amount = hasBudget
        ? (over ? status.overBy : status.remaining)
        : b.balance;

    return _frame(
      label: label,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: onOpenBudget,
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '$currency ${formatAmount(amount)}',
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w600,
                        fontFeatures: tabularFigures,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  _chip(status, hasBudget, monthName),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: InkWell(
                  onTap: onOpenIncome,
                  child: _Figure(
                    label: 'Income',
                    value: '$currency ${formatAmount(b.income)}',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Figure(
                  label: 'Spent',
                  value: '$currency ${formatAmount(b.spent)}',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  familyName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFE3EBFF),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(BudgetStatus? status, bool hasBudget, String monthName) {
    var background = const Color(0xFF3A5ED0);
    var foreground = const Color(0xFFE3EBFF);
    IconData icon = Icons.trending_down;
    String text;
    VoidCallback? onTap;

    if (budget.isLoading && status == null) {
      text = 'Loading budget…';
      icon = Icons.hourglass_empty;
    } else if (status == null) {
      text = 'Could not load the budget. Retry';
      icon = Icons.refresh;
      onTap = onRetryBudget;
    } else if (!hasBudget) {
      text = 'No budget set for $monthName';
      icon = Icons.add;
      onTap = onOpenBudget;
    } else {
      final pct = NumberFormat('0.#').format(status.usedPercent);
      switch (status.state) {
        case BudgetState.over:
          background = const Color(0xFFFFD9D4);
          foreground = const Color(0xFF7A1F14);
          icon = Icons.error_outline;
          text = "You've exceeded your $monthName budget";
        case BudgetState.warning:
          background = const Color(0xFFFFE2A8);
          foreground = const Color(0xFF5A3A00);
          icon = Icons.warning_amber;
          text = "You've used $pct% of your $monthName budget";
        default:
          text = '$pct% of budget used';
      }
    }

    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: foreground),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              maxLines: 2,
              style: TextStyle(color: foreground, fontSize: 12),
            ),
          ),
        ],
      ),
    );
    return Align(
      alignment: Alignment.centerLeft,
      child: onTap == null ? chip : InkWell(onTap: onTap, child: chip),
    );
  }
}

class _Chevron extends StatelessWidget {
  const _Chevron({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      icon: Icon(icon),
      color: Colors.white,
      disabledColor: Colors.white38,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints.tightFor(width: 40, height: 40),
      padding: EdgeInsets.zero,
      onPressed: onPressed,
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: _heroMuted, fontSize: 12)),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              fontFeatures: tabularFigures,
            ),
          ),
        ),
      ],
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
