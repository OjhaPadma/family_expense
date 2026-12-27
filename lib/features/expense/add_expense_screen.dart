import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/amount.dart';
import '../../core/app_failure.dart';
import '../../core/dates.dart';
import '../../core/money.dart';
import 'category_repository.dart';
import 'expense.dart';
import 'expense_repository.dart';

/// Adds an expense, or edits one when [initial] is given. Pops with `true`
/// after a successful save.
class AddExpenseScreen extends ConsumerStatefulWidget {
  const AddExpenseScreen({super.key, required this.familyId, this.initial});

  final String familyId;
  final Expense? initial;

  @override
  ConsumerState<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends ConsumerState<AddExpenseScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  String? _categoryId;
  DateTime _spentOn = DateTime.now();
  bool _saving = false;

  bool get _editing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final e = widget.initial;
    if (e != null) {
      _amountController.text = formatAmount(e.amount);
      _noteController.text = e.note ?? '';
      _categoryId = e.categoryId;
      _spentOn = e.spentOn;
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _spentOn,
      firstDate: DateTime(2000),
      lastDate: lastPickableDay(_spentOn),
    );
    if (picked != null) setState(() => _spentOn = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final note = _noteController.text.trim();
      final repo = ref.read(expenseRepositoryProvider);
      final amount = double.parse(_amountController.text.trim());
      if (_editing) {
        await repo.edit(
          id: widget.initial!.id,
          amount: amount,
          categoryId: _categoryId,
          note: note.isEmpty ? null : note,
          date: _spentOn,
        );
      } else {
        await repo.add(
          familyId: widget.familyId,
          amount: amount,
          categoryId: _categoryId,
          note: note.isEmpty ? null : note,
          date: _spentOn,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppFailure.from(
              e,
              fallback: 'Could not save the expense. Try again.',
            ).message,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider(widget.familyId));
    const border = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(40)),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Edit Expense' : 'Add Expense'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              const SizedBox(height: 24),
              Text(
                _editing ? 'Change this expense' : 'Add Your Expense Here!!',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 32),
              TextFormField(
                controller: _amountController,
                decoration: const InputDecoration(
                  labelText: 'Amount',
                  border: border,
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: validateAmount,
              ),
              const SizedBox(height: 12),
              categories.when(
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => Row(
                  children: [
                    const Expanded(child: Text('Could not load categories')),
                    TextButton(
                      onPressed: () =>
                          ref.invalidate(categoriesProvider(widget.familyId)),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
                data: (items) => DropdownButtonFormField<String>(
                  isExpanded: true,
                  // A category deleted since this expense was saved is not in
                  // the list, so ask the user to pick another.
                  initialValue: items.any((c) => c.id == _categoryId)
                      ? _categoryId
                      : null,
                  decoration: InputDecoration(
                    labelText: 'Category',
                    border: border,
                    helperText: items.isEmpty
                        ? 'This family has no categories yet.'
                        : null,
                  ),
                  items: items
                      .map(
                        (c) => DropdownMenuItem<String>(
                          value: c.id,
                          child: Text(c.name),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setState(() => _categoryId = value),
                  validator: (value) =>
                      value == null ? 'Choose a category' : null,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteController,
                decoration: const InputDecoration(
                  labelText: 'Note (optional)',
                  border: border,
                ),
                textCapitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_today),
                label: Text(DateFormat.yMMMd().format(_spentOn)),
                onPressed: _pickDate,
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        Icons.save,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                label: Text(
                  _editing ? 'Save Changes' : 'Save Expense',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                // Without the dropdown nothing checks the category.
                onPressed: _saving || categories is! AsyncData ? null : _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
