import 'package:family_expense/app/app_shell.dart';
import 'package:family_expense/features/family/family_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

Future<void> _pump(WidgetTester tester, {required bool hasFamily}) async {
  final router = GoRouter(
    initialLocation: '/home',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/home', builder: (_, _) => const Text('home-tab')),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/transactions',
              builder: (_, _) => const Text('history-tab'),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/reports', builder: (_, _) => const Text('reports-tab')),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/settings', builder: (_, _) => const Text('settings-tab')),
          ]),
        ],
      ),
      GoRoute(
        path: '/income/new',
        builder: (context, _) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('income-stub'),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/expenses/new',
        builder: (context, _) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('save-stub'),
            ),
          ),
        ),
      ),
    ],
  );
  await tester.pumpWidget(ProviderScope(
    overrides: [
      myFamilyProvider.overrideWith(
        (ref) async => hasFamily ? {'id': 'f1', 'name': 'My family'} : null,
      ),
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('has Home, History, Reports and Settings tabs and switches between them',
      (tester) async {
    await _pump(tester, hasFamily: true);
    expect(find.text('home-tab'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('History'), findsOneWidget);
    expect(find.text('Reports'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.text('history-tab'), findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('home-tab'), findsOneWidget);
  });

  testWidgets('Add, then Add expense, opens the expense screen and confirms a save',
      (tester) async {
    await _pump(tester, hasFamily: true);

    await tester.tap(find.byTooltip('Add'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add expense'));
    await tester.pumpAndSettle();
    expect(find.text('save-stub'), findsOneWidget);

    await tester.tap(find.text('save-stub'));
    await tester.pumpAndSettle();
    expect(find.text('Expense added'), findsOneWidget);
    expect(find.text('home-tab'), findsOneWidget);
  });

  testWidgets('no Add button until the user has a family', (tester) async {
    await _pump(tester, hasFamily: false);
    expect(find.byTooltip('Add'), findsNothing);
  });

  testWidgets('the Add button is hidden on the Reports and Settings tabs', (tester) async {
    await _pump(tester, hasFamily: true);
    expect(find.byTooltip('Add'), findsOneWidget);

    await tester.tap(find.text('Reports'));
    await tester.pumpAndSettle();
    expect(find.text('reports-tab'), findsOneWidget);
    expect(find.byTooltip('Add'), findsNothing);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('settings-tab'), findsOneWidget);
    expect(find.byTooltip('Add'), findsNothing);

    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Add'), findsOneWidget);
  });

  testWidgets('Add, then Add income, opens the income screen and confirms',
      (tester) async {
    await _pump(tester, hasFamily: true);

    await tester.tap(find.byTooltip('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Add expense'), findsOneWidget);
    expect(find.text('Add income'), findsOneWidget);

    await tester.tap(find.text('Add income'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('income-stub'));
    await tester.pumpAndSettle();
    expect(find.text('Income added'), findsOneWidget);
  });
}
