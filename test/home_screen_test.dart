import 'dart:async';

import 'package:family_expense/features/auth/auth_repository.dart';
import 'package:family_expense/features/budget/budget_data.dart';
import 'package:family_expense/features/expense/category_repository.dart';
import 'package:family_expense/features/expense/expense.dart';
import 'package:family_expense/features/expense/expense_repository.dart';
import 'package:family_expense/features/family/family_repository.dart';
import 'package:family_expense/features/family/member_names.dart';
import 'package:family_expense/features/history/history_query.dart';
import 'package:family_expense/features/home/home_screen.dart';
import 'package:family_expense/features/summary/month_balance.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

String _day(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

Map<String, dynamic> _row(String id, String user, String? cat, Object amount,
        String? note, DateTime day) =>
    {
      'id': id,
      'user_id': user,
      'category_id': cat,
      'amount': amount,
      'note': note,
      'spent_on': _day(day),
    };

class _FakeExpenseRepository extends ExpenseRepository {
  _FakeExpenseRepository({this.deleteError});

  final Object? deleteError;
  final deleted = <String>[];

  @override
  Future<void> delete(String id) async {
    if (deleteError != null) throw deleteError!;
    deleted.add(id);
  }
}

var historyLoads = 0;
final historyQueries = <HistoryQuery>[];
var nameLoads = 0;
final monthKeys = <({String familyId, DateTime month})>[];
Object? monthError;
BudgetStatus budgetStatus = const BudgetStatus(
  budget: null,
  spent: 400,
  remaining: null,
  overBy: null,
  usedPercent: null,
  state: BudgetState.none,
);

Future<void> _pump(
  WidgetTester tester, {
  required Stream<List<Map<String, dynamic>>> Function() feed,
  ExpenseRepository? repo,
}) async {
  // A tall screen, so every part of the list is built.
  tester.view.physicalSize = const Size(800, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(routes: [
    GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
    GoRoute(
      path: '/income',
      builder: (_, _) => const Scaffold(body: Text('income-screen')),
    ),
    GoRoute(
      path: '/budgets',
      builder: (_, _) => const Scaffold(body: Text('budget-screen')),
    ),
    GoRoute(
      path: '/transactions',
      builder: (_, _) => const Scaffold(body: Text('history-screen')),
    ),
    GoRoute(
      path: '/expenses/new',
      builder: (_, _) => const Scaffold(body: Text('new-screen')),
    ),
    GoRoute(
      path: '/expenses/:id/edit',
      builder: (_, s) =>
          Scaffold(body: Text('edit-screen-${s.pathParameters['id']}')),
    ),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      myFamilyProvider.overrideWith((ref) async => {
            'id': 'f1',
            'name': 'My family',
            'currency': 'INR',
            'invite_code': 'ab12cd34',
          }),
      expensesProvider('f1').overrideWith((ref) => feed()),
      budgetStatusProvider.overrideWith((ref, key) async => budgetStatus),
      monthBalanceProvider.overrideWith((ref, key) async {
        monthKeys.add(key);
        if (monthError != null) throw monthError!;
        return const MonthBalance(
          income: 2000,
          spent: 1234.5,
          balance: 765.5,
          saved: true,
          incomeCount: 1,
          expenseCount: 3,
        );
      }),
      historyProvider.overrideWith((ref, q) async {
        historyLoads++;
        historyQueries.add(q);
        final rows = await ref.watch(expensesProvider('f1').future);
        return rows
            .map(Expense.fromMap)
            .where((e) => q.from == null || !e.spentOn.isBefore(q.from!))
            .where((e) => q.to == null || !e.spentOn.isAfter(q.to!))
            .take(q.limit)
            .toList();
      }),
      categoriesProvider('f1').overrideWith(
        (ref) async => [const Category(id: 'c1', name: 'Groceries')],
      ),
      memberNamesProvider.overrideWith((ref) async {
        nameLoads++;
        return {'u1': 'Me', 'u2': 'Asha'};
      }),
      currentUserIdProvider.overrideWithValue('u1'),
      if (repo != null) expenseRepositoryProvider.overrideWithValue(repo),
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
}

Future<void> _pumpWithCurrentBudget(WidgetTester tester) =>
    _pump(tester, feed: () => Stream.value([_row('1', 'u1', 'c1', 5, 'Tea', DateTime.now())]));

void main() {
  final now = DateTime.now();

  setUp(() {
    monthKeys.clear();
    monthError = null;
    budgetStatus = const BudgetStatus(
      budget: null,
      spent: 400,
      remaining: null,
      overBy: null,
      usedPercent: null,
      state: BudgetState.none,
    );
  });
  // Recent expenses are one month only, so on the 1st there is no earlier day.
  final yesterday = DateTime(now.year, now.month, now.day > 1 ? now.day - 1 : 1);
  final yesterdayLabel = now.day > 1 ? findsOneWidget : findsNothing;

  // u1 is the signed-in user: rows 1 and 3 are theirs, row 2 is Asha's.
  Stream<List<Map<String, dynamic>>> threeRows() => Stream.value([
        _row('1', 'u1', 'c1', 12.5, 'Milk', now),
        _row('2', 'u2', null, '300', null, now),
        _row('3', 'u1', 'c1', 40, 'Eggs', yesterday),
      ]);

  testWidgets('deleting on Home reloads History', (tester) async {
    final repo = _FakeExpenseRepository();
    await _pump(tester, feed: threeRows, repo: repo);
    final sub = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    ).listen(historyProvider(const HistoryQuery(familyId: 'f1')), (_, _) {});
    addTearDown(sub.close);
    await tester.pumpAndSettle();
    final before = historyLoads;

    await tester.drag(find.text('Milk'), const Offset(-700, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();

    expect(repo.deleted, ['1']);
    expect(historyLoads, greaterThan(before));
  });

  testWidgets('Recent expenses follow the chosen month', (tester) async {
    final lastMonth = DateTime(now.year, now.month - 1, 10);
    await _pump(
      tester,
      feed: () => Stream.value([
        _row('1', 'u1', 'c1', 5, 'This one', now),
        _row('2', 'u1', 'c1', 6, 'Older one', lastMonth),
      ]),
    );
    expect(find.text('This one'), findsOneWidget);
    expect(find.text('Older one'), findsNothing);

    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();

    expect(find.text('Older one'), findsOneWidget);
    expect(find.text('This one'), findsNothing);
    expect(historyQueries.last.from, DateTime(now.year, now.month - 1));
    expect(historyQueries.last.to, DateTime(now.year, now.month, 0));
  });

  testWidgets('an expense from a new member reloads the names', (tester) async {
    final feed = StreamController<List<Map<String, dynamic>>>();
    addTearDown(feed.close);
    feed.add([_row('1', 'u1', 'c1', 5, 'Tea', now)]);
    await _pump(tester, feed: () => feed.stream);
    final before = nameLoads;

    feed.add([_row('2', 'u3', 'c1', 7, 'Bread', now)]);
    await tester.pumpAndSettle();

    expect(nameLoads, before + 1);
  });

  group('dashboard', () {
    testWidgets('shows the month, its total and the recent expenses',
        (tester) async {
      await _pump(tester, feed: threeRows);

      expect(find.text('My family'), findsOneWidget);
      expect(find.text(DateFormat.yMMMM().format(now)), findsOneWidget);
      expect(find.text('Saved this month'), findsOneWidget);
      expect(find.text('Spent in ${DateFormat.MMMM().format(now)}'),
          findsOneWidget);
      expect(find.text('3 expenses'), findsOneWidget);
      expect(find.text('INR 1234.50'), findsOneWidget);
      expect(find.text('Income'), findsOneWidget);
      expect(find.text('+INR 2000.00'), findsOneWidget);
      expect(find.text('+INR 765.50'), findsOneWidget);
      expect(monthKeys.last.familyId, 'f1');
      expect(monthKeys.last.month, DateTime(now.year, now.month));

      expect(find.text('Recent expenses'), findsOneWidget);
      expect(find.text('Milk'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget); // day labels
      expect(find.text('Yesterday'), yesterdayLabel);
      expect(find.text('Groceries · paid by you'), findsNWidgets(2));
      expect(find.text('INR 12.50'), findsOneWidget);
      expect(find.text('Uncategorized'), findsOneWidget); // title: no note, no category
      expect(find.text('Uncategorized · paid by Asha'), findsOneWidget);
      expect(find.text('INR 300.00'), findsOneWidget);
    });

    testWidgets('the month picker moves back, and cannot go past this month',
        (tester) async {
      await _pump(tester, feed: threeRows);
      final next = find.widgetWithIcon(IconButton, Icons.chevron_right);
      expect(tester.widget<IconButton>(next).onPressed, isNull);

      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();

      final previous = DateTime(now.year, now.month - 1);
      expect(find.text(DateFormat.yMMMM().format(previous)), findsOneWidget);
      expect(monthKeys.last.month, previous);
      expect(tester.widget<IconButton>(next).onPressed, isNotNull);

      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
      expect(monthKeys.last.month, DateTime(now.year, now.month));
    });

    testWidgets('lists only the 5 most recent, and View all opens History',
        (tester) async {
      await _pump(
        tester,
        feed: () => Stream.value([
          for (var i = 1; i <= 7; i++) _row('$i', 'u1', 'c1', i, 'Item $i', now),
        ]),
      );
      expect(find.text('Item 5'), findsOneWidget);
      expect(find.text('Item 6'), findsNothing);
      expect(find.text('Item 7'), findsNothing);

      await tester.tap(find.text('View all'));
      await tester.pumpAndSettle();
      expect(find.text('history-screen'), findsOneWidget);
    });

    testWidgets('an empty family sees a prompt to add the first expense',
        (tester) async {
      await _pump(tester, feed: () => Stream.value([]));
      expect(
        find.text('No expenses in ${DateFormat.MMMM().format(now)}.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Add expense'));
      await tester.pumpAndSettle();
      expect(find.text('new-screen'), findsOneWidget);
    });

    testWidgets('a failed feed shows Retry that reloads', (tester) async {
      var calls = 0;
      await _pump(
        tester,
        feed: () {
          calls++;
          return calls == 1
              ? Stream.error(StateError('boom'))
              : Stream.value([_row('1', 'u1', 'c1', 5, 'Tea', now)]);
        },
      );
      expect(find.text('Could not load expenses.'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Tea'), findsOneWidget);
      expect(find.text('Could not load expenses.'), findsNothing);
    });

    testWidgets('with no budget it offers to set one', (tester) async {
      await _pump(tester, feed: threeRows);
      final chip = find.text('No budget set for ${DateFormat.MMMM().format(now)}');
      expect(chip, findsOneWidget);

      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(find.text('budget-screen'), findsOneWidget);
    });

    testWidgets('a budget shows spent, what is left and no alert while fine',
        (tester) async {
      budgetStatus = const BudgetStatus(
        budget: 1000,
        spent: 400,
        remaining: 600,
        overBy: 0,
        usedPercent: 40,
        state: BudgetState.ok,
      );
      await _pumpWithCurrentBudget(tester);
      expect(find.text('${DateFormat.MMMM().format(now)} budget'),
          findsOneWidget);
      expect(find.text('INR 600.00 left'), findsOneWidget);
      expect(find.text('INR 400.00 spent'), findsOneWidget);
      expect(find.text('INR 1000.00 limit'), findsOneWidget);
      expect(find.textContaining("You've"), findsNothing);
    });

    testWidgets('at 90% it warns', (tester) async {
      budgetStatus = const BudgetStatus(
        budget: 1000,
        spent: 920,
        remaining: 80,
        overBy: 0,
        usedPercent: 92,
        state: BudgetState.warning,
      );
      await _pumpWithCurrentBudget(tester);
      expect(find.textContaining("You've used 92% of your"), findsOneWidget);
    });

    testWidgets('past 100% it says how far over', (tester) async {
      budgetStatus = const BudgetStatus(
        budget: 1000,
        spent: 1250,
        remaining: 0,
        overBy: 250,
        usedPercent: 125,
        state: BudgetState.over,
      );
      await _pumpWithCurrentBudget(tester);
      expect(find.text('INR 250.00 over'), findsOneWidget);
      expect(find.textContaining("You've exceeded your"), findsOneWidget);
    });

    testWidgets('a failed total shows Retry that reloads it', (tester) async {
      await _pump(tester, feed: threeRows);
      monthError = StateError('boom');
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();
      expect(find.text('Could not load the totals.'), findsOneWidget);
      expect(find.text('Recent expenses'), findsOneWidget); // the rest still works

      monthError = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('INR 1234.50'), findsOneWidget);
    });

    testWidgets('tapping Income opens the income list', (tester) async {
      await _pump(tester, feed: threeRows);
      await tester.tap(find.text('Income'));
      await tester.pumpAndSettle();
      expect(find.text('income-screen'), findsOneWidget);
    });
  });

  group('edit and delete', () {
    testWidgets('only the payer can swipe to delete', (tester) async {
      await _pump(tester, feed: threeRows, repo: _FakeExpenseRepository());
      expect(find.byType(Dismissible), findsNWidgets(2)); // rows 1 and 3
    });

    testWidgets('tapping your own expense opens it for editing',
        (tester) async {
      await _pump(tester, feed: threeRows, repo: _FakeExpenseRepository());
      await tester.tap(find.text('Milk'));
      await tester.pumpAndSettle();
      expect(find.text('edit-screen-1'), findsOneWidget);
    });

    testWidgets("tapping someone else's expense does nothing", (tester) async {
      await _pump(tester, feed: threeRows, repo: _FakeExpenseRepository());
      await tester.tap(find.text('Uncategorized · paid by Asha'));
      await tester.pumpAndSettle();
      expect(find.textContaining('edit-screen'), findsNothing);
    });

    testWidgets('swipe, confirm, then the delete happens after 5 seconds',
        (tester) async {
      final repo = _FakeExpenseRepository();
      await _pump(tester, feed: threeRows, repo: repo);

      await tester.drag(find.text('Milk'), const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(find.text('Delete this expense?'), findsOneWidget);
      expect(repo.deleted, isEmpty);

      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Milk'), findsNothing);
      expect(find.text('Expense deleted'), findsOneWidget);
      expect(repo.deleted, isEmpty); // still inside the undo window

      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(repo.deleted, ['1']);
      expect(find.text('Milk'), findsNothing);
    });

    testWidgets('Undo brings the expense back and never deletes it',
        (tester) async {
      final repo = _FakeExpenseRepository();
      await _pump(tester, feed: threeRows, repo: repo);

      await tester.drag(find.text('Milk'), const Offset(-600, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Milk'), findsNothing);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 6));

      expect(find.text('Milk'), findsOneWidget);
      expect(repo.deleted, isEmpty);
    });

    testWidgets('Cancel in the confirm dialog keeps the expense',
        (tester) async {
      final repo = _FakeExpenseRepository();
      await _pump(tester, feed: threeRows, repo: repo);

      await tester.drag(find.text('Milk'), const Offset(-600, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 6));

      expect(find.text('Milk'), findsOneWidget);
      expect(repo.deleted, isEmpty);
    });

    testWidgets('a failed delete brings the expense back with a message',
        (tester) async {
      final repo = _FakeExpenseRepository(deleteError: StateError('nope'));
      await _pump(tester, feed: threeRows, repo: repo);

      await tester.drag(find.text('Milk'), const Offset(-600, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();

      expect(find.text('Milk'), findsOneWidget);
      expect(find.text('Could not delete the expense. Try again.'), findsOneWidget);
    });

    testWidgets('long-press offers Edit and Delete on your own expense',
        (tester) async {
      final repo = _FakeExpenseRepository();
      await _pump(tester, feed: threeRows, repo: repo);

      await tester.longPress(find.text('Milk'));
      await tester.pumpAndSettle();
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);

      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete this expense?'), findsOneWidget);
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();

      expect(repo.deleted, ['1']);
    });

    testWidgets('the More button offers Edit and Delete on your own rows only',
        (tester) async {
      final repo = _FakeExpenseRepository();
      await _pump(tester, feed: threeRows, repo: repo);

      // threeRows has two of your own expenses and one by someone else.
      expect(find.byTooltip('More actions'), findsNWidgets(2));

      await tester.tap(find.byTooltip('More actions').first);
      await tester.pumpAndSettle();
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);

      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete this expense?'), findsOneWidget);
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();

      expect(repo.deleted.length, 1);
    });

    testWidgets("long-press on someone else's expense shows no menu",
        (tester) async {
      await _pump(tester, feed: threeRows, repo: _FakeExpenseRepository());
      await tester.longPress(find.text('Uncategorized · paid by Asha'));
      await tester.pumpAndSettle();
      expect(find.text('Edit'), findsNothing);
    });
  });
}
