import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// The first day of the month that [day] falls in.
DateTime firstOfMonth(DateTime day) => DateTime(day.year, day.month);

/// "‹ December 2026 ›". The forward arrow is disabled on the current month, so
/// the user cannot move into the future.
class MonthPicker extends StatelessWidget {
  const MonthPicker({super.key, required this.month, required this.onChanged});

  /// Any day in the shown month.
  final DateTime month;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final shown = firstOfMonth(month);
    final isCurrent = shown == firstOfMonth(DateTime.now());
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
            onPressed: () => onChanged(DateTime(shown.year, shown.month - 1)),
          ),
          Expanded(
            child: Text(
              DateFormat.yMMMM().format(shown),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
          ),
          IconButton(
            tooltip: 'Next month',
            icon: const Icon(Icons.chevron_right),
            onPressed: isCurrent
                ? null
                : () => onChanged(DateTime(shown.year, shown.month + 1)),
          ),
        ],
      ),
    );
  }
}
