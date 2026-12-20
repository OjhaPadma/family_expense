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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: Colors.orangeAccent,
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(memberNamesProvider);
          ref.invalidate(familyMembersProvider);
          ref.invalidate(myFamilyProvider);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            const _Heading('Account'),
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text(myName ?? 'Your name'),
              subtitle: Text(email ?? ''),
              trailing: const Icon(Icons.edit),
              onTap: () => _editName(myName),
            ),
            const _Heading('Family'),
            ListTile(
              leading: const Icon(Icons.home_outlined),
              title: Text(widget.familyName),
              subtitle: Text(
                isAdmin ? 'You are the admin' : 'You are a member',
              ),
            ),
            if (widget.inviteCode != null)
              ListTile(
                leading: const Icon(Icons.person_add),
                title: const Text('Invite someone'),
                subtitle: const Text('Show the family invite code'),
                onTap: () =>
                    showInviteDialog(context, code: widget.inviteCode!),
              ),
            ...members.when(
              loading: () => const [
                Padding(
                  padding: EdgeInsets.all(16),
                  child: LinearProgressIndicator(),
                ),
              ],
              error: (_, _) => [
                ListTile(
                  title: const Text('Could not load the members.'),
                  trailing: TextButton(
                    onPressed: () => ref.invalidate(familyMembersProvider),
                    child: const Text('Retry'),
                  ),
                ),
              ],
              data: (list) => [
                for (final m in list)
                  ListTile(
                    leading: CircleAvatar(
                      child: Text(_initial(names[m.userId])),
                    ),
                    title: Text(
                      m.userId == me
                          ? '${names[m.userId] ?? 'You'} (you)'
                          : (names[m.userId] ?? 'Member'),
                    ),
                    trailing: m.isAdmin
                        ? const Chip(label: Text('Admin'))
                        : null,
                  ),
              ],
            ),
            const _Heading('Preferences'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Appearance'),
                  const SizedBox(height: 8),
                  SegmentedButton<ThemeMode>(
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
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.currency_exchange),
              title: const Text('Currency'),
              subtitle: Text(
                isAdmin
                    ? '${widget.currency} · shown for the whole family'
                    : '${widget.currency} · set by the family admin',
              ),
              trailing: isAdmin
                  ? TextButton(
                      onPressed: _changeCurrency,
                      child: const Text('Change'),
                    )
                  : null,
            ),
            const _Heading('Privacy'),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Everyone in your family can see the expenses, income and budget '
                'that any member adds. Only the person who added an entry can '
                'change or delete it.',
              ),
            ),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: OutlinedButton.icon(
                icon: const Icon(Icons.logout),
                label: const Text('Sign out'),
                onPressed: _signOut,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _initial(String? name) {
    final n = name?.trim() ?? '';
    return n.isEmpty ? '?' : n.characters.first.toUpperCase();
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}
