import 'package:family_expense/features/auth/auth_repository.dart';
import 'package:family_expense/features/expense/category_repository.dart';
import 'package:family_expense/features/expense/expense_repository.dart';
import 'package:family_expense/features/family/member_names.dart';
import 'package:family_expense/features/reports/report_data.dart';
import 'package:family_expense/features/reports/reports_screen.dart';
import 'package:family_expense/features/summary/month_balance.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

class _Harness {
  final reportKeys = <ReportKey>[];
  final trendKeys = <TrendKey>[];
  List<CategoryTotal> categories = const [
    CategoryTotal(categoryId: 'c1', name: 'Transport', total: 300, share: 75),
    CategoryTotal(categoryId: 'c2', name: 'Groceries', total: 100, share: 25),
  ];
  List<MemberTotal> members = const [
    MemberTotal(userId: 'u1', total: 300, share: 75),
    MemberTotal(userId: 'u2', total: 100, share: 25),
  ];
  Object? categoryError;
  String? lastLocation;

  Future<void> pump(WidgetTester tester) async {
    // A tall screen, so every section of the list is built.
    tester.view.physicalSize = const Size(800, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const ReportsScreen(familyId: 'f1', currency: 'INR'),
      ),
      GoRoute(
        path: '/transactions',
        builder: (_, s) {
          lastLocation = s.uri.toString();
          return const Scaffold(body: Text('history-screen'));
        },
      ),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        expensesProvider('f1').overrideWith((ref) => const Stream.empty()),
        categoriesProvider('f1').overrideWith((ref) async => [
              const Category(id: 'c1', name: 'Transport', color: '#009688'),
              const Category(id: 'c2', name: 'Groceries', color: '#4CAF50'),
            ]),
        memberNamesProvider.overrideWith((ref) async => {'u2': 'Asha'}),
        currentUserIdProvider.overrideWithValue('u1'),
        monthBalanceProvider.overrideWith(
          (ref, key) async => const MonthBalance(
            income: 1000,
            spent: 400,
            balance: 600,
            saved: true,
            incomeCount: 1,
            expenseCount: 2,
          ),
        ),
        categoryTotalsProvider.overrideWith((ref, key) async {
          reportKeys.add(key);
          if (categoryError != null) throw categoryError!;
          return categories;
        }),
        memberTotalsProvider.overrideWith((ref, key) async => members),
        dailyTotalsProvider.overrideWith((ref, key) async => [
              for (var d = 1; d <= 31; d++)
                DayPoint(
                  day: DateTime(key.month.year, key.month.month, d),
                  total: d == 15 ? 300 : 0,
                ),
            ]),
        monthlyTrendProvider.overrideWith((ref, key) async {
          trendKeys.add(key);
          return [
            for (var i = key.months - 1; i >= 0; i--)
              MonthPoint(
                month: DateTime(key.endMonth.year, key.endMonth.month - i),
                total: i == 0 ? 400 : 0,
              ),
          ];
        }),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
  }
}

void main() {
  final now = DateTime.now();
  final month = DateTime(now.year, now.month);

  testWidgets('shows the month total and each chart with its list',
      (tester) async {
    final h = _Harness();
    await h.pump(tester);

    expect(find.text('Reports'), findsOneWidget);
    expect(find.text(DateFormat.yMMMM().format(month)), findsOneWidget);
    expect(find.text('Spent in ${DateFormat.MMMM().format(month)}'), findsOneWidget);
    expect(find.text('INR 400.00'), findsOneWidget);
    expect(find.text('2 expenses'), findsOneWidget);
    expect(find.text('Income'), findsOneWidget);
    expect(find.text('+INR 1000.00'), findsOneWidget);
    expect(find.text('Saved this month'), findsOneWidget);
    expect(find.text('+INR 600.00'), findsOneWidget);

    // category list: name, share and amount all as text
    expect(find.text('Transport'), findsOneWidget);
    expect(find.textContaining('(75%)'), findsWidgets);
    expect(find.textContaining('INR 300.00'), findsWidgets);
    expect(find.text('Groceries'), findsOneWidget);
    expect(find.textContaining('INR 100.00'), findsWidgets);

    // member list: "You" for the signed-in user, the profile name for others
    expect(find.text('You'), findsWidgets);
    expect(find.text('Asha'), findsWidgets);

    expect(find.text('Month by month'), findsOneWidget);
    expect(find.textContaining('Day by day'), findsNothing);
    expect(h.reportKeys.last.month, month);
  });

  testWidgets('an empty month keeps the screen and says so', (tester) async {
    final h = _Harness()
      ..categories = const []
      ..members = const [];
    await h.pump(tester);

    final name = DateFormat.MMMM().format(month);
    expect(find.text('No expenses in $name.'), findsNWidgets(2)); // category, person
    expect(find.text('Month by month'), findsOneWidget);
    expect(find.byType(Scrollable), findsWidgets);
  });

  testWidgets('the month picker reloads the reports for the earlier month',
      (tester) async {
    final h = _Harness();
    await h.pump(tester);

    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();

    final previous = DateTime(now.year, now.month - 1);
    expect(find.text(DateFormat.yMMMM().format(previous)), findsOneWidget);
    expect(h.reportKeys.last.month, previous);
    expect(h.trendKeys.last.endMonth, previous);
  });

  testWidgets('switching to 12 months asks for 12', (tester) async {
    final h = _Harness();
    await h.pump(tester);
    expect(h.trendKeys.last.months, 6);

    await tester.tap(find.text('12M'));
    await tester.pumpAndSettle();

    expect(h.trendKeys.last.months, 12);
  });

  testWidgets('tapping a category opens History for that category and month',
      (tester) async {
    final h = _Harness();
    await h.pump(tester);

    await tester.tap(find.text('Transport'));
    await tester.pumpAndSettle();

    expect(find.text('history-screen'), findsOneWidget);
    final uri = Uri.parse(h.lastLocation!);
    expect(uri.path, '/transactions');
    expect(uri.queryParameters['category'], 'c1');
    expect(uri.queryParameters['from'],
        DateTime(now.year, now.month, 1).toIso8601String().substring(0, 10));
    expect(uri.queryParameters['to'],
        DateTime(now.year, now.month + 1, 0).toIso8601String().substring(0, 10));
  });

  testWidgets('a failed section shows Retry without losing the rest',
      (tester) async {
    final h = _Harness()..categoryError = StateError('boom');
    await h.pump(tester);

    expect(find.text('Could not load categories.'), findsOneWidget);
    expect(find.text('INR 400.00'), findsOneWidget); // total card still there
    expect(find.text('Asha'), findsWidgets); // member section still there

    h.categoryError = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Transport'), findsOneWidget);
  });

  testWidgets('a month with one category and one person still draws',
      (tester) async {
    final h = _Harness()
      ..categories = const [
        CategoryTotal(categoryId: null, name: null, total: 50, share: 100),
      ]
      ..members = const [MemberTotal(userId: 'u1', total: 50, share: 100)];
    await h.pump(tester);

    expect(find.text('Uncategorized'), findsOneWidget);
    expect(find.textContaining('(100%)'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping Uncategorized opens History filtered to it',
      (tester) async {
    final h = _Harness()
      ..categories = const [
        CategoryTotal(categoryId: null, name: null, total: 400, share: 100),
      ];
    await h.pump(tester);

    await tester.tap(find.text('Uncategorized'));
    await tester.pumpAndSettle();

    expect(h.lastLocation, contains('category=none'));
  });

  testWidgets('tapping a category again gives History a new address',
      (tester) async {
    final h = _Harness();
    await h.pump(tester);

    await tester.tap(find.text('Transport'));
    await tester.pumpAndSettle();
    final first = h.lastLocation;
    GoRouter.of(tester.element(find.text('history-screen'))).go('/');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transport'));
    await tester.pumpAndSettle();

    expect(h.lastLocation, isNot(first));
  });
}
