import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_failure.dart';
import 'family_repository.dart';

enum _SetupMode { create, join }

/// Lets a signed-in user without a family either create one or join one with
/// an invite code. Calls [onComplete] with the family id once it succeeds.
class FamilySetupScreen extends ConsumerStatefulWidget {
  const FamilySetupScreen({super.key, required this.onComplete});

  final void Function(String familyId) onComplete;

  @override
  ConsumerState<FamilySetupScreen> createState() => _FamilySetupScreenState();
}

class _FamilySetupScreenState extends ConsumerState<FamilySetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _codeController = TextEditingController();
  _SetupMode _mode = _SetupMode.create;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final repo = ref.read(familyRepositoryProvider);
    try {
      final familyId = _mode == _SetupMode.create
          ? await repo.create(_nameController.text.trim())
          : await repo.join(_codeController.text);
      if (!mounted) return;
      widget.onComplete(familyId);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _mode == _SetupMode.create
            ? AppFailure.from(
                e,
                fallback: 'Could not create the family. Try again.',
              ).message
            : AppFailure.fromJoinFamily(e).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final creating = _mode == _SetupMode.create;
    const border = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(40)),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Set up your family',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              SegmentedButton<_SetupMode>(
                segments: const [
                  ButtonSegment(
                    value: _SetupMode.create,
                    label: Text('Create'),
                    icon: Icon(Icons.add_home),
                  ),
                  ButtonSegment(
                    value: _SetupMode.join,
                    label: Text('Join'),
                    icon: Icon(Icons.group_add),
                  ),
                ],
                selected: {_mode},
                onSelectionChanged: _busy
                    ? null
                    : (s) => setState(() {
                        _mode = s.first;
                        _error = null;
                      }),
              ),
              const SizedBox(height: 24),
              Text(
                creating
                    ? 'Give your family a name. You can invite others afterwards.'
                    : 'Enter the invite code someone in your family shared with you.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              if (creating)
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Family name',
                    border: border,
                  ),
                  textCapitalization: TextCapitalization.words,
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Enter a family name'
                      : null,
                )
              else
                TextFormField(
                  controller: _codeController,
                  decoration: const InputDecoration(
                    labelText: 'Invite code',
                    border: border,
                  ),
                  autocorrect: false,
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Enter the invite code'
                      : null,
                ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        creating ? 'Create family' : 'Join family',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
