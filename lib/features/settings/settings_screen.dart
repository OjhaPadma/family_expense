import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/app_failure.dart';
import '../auth/auth_repository.dart';
import '../family/family_repository.dart';
import '../family/invite_dialog.dart';
import '../family/member_names.dart';

/// Currency codes offered in Settings. Changing it changes the symbol shown
/// only; stored amounts are never converted.
const supportedCurrencies = [
  'INR',
  'USD',
  'EUR',
  'GBP',
  'AED',
  'SGD',
  'AUD',
  'CAD',
  'JPY',
];

/// True only in the sample app (main_sample.dart), which has no sign-in.
final isSampleProvider = Provider<bool>((ref) => false);

/// The Settings tab: your account, your family, and app preferences.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({
    super.key,
    required this.familyId,
    required this.familyName,
    required this.currency,
    required this.inviteCode,
  });

  final String familyId;
  final String familyName;
  final String currency;
  final String? inviteCode;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  void _toast(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _editName(String? current) async {
    final controller = TextEditingController(text: current ?? '');
    final formKey = GlobalKey<FormState>();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Your name'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            maxLength: 50,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Name your family sees',
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Enter a name' : null,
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
                Navigator.pop(ctx, controller.text.trim());
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    final me = ref.read(currentUserIdProvider);
    if (name == null || me == null || !mounted) return;
    try {
      await ref.read(profileRepositoryProvider).updateDisplayName(me, name);
      ref.invalidate(memberNamesProvider);
      if (mounted) _toast('Name updated');
    } catch (e) {
      if (mounted) {
        _toast(
          AppFailure.from(
            e,
            fallback: 'Could not change your name. Try again.',
          ).message,
        );
      }
    }
  }

  Future<void> _changeCurrency() async {
    var picked = widget.currency;
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('Family currency'),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Only the symbol changes. Amounts already saved are not converted.',
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: RadioGroup<String>(
                    groupValue: picked,
                    onChanged: (v) => setDialog(() => picked = v ?? picked),
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final c in supportedCurrencies)
                          RadioListTile<String>(value: c, title: Text(c)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, picked),
              child: const Text('Change'),
            ),
          ],
        ),
      ),
    );
    if (code == null || code == widget.currency || !mounted) return;
    try {
      await ref
          .read(familyRepositoryProvider)
          .setCurrency(widget.familyId, code);
      ref.invalidate(myFamilyProvider);
      if (mounted) _toast('Currency changed to $code');
    } catch (e) {
      if (mounted) {
        _toast(
          AppFailure.from(
            e,
            fallback: 'Could not change the currency. Try again.',
          ).message,
        );
      }
    }
  }

  Future<void> _signOut() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (ok == true) await ref.read(authRepositoryProvider).signOut();
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserIdProvider);
    final email = ref.watch(currentUserEmailProvider);
    final names =
        ref.watch(memberNamesProvider).value ?? const <String, String>{};
    final members = ref.watch(familyMembersProvider);
    final myName = me == null ? null : names[me];
    final isAdmin =
        members.value?.any((m) => m.userId == me && m.isAdmin) ?? false;
    final themeMode = ref.watch(themeModeProvider);

    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(memberNamesProvider);
            ref.invalidate(familyMembersProvider);
            ref.invalidate(myFamilyProvider);
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              Text('Settings', style: text.headlineMedium),
              const SizedBox(height: 16),
              _Section(
                title: 'Account',
                children: [
                  Text('Display name', style: text.bodySmall),
                  const SizedBox(height: 4),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _editName(myName),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest.withValues(
                          alpha: 0.5,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              myName ?? 'Your name',
                              style: text.bodyLarge,
                            ),
                          ),
                          Icon(
                            Icons.edit_outlined,
                            size: 18,
                            color: scheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text('Email', style: text.bodySmall),
                  const SizedBox(height: 4),
                  Text(email ?? '', style: text.bodyLarge),
                ],
              ),
              const SizedBox(height: 16),
              _Section(
                title: 'Family',
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(widget.familyName, style: text.titleMedium),
                      ),
                      const SizedBox(width: 8),
                      _Badge(
                        isAdmin ? 'Admin' : 'Member',
                        color: scheme.primaryContainer,
                        onColor: scheme.onPrimaryContainer,
                      ),
                    ],
                  ),
                  Text(
                    isAdmin ? 'You are the admin' : 'You are a member',
                    style: text.bodySmall,
                  ),
                  if (widget.inviteCode != null) ...[
                    const SizedBox(height: 12),
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        backgroundColor: scheme.primaryContainer,
                        foregroundColor: scheme.onPrimaryContainer,
                      ),
                      icon: const Icon(Icons.person_add_outlined),
                      label: const Text('Invite someone'),
                      onPressed: () =>
                          showInviteDialog(context, code: widget.inviteCode!),
                    ),
                  ],
                  const SizedBox(height: 8),
                  ...members.when(
                    loading: () => const [
                      Padding(
                        padding: EdgeInsets.all(16),
                        child: LinearProgressIndicator(),
                      ),
                    ],
                    error: (_, _) => [
                      Row(
                        children: [
                          const Expanded(
                            child: Text('Could not load the members.'),
                          ),
                          TextButton(
                            onPressed: () =>
                                ref.invalidate(familyMembersProvider),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ],
                    data: (list) => [
                      for (var i = 0; i < list.length; i++) ...[
                        if (i > 0) const Divider(),
                        Container(
                          constraints: const BoxConstraints(minHeight: 48),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  list[i].userId == me
                                      ? '${names[list[i].userId] ?? 'You'} (you)'
                                      : (names[list[i].userId] ?? 'Member'),
                                  style: text.bodyLarge,
                                ),
                              ),
                              const SizedBox(width: 8),
                              if (list[i].isAdmin)
                                _Badge(
                                  'Admin',
                                  color: scheme.surfaceContainerHighest,
                                  onColor: scheme.onSurfaceVariant,
                                )
                              else
                                Text('Member', style: text.bodySmall),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _Section(
                title: 'Preferences',
                children: [
                  Text(
                    'Appearance',
                    style: text.bodySmall?.copyWith(color: scheme.onSurface),
                  ),
                  const SizedBox(height: 4),
                  SegmentedButton<ThemeMode>(
                    expandedInsets: EdgeInsets.zero,
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.system,
                        label: Text('System'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        label: Text('Light'),
                      ),
                      ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                    ],
                    selected: {themeMode},
                    onSelectionChanged: (s) =>
                        ref.read(themeModeProvider.notifier).set(s.first),
                  ),
                  const Divider(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Currency',
                              style: text.bodySmall?.copyWith(
                                color: scheme.onSurface,
                              ),
                            ),
                            Text(
                              isAdmin
                                  ? '${widget.currency} · shown for the whole family'
                                  : '${widget.currency} · set by the family admin',
                              style: text.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (isAdmin) ...[
                        const SizedBox(width: 8),
                        FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            backgroundColor: scheme.primaryContainer,
                            foregroundColor: scheme.onPrimaryContainer,
                          ),
                          onPressed: _changeCurrency,
                          child: const Text('Change'),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.visibility_outlined,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Everyone in your family can see the expenses, income '
                        'and budget that any member adds. Only the person who '
                        'added an entry can change or delete it.',
                        style: text.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (ref.watch(isSampleProvider))
                Text(
                  'Sample app with a made-up family. Nothing you enter leaves '
                  'this phone, and it resets when you close the app.',
                  textAlign: TextAlign.center,
                  style: text.bodyMedium,
                )
              else
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: scheme.error,
                    foregroundColor: scheme.onError,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  icon: const Icon(Icons.logout),
                  label: const Text('Sign out'),
                  onPressed: _signOut,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A bordered card with a small label on top.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.label, {required this.color, required this.onColor});

  final String label;
  final Color color;
  final Color onColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: onColor,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
