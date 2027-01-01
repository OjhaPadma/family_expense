import 'dart:async';

import 'package:family_expense/features/auth/auth_repository.dart';
import 'package:family_expense/features/expense/category_repository.dart';
import 'package:family_expense/features/expense/expense.dart';
import 'package:family_expense/features/family/member_names.dart';
import 'package:family_expense/features/history/history_query.dart';
import 'package:family_expense/features/history/history_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

Expense _e(String id, String user, String? cat, num amount, String? note, DateTime day) =>
    Expense(id: id, userId: user, categoryId: cat, amount: amount, note: note, spentOn: day);

class _Harness {
  final queries = <HistoryQuery>[];
  List<Expense> Function(HistoryQuery q) rows = (_) => [];
  Object? error;

  Future<void> pump(WidgetTester tester) async {
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const HistoryScreen(familyId: 'f1', currency: 'INR'),
      ),
      GoRoute(
        path: '/expenses/:id/edit',
        builder: (_, s) => Scaffold(body: Text('edit-screen-${s.pathParameters['id']}')),
      ),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        historyProvider.overrideWith((ref, q) async {
          queries.add(q);
          if (error != null) throw error!;
          return rows(q);
        }),
        categoriesProvider('f1').overrideWith((ref) async => [
              const Category(id: 'c1', name: 'Groceries'),
              const Category(id: 'c2', name: 'Rent'),
            ]),
        memberNamesProvider.overrideWith((ref) async => {'u2': 'Asha'}),
        currentUserIdProvider.overrideWithValue('u1'),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
  }

  HistoryQuery get last => queries.last;
}

void main() {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final yesterday = today.subtract(const Duration(days: 1));

  testWidgets('lists expenses grouped by day with no filters at first',
      (tester) async {
    final h = _Harness()
      ..rows = (_) => [
            _e('1', 'u1', 'c1', 12.5, 'Milk', today),
            _e('2', 'u2', null, 300, null, yesterday),
          ];
    await h.pump(tester);

    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Yesterday'), findsOneWidget);
    expect(find.text('Milk'), findsOneWidget);
    expect(find.text('Groceries · paid by you'), findsOneWidget);
    expect(find.text('Uncategorized · paid by Asha'), findsOneWidget);
    expect(find.text('Clear filters'), findsNothing);
    expect(h.last.hasFilters, isFalse);
    expect(h.last.sort, HistorySort.newest);
  });

  testWidgets('search waits 300ms before querying', (tester) async {
    final h = _Harness();
    await h.pump(tester);
    final before = h.queries.length;

    await tester.enterText(find.byType(TextField), 'milk');
    await tester.pump(const Duration(milliseconds: 100));
    expect(h.queries.length, before); // still waiting

    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(h.last.search, 'milk');
    expect(find.text('Clear filters'), findsWidgets);
  });

  testWidgets('category filter sends the chosen ids', (tester) async {
    final h = _Harness();
    await h.pump(tester);

    await tester.tap(find.text('Category'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Groceries'));
    await tester.tap(find.text('Rent'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(h.last.categoryIds, ['c1', 'c2']);
    expect(find.text('Category (2)'), findsOneWidget);
  });

  testWidgets('date preset sets a day range', (tester) async {
    final h = _Harness();
    await h.pump(tester);

    await tester.tap(find.text('Any date'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('This month'));
    await tester.pumpAndSettle();

    expect(h.last.from, DateTime(now.year, now.month, 1));
    expect(h.last.to, DateTime(now.year, now.month + 1, 0));
    expect(find.text('This month'), findsOneWidget);
  });

  testWidgets('sorting by amount drops the day headers', (tester) async {
    final h = _Harness()
      ..rows = (_) => [
            _e('1', 'u1', 'c1', 90, 'Big', today),
            _e('2', 'u1', 'c1', 5, 'Small', yesterday),
          ];
    await h.pump(tester);
    expect(find.text('Today'), findsOneWidget);

    await tester.tap(find.text('Newest first'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Highest amount'));
    await tester.pumpAndSettle();

    expect(h.last.sort, HistorySort.highest);
    expect(find.text('Today'), findsNothing);
    expect(find.text('Big'), findsOneWidget);
  });

  testWidgets('no matches shows a message and Clear filters resets everything',
      (tester) async {
    final h = _Harness()..rows = (q) => q.hasFilters ? [] : [_e('1', 'u1', 'c1', 5, 'Tea', today)];
    await h.pump(tester);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.text('No transactions match your filters.'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Clear filters'));
    await tester.pumpAndSettle();

    expect(h.last.hasFilters, isFalse);
    expect(find.text('Tea'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, '');
  });

  testWidgets('says so when there are no transactions at all', (tester) async {
    await (_Harness()).pump(tester);
    expect(find.text('No transactions yet.'), findsOneWidget);
  });

  testWidgets('Load more asks for the next page', (tester) async {
    final h = _Harness()
      ..rows = (q) => [
            for (var i = 0; i < q.limit; i++) _e('$i', 'u1', 'c1', 1, 'n$i', today),
          ];
    await h.pump(tester);
    expect(h.last.limit, HistoryQuery.pageSize);

    await tester.scrollUntilVisible(find.text('Load more'), 500,
        scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('Load more'));
    await tester.pumpAndSettle();

    expect(h.last.limit, HistoryQuery.pageSize * 2);
  });

  testWidgets('error shows Retry that reloads', (tester) async {
    final h = _Harness()..error = StateError('boom');
    await h.pump(tester);
    expect(find.text('Could not load expenses.'), findsOneWidget);

    h.error = null;
    h.rows = (_) => [_e('1', 'u1', 'c1', 5, 'Tea', today)];
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Tea'), findsOneWidget);
  });

  testWidgets('your own expense opens for editing, someone else\'s does not',
      (tester) async {
    final h = _Harness()
      ..rows = (_) => [
            _e('1', 'u1', 'c1', 12.5, 'Milk', today),
            _e('2', 'u2', 'c1', 8, 'Bread', today),
          ];
    await h.pump(tester);

    await tester.tap(find.text('Bread'));
    await tester.pumpAndSettle();
    expect(find.textContaining('edit-screen'), findsNothing);

    await tester.tap(find.text('Milk'));
    await tester.pumpAndSettle();
    expect(find.text('edit-screen-1'), findsOneWidget);
  });

  testWidgets('can open with a category and a date range already applied',
      (tester) async {
    final queries = <HistoryQuery>[];
    await tester.pumpWidget(ProviderScope(
      overrides: [
        historyProvider.overrideWith((ref, q) async {
          queries.add(q);
          return [];
        }),
        categoriesProvider('f1').overrideWith(
          (ref) async => [const Category(id: 'c1', name: 'Groceries')],
        ),
        memberNamesProvider.overrideWith((ref) async => {}),
        currentUserIdProvider.overrideWithValue('u1'),
      ],
      child: MaterialApp(
        home: HistoryScreen(
          familyId: 'f1',
          currency: 'INR',
          initialCategoryIds: const {'c1'},
          initialRange: DateTimeRange(
            start: DateTime(2026, 12, 1),
            end: DateTime(2026, 12, 31),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(queries.last.categoryIds, ['c1']);
    expect(queries.last.from, DateTime(2026, 12, 1));
    expect(queries.last.to, DateTime(2026, 12, 31));
    expect(find.text('Category (1)'), findsOneWidget);
    expect(find.text('1 Dec – 31 Dec'), findsOneWidget);
    expect(find.text('No transactions match your filters.'), findsOneWidget);
  });

  testWidgets('Load more keeps the list while the next page loads',
      (tester) async {
    final next = Completer<List<Expense>>();
    final rows = [
      for (var i = 0; i < HistoryQuery.pageSize; i++)
        _e('$i', 'u1', 'c1', 1, 'Row $i', today),
    ];
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const HistoryScreen(familyId: 'f1', currency: 'INR'),
      ),
    ]);
    tester.view.physicalSize = const Size(800, 8000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        historyProvider.overrideWith(
          (ref, q) async =>
              q.limit > HistoryQuery.pageSize ? await next.future : rows,
        ),
        categoriesProvider('f1').overrideWith((ref) async => []),
        memberNamesProvider.overrideWith((ref) async => {}),
        currentUserIdProvider.overrideWithValue('u1'),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Load more'));
    await tester.pump();
    expect(find.text('Row 0'), findsOneWidget);

    next.complete([...rows, _e('x', 'u1', 'c1', 1, 'Extra', today)]);
    await tester.pumpAndSettle();
    expect(find.text('Extra'), findsOneWidget);
  });
}
