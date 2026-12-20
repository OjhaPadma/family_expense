// Each main screen at 130% text size on a small phone (360 x 760), with long
// names and big amounts. Flutter reports any overflow as a test failure, so a
// pass means nothing is cut off with an error.
import 'package:family_expense/app/theme.dart';
import 'package:family_expense/features/auth/auth_repository.dart';
import 'package:family_expense/features/budget/budget_data.dart';
import 'package:family_expense/features/budget/budget_screen.dart';
import 'package:family_expense/features/expense/add_expense_screen.dart';
import 'package:family_expense/features/expense/category_repository.dart';
import 'package:family_expense/features/expense/expense.dart';
import 'package:family_expense/features/expense/expense_repository.dart';
import 'package:family_expense/features/family/family_repository.dart';
import 'package:family_expense/features/family/member_names.dart';
import 'package:family_expense/features/history/history_query.dart';
import 'package:family_expense/features/history/history_screen.dart';
import 'package:family_expense/features/home/home_screen.dart';
import 'package:family_expense/features/income/add_income_screen.dart';
import 'package:family_expense/features/income/income.dart';
import 'package:family_expense/features/income/income_screen.dart';
import 'package:family_expense/features/reports/report_data.dart';
import 'package:family_expense/features/reports/reports_screen.dart';
import 'package:family_expense/features/settings/settings_screen.dart';
import 'package:family_expense/features/summary/month_balance.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _today = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
const _longName = 'Alexandria Montgomery-Fitzwilliam';
const _bigAmount = 99999999.99;

Map<String, dynamic> _row(String id, String user) => {
      'id': id,
      'user_id': user,
      'category_id': 'c1',
      'amount': _bigAmount,
      'note': 'A very long note about a weekly grocery run with many items',
      'spent_on': _today.toIso8601String().substring(0, 10),
    };

const _over = BudgetStatus(
  budget: 1000000,
  spent: _bigAmount,
  remaining: 0,
  overBy: 98999999.99,
  usedPercent: 9999.9,
  state: BudgetState.over,
);

Future<void> _pumpScaled(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(360 * 3, 760 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();

  await tester.pumpWidget(ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      currentUserIdProvider.overrideWithValue('u1'),
      currentUserEmailProvider.overrideWithValue('someone.with.a.long.address@example.com'),
      myFamilyProvider.overrideWith((ref) async => {
            'id': 'f1',
            'name': 'The Montgomery-Fitzwilliam Household',
            'currency': 'INR',
            'invite_code': 'ab12cd34',
          }),
      memberNamesProvider.overrideWith((ref) async => {'u1': _longName, 'u2': _longName}),
      familyMembersProvider.overrideWith((ref) async => const [
            FamilyMember(userId: 'u1', role: 'admin'),
            FamilyMember(userId: 'u2', role: 'member'),
          ]),
      categoriesProvider('f1').overrideWith((ref) async => [
            const Category(id: 'c1', name: 'Entertainment and Leisure', color: '#F44336'),
          ]),
      expensesProvider('f1').overrideWith(
        (ref) => Stream.value([_row('1', 'u1'), _row('2', 'u2')]),
      ),
      monthBalanceProvider.overrideWith((ref, key) async => const MonthBalance(
            income: _bigAmount,
            spent: _bigAmount,
            balance: -_bigAmount,
            saved: false,
            incomeCount: 1,
            expenseCount: 9999,
          )),
      budgetStatusProvider.overrideWith((ref, key) async => _over),
      historyProvider.overrideWith((ref, q) async => [
            Expense.fromMap(_row('1', 'u1')),
            Expense.fromMap(_row('2', 'u2')),
          ]),
      incomeListProvider('f1').overrideWith((ref) async => [
            Income(
              id: 'i1',
              userId: 'u2',
              amount: _bigAmount,
              source: 'Consulting for a long-named client',
              note: null,
              receivedOn: _today,
            ),
          ]),
      categoryTotalsProvider.overrideWith((ref, key) async => const [
            CategoryTotal(categoryId: 'c1', name: 'Entertainment and Leisure', total: _bigAmount, share: 100),
          ]),
      memberTotalsProvider.overrideWith((ref, key) async => const [
            MemberTotal(userId: 'u2', total: _bigAmount, share: 100),
          ]),
      dailyTotalsProvider.overrideWith((ref, key) async => [
            for (var d = 1; d <= 28; d++)
              DayPoint(day: DateTime(key.month.year, key.month.month, d), total: d == 3 ? _bigAmount : 0),
          ]),
      monthlyTrendProvider.overrideWith((ref, key) async => [
            for (var i = key.months - 1; i >= 0; i--)
              MonthPoint(
                month: DateTime(key.endMonth.year, key.endMonth.month - i),
                total: _bigAmount,
              ),
          ]),
    ],
    child: MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)),
        child: child!,
      ),
      home: screen,
    ),
  ));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void main() {
  testWidgets('Home', (t) => _pumpScaled(t, const HomeScreen()));
  testWidgets('History', (t) => _pumpScaled(t, const HistoryScreen(familyId: 'f1', currency: 'INR')));
  testWidgets('Reports', (t) => _pumpScaled(t, const ReportsScreen(familyId: 'f1', currency: 'INR')));
  testWidgets('Budget', (t) => _pumpScaled(t, const BudgetScreen(familyId: 'f1', currency: 'INR')));
  testWidgets('Income list', (t) => _pumpScaled(t, const IncomeScreen(familyId: 'f1', currency: 'INR')));
  testWidgets('Add expense', (t) => _pumpScaled(t, const AddExpenseScreen(familyId: 'f1')));
  testWidgets('Add income', (t) => _pumpScaled(t, const AddIncomeScreen(familyId: 'f1')));
  testWidgets('Settings', (t) => _pumpScaled(
        t,
        const SettingsScreen(
          familyId: 'f1',
          familyName: 'The Montgomery-Fitzwilliam Household',
          currency: 'INR',
          inviteCode: 'ab12cd34',
        ),
      ));
}
