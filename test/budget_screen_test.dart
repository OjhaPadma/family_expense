import 'package:family_expense/features/budget/budget_data.dart';
import 'package:family_expense/features/budget/budget_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

const _none = BudgetStatus(
  budget: null, spent: 400, remaining: null, overBy: null, usedPercent: null,
  state: BudgetState.none,
);
const _ok = BudgetStatus(
  budget: 1000, spent: 400, remaining: 600, overBy: 0, usedPercent: 40,
  state: BudgetState.ok,
);

class _FakeBudgetRepository extends BudgetRepository {
  final saved = <({DateTime month, double amount})>[];
  final removed = <DateTime>[];
  Object? saveError;

  @override
  Future<void> save(String familyId, DateTime month, double amount) async {
    if (saveError != null) throw saveError!;
    saved.add((month: month, amount: amount));
  }

  @override
  Future<void> remove(String familyId, DateTime month) async => removed.add(month);
}

class _Harness {
  _Harness(this.status);

  BudgetStatus status;
  final repo = _FakeBudgetRepository();
  final keys = <({String familyId, DateTime month})>[];

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        budgetRepositoryProvider.overrideWithValue(repo),
        budgetStatusProvider.overrideWith((ref, key) async {
          keys.add(key);
          return status;
        }),
      ],
      child: const MaterialApp(
        home: BudgetScreen(familyId: 'f1', currency: 'INR'),
      ),
    ));
    await tester.pumpAndSettle();
  }
}

void main() {
  final now = DateTime.now();
  final month = DateTime(now.year, now.month);
  final monthName = DateFormat.MMMM().format(month);

  testWidgets('with no budget it says so and offers to set one', (tester) async {
    final h = _Harness(_none);
    await h.pump(tester);
    expect(find.text('No budget set for $monthName'), findsOneWidget);
    expect(find.text('Set a budget'), findsOneWidget);
    expect(find.text('Remove budget'), findsNothing);
    expect(h.keys.last.month, month);
  });

  testWidgets('setting a budget validates, saves it, and reloads',
      (tester) async {
    final h = _Harness(_none);
    await h.pump(tester);

    await tester.tap(find.text('Set a budget'));
    await tester.pumpAndSettle();
    expect(find.text('Budget for ${DateFormat.yMMMM().format(month)}'), findsOneWidget);

    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('Enter amount'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '0');
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('Must be more than 0'), findsOneWidget);
    expect(h.repo.saved, isEmpty);

    await tester.enterText(find.byType(TextFormField), '1500.50');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(h.repo.saved, [(month: month, amount: 1500.5)]);
    expect(find.text('Budget saved'), findsOneWidget);
    expect(h.keys.length, greaterThan(1)); // status was read again
  });

  testWidgets('changing a budget starts from the current amount',
      (tester) async {
    final h = _Harness(_ok);
    await h.pump(tester);
    expect(find.text('INR 1000.00'), findsOneWidget);

    await tester.tap(find.text('Change budget'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, '1000.00'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '2000');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(h.repo.saved.single.amount, 2000);
  });

  testWidgets('removing asks first and Cancel keeps the budget', (tester) async {
    final h = _Harness(_ok);
    await h.pump(tester);

    await tester.tap(find.text('Remove budget'));
    await tester.pumpAndSettle();
    expect(find.text('Remove this budget?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(h.repo.removed, isEmpty);

    await tester.tap(find.text('Remove budget'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(h.repo.removed, [month]);
    expect(find.text('Budget removed'), findsOneWidget);
  });

  testWidgets('a failed save keeps the screen and explains', (tester) async {
    final h = _Harness(_none);
    h.repo.saveError = StateError('boom');
    await h.pump(tester);

    await tester.tap(find.text('Set a budget'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '500');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Could not save the budget. Try again.'), findsOneWidget);
    expect(find.text('Set a budget'), findsOneWidget);
  });

  testWidgets('the month picker shows another month\'s budget', (tester) async {
    final h = _Harness(_none);
    await h.pump(tester);

    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();

    expect(h.keys.last.month, DateTime(now.year, now.month - 1));
  });
}
