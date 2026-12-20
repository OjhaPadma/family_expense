import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/amount.dart';
import '../../core/app_failure.dart';
import '../../core/money.dart';
import 'income.dart';

/// Adds income, or edits it when [initial] is given. Pops with `true` after a
/// successful save. Source is one of [incomeSources]; "Other" asks for a name.
class AddIncomeScreen extends ConsumerStatefulWidget {
  const AddIncomeScreen({super.key, required this.familyId, this.initial});

  final String familyId;
  final Income? initial;

  @override
  ConsumerState<AddIncomeScreen> createState() => _AddIncomeScreenState();
}

class _AddIncomeScreenState extends ConsumerState<AddIncomeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _otherController = TextEditingController();
  final _noteController = TextEditingController();
  String? _source;
  DateTime _receivedOn = DateTime.now();
  bool _saving = false;
  bool _sourceMissing = false;

  bool get _editing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final i = widget.initial;
    if (i != null) {
      _amountController.text = formatAmount(i.amount);
      _noteController.text = i.note ?? '';
      _receivedOn = i.receivedOn;
      if (incomeSources.contains(i.source) && i.source != 'Other') {
        _source = i.source;
      } else {
        _source = 'Other';
        _otherController.text = i.source;
      }
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _otherController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _receivedOn,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _receivedOn = picked);
  }

  Future<void> _save() async {
    final formOk = _formKey.currentState!.validate();
    setState(() => _sourceMissing = _source == null);
    if (!formOk || _source == null) return;

    setState(() => _saving = true);
    final repo = ref.read(incomeRepositoryProvider);
    final amount = double.parse(_amountController.text.trim());
    final source = _source == 'Other' ? _otherController.text.trim() : _source!;
    final noteText = _noteController.text.trim();
    final note = noteText.isEmpty ? null : noteText;
    try {
      if (_editing) {
        await repo.edit(
          id: widget.initial!.id,
          amount: amount,
          source: source,
          note: note,
          date: _receivedOn,
        );
      } else {
        await repo.add(
          familyId: widget.familyId,
          amount: amount,
          source: source,
          note: note,
          date: _receivedOn,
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
              fallback: 'Could not save the income. Try again.',
            ).message,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const border = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(40)),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Edit Income' : 'Add Income'),
        backgroundColor: Colors.orangeAccent,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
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
              const SizedBox(height: 16),
              Text('Source', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final s in incomeSources)
                    ChoiceChip(
                      label: Text(s),
                      selected: _source == s,
                      onSelected: (_) => setState(() {
                        _source = s;
                        _sourceMissing = false;
                      }),
                    ),
                ],
              ),
              if (_sourceMissing)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Choose a source',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ),
              if (_source == 'Other') ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _otherController,
                  maxLength: 50,
                  decoration: const InputDecoration(
                    labelText: 'Source name',
                    border: border,
                  ),
                  textCapitalization: TextCapitalization.words,
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Enter the source'
                      : null,
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteController,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Note (optional)',
                  border: border,
                ),
                textCapitalization: TextCapitalization.sentences,
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_today),
                label: Text(DateFormat.yMMMd().format(_receivedOn)),
                onPressed: _pickDate,
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(_editing ? 'Save Changes' : 'Save Income'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
