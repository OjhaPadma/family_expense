import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/money.dart';
import 'budget_data.dart';

const _okColor = Color(0xFF4CAF50);
const _warningColor = Color(0xFFF9A825);
const _overColor = Color(0xFFD32F2F);

Color budgetColor(BudgetState s) => switch (s) {
  BudgetState.ok => _okColor,
  BudgetState.warning => _warningColor,
  BudgetState.over => _overColor,
  BudgetState.none => Colors.grey,
};

/// How a month's spending compares with its budget: a progress bar, what is
/// spent and left, and, at 90% and at 100%, a coloured message. Shown on Home
/// and on the Budget screen. [onTap] opens the Budget screen from Home.
class BudgetCard extends ConsumerWidget {
  const BudgetCard({
    super.key,
    required this.familyId,
    required this.month,
    required this.currency,
    this.onTap,
  });

  final String familyId;
  final DateTime month;
  final String currency;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final monthName = DateFormat.MMMM().format(month);
    final status = ref.watch(
      budgetStatusProvider((familyId: familyId, month: month)),
    );

    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: status.when(
            loading: () => const SizedBox(
              height: 56,
              child: Center(child: LinearProgressIndicator()),
            ),
            error: (_, _) => Row(
              children: [
                const Expanded(child: Text('Could not load the budget.')),
                TextButton(
                  onPressed: () => ref.invalidate(budgetStatusProvider),
                  child: const Text('Retry'),
                ),
              ],
            ),
            data: (s) => s.hasBudget
                ? _withBudget(context, s, monthName)
                : _noBudget(context, monthName),
          ),
        ),
      ),
    );
  }

  Widget _noBudget(BuildContext context, String monthName) {
    return Row(
      children: [
        const Icon(Icons.savings_outlined),
        const SizedBox(width: 12),
        Expanded(child: Text('No budget set for $monthName')),
        if (onTap != null)
          TextButton(onPressed: onTap, child: const Text('Set a budget')),
      ],
    );
  }

  Widget _withBudget(BuildContext context, BudgetStatus s, String monthName) {
    final color = budgetColor(s.state);
    final progress = ((s.usedPercent ?? 0) / 100).clamp(0, 1).toDouble();
    final over = s.state == BudgetState.over;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          children: [
            Text(
              'Budget for $monthName',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Text(
              '$currency ${formatAmount(s.budget)}',
              style: const TextStyle(
                fontFeatures: tabularFigures,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 10,
            color: color,
            backgroundColor: color.withValues(alpha: 0.2),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          runSpacing: 4,
          children: [
            Text('Spent $currency ${formatAmount(s.spent)}'),
            Text(
              over
                  ? '$currency ${formatAmount(s.overBy)} over budget'
                  : '$currency ${formatAmount(s.remaining)} left',
              style: TextStyle(
                fontFeatures: tabularFigures,
                color: over ? color : null,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        if (s.state == BudgetState.warning || over) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: color),
            ),
            child: Row(
              children: [
                Icon(
                  over ? Icons.error_outline : Icons.warning_amber,
                  color: color,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    over
                        ? "You've exceeded your $monthName budget by $currency ${formatAmount(s.overBy)}."
                        : "You've used ${NumberFormat('0.#').format(s.usedPercent)}% of your $monthName budget.",
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
