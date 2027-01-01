import 'package:family_expense/features/auth/auth_repository.dart';
import 'package:family_expense/features/family/member_names.dart';
import 'package:family_expense/features/income/add_income_screen.dart';
import 'package:family_expense/features/income/income.dart';
import 'package:family_expense/features/income/income_screen.dart';
import 'package:family_expense/features/summary/month_balance.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _FakeIncomeRepository extends IncomeRepository {
  final added = <Map<String, Object?>>[];
  final edited = <Map<String, Object?>>[];
  final deleted = <String>[];

  @override
  Future<void> add({
    required String familyId,
    required double amount,
    required String source,
    String? note,
    required DateTime date,
  }) async =>
      added.add({'familyId': familyId, 'amount': amount, 'source': source, 'note': note});

  @override
  Future<void> edit({
    required String id,
    required double amount,
    required String source,
    required String? note,
    required DateTime date,
  }) async =>
      edited.add({'id': id, 'amount': amount, 'source': source, 'note': note, 'date': date});

  @override
  Future<void> delete(String id) async => deleted.add(id);
}

Future<_FakeIncomeRepository> _openForm(WidgetTester tester, {Income? initial}) async {
  final repo = _FakeIncomeRepository();
  await tester.pumpWidget(ProviderScope(
    overrides: [incomeRepositoryProvider.overrideWithValue(repo)],
    child: MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AddIncomeScreen(familyId: 'f1', initial: initial),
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
  return repo;
}

var balanceLoads = 0;

void main() {
  group('AddIncomeScreen', () {
    testWidgets('needs an amount and a source', (tester) async {
      final repo = await _openForm(tester);
      await tester.tap(find.text('Save Income'));
      await tester.pump();
      expect(find.text('Enter amount'), findsOneWidget);
      expect(find.text('Choose a source'), findsOneWidget);
      expect(repo.added, isEmpty);
    });

    testWidgets('saves a salary with a note', (tester) async {
      final repo = await _openForm(tester);
      await tester.enterText(find.widgetWithText(TextFormField, 'Amount'), '50000');
      await tester.tap(find.text('Salary'));
      await tester.enterText(find.widgetWithText(TextFormField, 'Note (optional)'), 'December pay');
      await tester.tap(find.text('Save Income'));
      await tester.pumpAndSettle();

      expect(repo.added, [
        {'familyId': 'f1', 'amount': 50000.0, 'source': 'Salary', 'note': 'December pay'},
      ]);
      expect(find.byType(AddIncomeScreen), findsNothing);
    });

    testWidgets('"Other" asks for a source name and saves it', (tester) async {
      final repo = await _openForm(tester);
      await tester.enterText(find.widgetWithText(TextFormField, 'Amount'), '1200');
      await tester.tap(find.text('Other'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Income'));
      await tester.pump();
      expect(find.text('Enter the source'), findsOneWidget);
      expect(repo.added, isEmpty);

      await tester.enterText(find.widgetWithText(TextFormField, 'Source name'), 'Rental');
      await tester.tap(find.text('Save Income'));
      await tester.pumpAndSettle();
      expect(repo.added.single['source'], 'Rental');
    });

    testWidgets('edit mode prefills, including a custom source', (tester) async {
      final repo = await _openForm(
        tester,
        initial: Income(
          id: 'i1',
          userId: 'u1',
          amount: 900,
          source: 'Rental',
          note: null,
          receivedOn: DateTime(2026, 12, 3),
        ),
      );
      expect(find.text('Edit Income'), findsOneWidget);
      expect(find.text('900.00'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Rental'), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextFormField, 'Amount'), '950');
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();
      expect(repo.edited, [
        {'id': 'i1', 'amount': 950.0, 'source': 'Rental', 'note': null, 'date': DateTime(2026, 12, 3)},
      ]);
    });
  });

  group('IncomeScreen', () {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    Future<_FakeIncomeRepository> pumpList(WidgetTester tester, List<Income> rows) async {
      final repo = _FakeIncomeRepository();
      final router = GoRouter(routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const IncomeScreen(familyId: 'f1', currency: 'INR'),
        ),
        GoRoute(
          path: '/income/:id/edit',
          builder: (_, s) => Scaffold(body: Text('edit-income-${s.pathParameters['id']}')),
        ),
        GoRoute(
          path: '/income/new',
          builder: (_, _) => const Scaffold(body: Text('new-income')),
        ),
      ]);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          incomeRepositoryProvider.overrideWithValue(repo),
          incomeListProvider('f1').overrideWith((ref) async => rows),
          memberNamesProvider.overrideWith((ref) async => {'u2': 'Asha'}),
          currentUserIdProvider.overrideWithValue('u1'),
          monthBalanceProvider.overrideWith((ref, key) async {
            balanceLoads++;
            return const MonthBalance(
              income: 0,
              spent: 0,
              balance: 0,
              saved: true,
              incomeCount: 0,
              expenseCount: 0,
            );
          }),
        ],
        child: MaterialApp.router(routerConfig: router),
      ));
      await tester.pumpAndSettle();
      return repo;
    }

    final rows = [
      Income(id: 'i1', userId: 'u1', amount: 50000, source: 'Salary', note: null, receivedOn: today),
      Income(id: 'i2', userId: 'u2', amount: 300, source: 'Gift', note: 'Birthday', receivedOn: today),
    ];

    testWidgets('lists income with source, person and amount', (tester) async {
      await pumpList(tester, rows);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Salary'), findsOneWidget);
      expect(find.text('Salary · You'), findsOneWidget);
      expect(find.text('+INR 50000.00'), findsOneWidget);
      expect(find.text('Birthday'), findsOneWidget);
      expect(find.text('Gift · Asha'), findsOneWidget);
      expect(find.byType(Dismissible), findsOneWidget); // only your own
    });

    testWidgets('your own income opens for editing; someone else\'s does not',
        (tester) async {
      await pumpList(tester, rows);
      await tester.tap(find.text('Birthday'));
      await tester.pumpAndSettle();
      expect(find.textContaining('edit-income'), findsNothing);

      await tester.tap(find.text('Salary'));
      await tester.pumpAndSettle();
      expect(find.text('edit-income-i1'), findsOneWidget);
    });

    testWidgets('swipe, confirm, then delete after the undo window',
        (tester) async {
      final repo = await pumpList(tester, rows);
      await tester.drag(find.text('Salary'), const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(find.text('Delete this income?'), findsOneWidget);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Income deleted'), findsOneWidget);
      expect(repo.deleted, isEmpty);

      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(repo.deleted, ['i1']);
    });

    testWidgets('leaving before the delete runs still refreshes the totals',
        (tester) async {
      final repo = await pumpList(tester, rows);
      var loads = 0;
      final container = ProviderScope.containerOf(
        tester.element(find.byType(IncomeScreen)),
      );
      final sub = container.listen(
        monthBalanceProvider((familyId: 'f1', month: today)),
        (_, _) {},
      );
      addTearDown(sub.close);
      await tester.pumpAndSettle();
      loads = balanceLoads;

      await tester.drag(find.text('Salary'), const Offset(-600, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      GoRouter.of(tester.element(find.byType(IncomeScreen))).go('/income/new');
      await tester.pumpAndSettle();
      expect(find.byType(IncomeScreen), findsNothing);

      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(repo.deleted, ['i1']);
      expect(balanceLoads, loads + 1);
    });

    testWidgets('empty list says so', (tester) async {
      await pumpList(tester, const []);
      expect(find.text('No income yet. Tap Add income.'), findsOneWidget);
    });
  });
}
