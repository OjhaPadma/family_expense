import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/amount.dart';
import '../../core/app_failure.dart';
import '../../core/money.dart';
import '../summary/month_picker.dart';
import 'budget_card.dart';
import 'budget_data.dart';

/// Set, change or remove the family's budget for a month, and see how spending
/// compares. One budget per family per month. Any family member can change it.
class BudgetScreen extends ConsumerStatefulWidget {
  const BudgetScreen({
    super.key,
    required this.familyId,
    required this.currency,
  });

  final String familyId;
  final String currency;

  @override
  ConsumerState<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends ConsumerState<BudgetScreen> {
  DateTime _month = firstOfMonth(DateTime.now());
  bool _busy = false;

  void _reload() => ref.invalidate(budgetStatusProvider);

  Future<double?> _askAmount(num? current) {
    final controller = TextEditingController(
      text: current == null ? '' : formatAmount(current),
    );
    final formKey = GlobalKey<FormState>();
    return showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Budget for ${DateFormat.yMMMM().format(_month)}'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Amount',
              prefixText: '${widget.currency} ',
            ),
            validator: validateAmount,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(ctx, double.parse(controller.text.trim()));
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      _reload();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(done)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppFailure.from(
                e,
                fallback: 'Could not save the budget. Try again.',
              ).message,
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _set(num? current) async {
    final amount = await _askAmount(current);
    if (amount == null || !mounted) return;
    await _run(
      () => ref
          .read(budgetRepositoryProvider)
          .save(widget.familyId, _month, amount),
      'Budget saved',
    );
  }

  Future<void> _remove() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove this budget?'),
        content: Text(
          'The budget for ${DateFormat.yMMMM().format(_month)} will be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(
      () => ref.read(budgetRepositoryProvider).remove(widget.familyId, _month),
      'Budget removed',
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(
      budgetStatusProvider((familyId: widget.familyId, month: _month)),
    );
    final current = status.value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Budget'),
        backgroundColor: Colors.orangeAccent,
      ),
      body: RefreshIndicator(
        onRefresh: () async => _reload(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            MonthPicker(
              month: _month,
              onChanged: (m) => setState(() => _month = m),
            ),
            BudgetCard(
              familyId: widget.familyId,
              month: _month,
              currency: widget.currency,
            ),
            const SizedBox(height: 16),
            if (current != null && current.hasBudget) ...[
              FilledButton(
                onPressed: _busy ? null : () => _set(current.budget),
                child: const Text('Change budget'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _busy ? null : _remove,
                child: const Text('Remove budget'),
              ),
            ] else if (current != null)
              FilledButton(
                onPressed: _busy ? null : () => _set(null),
                child: const Text('Set a budget'),
              ),
            const SizedBox(height: 16),
            const Text(
              'The budget is shared by the whole family. You are warned at 90% and again at 100% of it.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
