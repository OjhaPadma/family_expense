import 'package:family_expense/app/theme.dart';
import 'package:family_expense/features/auth/auth_repository.dart';
import 'package:family_expense/features/family/family_repository.dart';
import 'package:family_expense/features/family/member_names.dart';
import 'package:family_expense/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeProfiles extends ProfileRepository {
  final renamed = <String>[];
  @override
  Future<void> updateDisplayName(String userId, String name) async =>
      renamed.add(name);
}

class _FakeFamily extends FamilyRepository {
  final currencies = <String>[];
  @override
  Future<void> setCurrency(String familyId, String code) async =>
      currencies.add(code);
}

class _FakeAuth extends AuthRepository {
  int signOuts = 0;
  @override
  Future<void> signOut() async => signOuts++;
}

class _Harness {
  _Harness({required this.admin});

  final bool admin;
  final profiles = _FakeProfiles();
  final family = _FakeFamily();
  final auth = _FakeAuth();

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          profileRepositoryProvider.overrideWithValue(profiles),
          familyRepositoryProvider.overrideWithValue(family),
          authRepositoryProvider.overrideWithValue(auth),
          currentUserIdProvider.overrideWithValue('u1'),
          currentUserEmailProvider.overrideWithValue('me@example.com'),
          myFamilyProvider.overrideWith(
            (ref) async => {'id': 'f1', 'name': 'My family'},
          ),
          memberNamesProvider.overrideWith(
            (ref) async => {'u1': 'Padma', 'u2': 'Asha'},
          ),
          familyMembersProvider.overrideWith(
            (ref) async => [
              FamilyMember(userId: 'u1', role: admin ? 'admin' : 'member'),
              FamilyMember(userId: 'u2', role: admin ? 'member' : 'admin'),
            ],
          ),
        ],
        child: const MaterialApp(
          home: SettingsScreen(
            familyId: 'f1',
            familyName: 'My family',
            currency: 'INR',
            inviteCode: 'ab12cd34',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets('shows your account, the family and its members', (tester) async {
    await _Harness(admin: true).pump(tester);

    expect(find.text('Padma'), findsOneWidget);
    expect(find.text('me@example.com'), findsOneWidget);
    expect(find.text('My family'), findsOneWidget);
    expect(find.text('You are the admin'), findsOneWidget);
    expect(find.text('Padma (you)'), findsOneWidget);
    expect(find.text('Asha'), findsOneWidget);
    expect(find.text('Admin'), findsNWidgets(2)); // family badge and your row
    expect(find.text('Invite someone'), findsOneWidget);
    expect(
      find.textContaining('Everyone in your family can see'),
      findsOneWidget,
    );
  });

  testWidgets('changing your name validates and saves', (tester) async {
    final h = _Harness(admin: false);
    await h.pump(tester);

    await tester.tap(find.text('Padma'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '   ');
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('Enter a name'), findsOneWidget);
    expect(h.profiles.renamed, isEmpty);

    await tester.enterText(find.byType(TextFormField), ' Padma O ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(h.profiles.renamed, ['Padma O']);
    expect(find.text('Name updated'), findsOneWidget);
  });

  testWidgets('the admin can change the currency, with a warning', (
    tester,
  ) async {
    final h = _Harness(admin: true);
    await h.pump(tester);
    expect(find.text('INR · shown for the whole family'), findsOneWidget);

    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    expect(find.textContaining('not converted'), findsOneWidget);

    await tester.tap(find.text('USD'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Change'),
      ),
    );
    await tester.pumpAndSettle();

    expect(h.family.currencies, ['USD']);
    expect(find.text('Currency changed to USD'), findsOneWidget);
  });

  testWidgets('a member sees the currency but cannot change it', (
    tester,
  ) async {
    await _Harness(admin: false).pump(tester);
    expect(find.text('You are a member'), findsOneWidget);
    expect(find.text('INR · set by the family admin'), findsOneWidget);
    expect(find.text('Change'), findsNothing);
  });

  testWidgets('picking Dark applies and is remembered', (tester) async {
    await _Harness(admin: false).pump(tester);
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('theme_mode'), 'dark');
  });

  testWidgets('sign out asks first', (tester) async {
    final h = _Harness(admin: false);
    await h.pump(tester);

    await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign out?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(h.auth.signOuts, 0);

    await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Sign out'));
    await tester.pumpAndSettle();
    expect(h.auth.signOuts, 1);
  });
}
