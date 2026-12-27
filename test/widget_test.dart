import 'dart:async';

import 'package:family_expense/app/theme.dart';
import 'package:family_expense/features/auth/auth_repository.dart';
import 'package:family_expense/features/auth/login_screen.dart';
import 'package:family_expense/features/expense/add_expense_screen.dart';
import 'package:family_expense/features/expense/category_repository.dart';
import 'package:family_expense/features/expense/expense.dart';
import 'package:family_expense/features/expense/expense_repository.dart';
import 'package:family_expense/features/family/family_setup_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// These tests render screens on their own with fake repositories. They do not
// start Supabase or the router, so they need no network or .dev.env values.

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository(this.error);

  final Object error;
  int signInCalls = 0;

  @override
  Future<void> signIn(String email, String password) async {
    signInCalls++;
    throw error;
  }
}

class _FakeExpenseRepository extends ExpenseRepository {
  final saved = <Map<String, Object?>>[];
  final edited = <Map<String, Object?>>[];

  @override
  Future<void> edit({
    required String id,
    required double amount,
    required String? categoryId,
    required String? note,
    required DateTime date,
  }) async {
    edited.add({
      'id': id,
      'amount': amount,
      'categoryId': categoryId,
      'note': note,
      'date': date,
    });
  }

  @override
  Future<void> add({
    required String familyId,
    required double amount,
    String? categoryId,
    String? note,
    DateTime? date,
  }) async {
    saved.add({
      'familyId': familyId,
      'amount': amount,
      'categoryId': categoryId,
      'note': note,
    });
  }
}

void main() {
  group('LoginScreen', () {
    testWidgets('does not call sign-in when the form is empty', (tester) async {
      final auth = _FakeAuthRepository(StateError('unused'));
      await tester.pumpWidget(ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(auth)],
        child: const MaterialApp(home: LoginScreen()),
      ));

      await tester.tap(find.text('Sign in'));
      await tester.pump();

      expect(find.text('Enter a valid email'), findsOneWidget);
      expect(find.text('Enter your password'), findsOneWidget);
      expect(auth.signInCalls, 0);
    });

    testWidgets('shows the confirm-email message when sign-in is refused',
        (tester) async {
      final auth = _FakeAuthRepository(const AuthApiException(
        'Email not confirmed',
        statusCode: '400',
        code: 'email_not_confirmed',
      ));
      await tester.pumpWidget(ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(auth)],
        child: const MaterialApp(home: LoginScreen()),
      ));

      await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'), 'a@b.com');
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Password'), 'secret1');
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();

      expect(auth.signInCalls, 1);
      expect(find.textContaining('confirm your email'), findsOneWidget);
    });
  });

  group('AddExpenseScreen', () {
    late _FakeExpenseRepository expenses;

    Future<void> openScreen(WidgetTester tester, {Expense? initial}) async {
      expenses = _FakeExpenseRepository();
      await tester.pumpWidget(ProviderScope(
        overrides: [
          expenseRepositoryProvider.overrideWithValue(expenses),
          categoriesProvider('fam-1').overrideWith(
            (ref) async => [const Category(id: 'cat-1', name: 'Groceries')],
          ),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          AddExpenseScreen(familyId: 'fam-1', initial: initial),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('rejects empty, malformed and zero amounts', (tester) async {
      await openScreen(tester);

      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      expect(find.text('Enter amount'), findsOneWidget);

      for (final bad in ['abc', '1.234']) {
        await tester.enterText(
            find.widgetWithText(TextFormField, 'Amount'), bad);
        await tester.tap(find.text('Save Expense'));
        await tester.pump();
        expect(find.text('Use a number with up to 2 decimals'), findsOneWidget,
            reason: 'amount "$bad"');
      }

      await tester.enterText(find.widgetWithText(TextFormField, 'Amount'), '0');
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      expect(find.text('Must be more than 0'), findsOneWidget);

      expect(expenses.saved, isEmpty);
    });

    testWidgets('requires a category before saving', (tester) async {
      await openScreen(tester);

      await tester.enterText(
          find.widgetWithText(TextFormField, 'Amount'), '12.50');
      await tester.tap(find.text('Save Expense'));
      await tester.pump();

      expect(find.text('Choose a category'), findsOneWidget);
      expect(expenses.saved, isEmpty);
      expect(find.byType(AddExpenseScreen), findsOneWidget);
    });

    testWidgets('saves a valid expense and closes the screen', (tester) async {
      await openScreen(tester);

      await tester.enterText(
          find.widgetWithText(TextFormField, 'Amount'), '12.50');
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Note (optional)'), 'Lunch');
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Groceries').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Expense'));
      await tester.pumpAndSettle();

      expect(expenses.saved, [
        {
          'familyId': 'fam-1',
          'amount': 12.5,
          'categoryId': 'cat-1',
          'note': 'Lunch',
        },
      ]);
      expect(find.byType(AddExpenseScreen), findsNothing);
    });

    testWidgets('edit mode prefills the form and saves the changes',
        (tester) async {
      await openScreen(
        tester,
        initial: Expense(
          id: 'e1',
          userId: 'u1',
          categoryId: 'cat-1',
          amount: 12.5,
          note: 'Lunch',
          spentOn: DateTime(2026, 12, 1),
        ),
      );

      expect(find.text('Edit Expense'), findsOneWidget);
      expect(find.text('12.50'), findsOneWidget);
      expect(find.text('Lunch'), findsOneWidget);
      expect(find.text('Groceries'), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextFormField, 'Amount'), '15');
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      expect(expenses.saved, isEmpty);
      expect(expenses.edited, [
        {
          'id': 'e1',
          'amount': 15.0,
          'categoryId': 'cat-1',
          'note': 'Lunch',
          'date': DateTime(2026, 12, 1),
        },
      ]);
      expect(find.byType(AddExpenseScreen), findsNothing);
    });

    testWidgets('edit mode asks for a new category when the old one is gone',
        (tester) async {
      await openScreen(
        tester,
        initial: Expense(
          id: 'e1',
          userId: 'u1',
          categoryId: 'deleted-category',
          amount: 5,
          note: null,
          spentOn: DateTime(2026, 12, 1),
        ),
      );

      await tester.tap(find.text('Save Changes'));
      await tester.pump();

      expect(find.text('Choose a category'), findsOneWidget);
      expect(expenses.edited, isEmpty);
    });

    for (final (name, load) in [
      ('loading', () => Completer<List<Category>>().future),
      ('failed', () => Future<List<Category>>.error('offline')),
    ]) {
      testWidgets('cannot save while categories are $name', (tester) async {
        await tester.pumpWidget(ProviderScope(
          retry: (_, _) => null,
          overrides: [
            categoriesProvider('fam-1').overrideWith((ref) => load()),
          ],
          child: const MaterialApp(home: AddExpenseScreen(familyId: 'fam-1')),
        ));
        await tester.pump();

        final save = tester.widget<ButtonStyleButton>(find.ancestor(
          of: find.text('Save Expense'),
          matching: find.bySubtype<ButtonStyleButton>(),
        ));
        expect(save.onPressed, isNull);
      });
    }

    testWidgets('the date picker opens for a day after today', (tester) async {
      await openScreen(
        tester,
        initial: Expense(
          id: 'e1',
          userId: 'u1',
          categoryId: 'cat-1',
          amount: 5,
          note: null,
          spentOn: DateTime.now().add(const Duration(days: 1)),
        ),
      );

      await tester.tap(find.byIcon(Icons.calendar_today));
      await tester.pumpAndSettle();

      expect(find.byType(DatePickerDialog), findsOneWidget);
    });
  });

  testWidgets('screen titles follow the dark theme', (tester) async {
    for (final (screen, title) in [
      (const AddExpenseScreen(familyId: 'fam-1'), 'Add Expense'),
      (FamilySetupScreen(onComplete: (_) {}), 'Set up your family'),
    ]) {
      await tester.pumpWidget(ProviderScope(
        key: UniqueKey(),
        overrides: [
          categoriesProvider('fam-1').overrideWith((ref) async => []),
        ],
        child: MaterialApp(theme: darkTheme, home: screen),
      ));
      await tester.pumpAndSettle();

      final color = DefaultTextStyle.of(tester.element(find.text(title)))
          .style
          .color;
      expect(color, darkTheme.appBarTheme.titleTextStyle!.color, reason: title);
    }
  });
}
