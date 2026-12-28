// A made-up family kept in memory, for the public sample app (main_sample.dart).
// It replaces every repository, so nothing here can reach Supabase.
import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;

import '../features/auth/auth_repository.dart';
import '../features/budget/budget_data.dart';
import '../features/expense/category_repository.dart';
import '../features/expense/expense_repository.dart';
import '../features/family/family_repository.dart';
import '../features/family/member_names.dart';
import '../features/income/income.dart';
import '../features/reports/report_data.dart';
import '../features/settings/settings_screen.dart';
import '../features/summary/month_balance.dart';

/// Signs in as Anika and serves the sample family. Changes last until the app
/// is closed.
List<Override> sampleOverrides() => [
  isSampleProvider.overrideWithValue(true),
  authStateProvider.overrideWith((ref) => const Stream.empty()),
  currentUserIdProvider.overrideWithValue(_me),
  currentUserEmailProvider.overrideWithValue('anika@family.example'),
  expenseRepositoryProvider.overrideWithValue(_SampleExpenses()),
  expensesProvider.overrideWith((ref, id) => _SampleExpenses().watch(id)),
  categoriesProvider.overrideWith(
    (ref, id) async => [
      for (final e in _categories.entries)
        Category(id: e.key, name: e.key, color: e.value),
    ]..sort((a, b) => a.name.compareTo(b.name)),
  ),
  incomeRepositoryProvider.overrideWithValue(_SampleIncome()),
  budgetRepositoryProvider.overrideWithValue(_SampleBudgets()),
  balanceRepositoryProvider.overrideWithValue(_SampleBalance()),
  reportRepositoryProvider.overrideWithValue(_SampleReports()),
  familyRepositoryProvider.overrideWithValue(_SampleFamily()),
  profileRepositoryProvider.overrideWithValue(_SampleProfiles()),
];

typedef _Row = Map<String, dynamic>;
const _me = 'u-anika', _rohan = 'u-rohan', _meera = 'u-meera';
const _family = 'f-1';
const _categories = {
  'Groceries': '#4CAF50',
  'Rent': '#3F51B5',
  'Utilities': '#FF9800',
  'Transport': '#009688',
  'Health': '#E91E63',
  'Education': '#9C27B0',
  'Entertainment': '#F44336',
  'Other': '#607D8B',
};
String _day(DateTime d) => d.toIso8601String().substring(0, 10);

class _Store {
  final live = StreamController<void>.broadcast();
  _Row family = {
    'id': _family,
    'name': 'Banyan House',
    'invite_code': 'SAMPLE12',
    'currency': 'INR',
  };
  final names = {_me: 'Anika', _rohan: 'Rohan', _meera: 'Meera'};
  final expenses = <_Row>[];
  final income = <_Row>[];
  final budgets = <String, num>{};
  var n = 0;
  void changed() => live.add(null);
  void addExpense(
    String who,
    num amount,
    String cat,
    String? note,
    DateTime on,
  ) => expenses.add({
    'id': 'e${n++}',
    'user_id': who,
    'amount': amount,
    'category_id': cat,
    'note': note,
    'spent_on': _day(on),
    'n': n,
  });
  void addIncome(
    String who,
    num amount,
    String source,
    String? note,
    DateTime on,
  ) => income.add({
    'id': 'i${n++}',
    'user_id': who,
    'amount': amount,
    'source': source,
    'note': note,
    'received_on': _day(on),
    'n': n,
  });
  void seed() {
    final now = DateTime.now();
    const factor = [
      1.0,
      .93,
      1.12,
      .97,
      1.05,
      .9,
      1.02,
      .95,
      1.08,
      .99,
      .92,
      1.04,
    ];
    for (var back = 11; back >= 0; back--) {
      final m = DateTime(now.year, now.month - back);
      num vary(num v) => (v * factor[back] / 10).round() * 10;
      void spend(int d, String who, num a, String c, String note) {
        final on = DateTime(m.year, m.month, d);
        if (!on.isAfter(now)) addExpense(who, a, c, note, on);
      }

      spend(1, _rohan, 24000, 'Rent', 'Flat rent');
      spend(2, _me, vary(3480), 'Groceries', 'Monthly groceries');
      spend(3, _rohan, 999, 'Utilities', 'Home internet');
      spend(4, _me, 4500, 'Education', 'Music classes');
      spend(5, _meera, vary(640), 'Transport', 'Metro card top-up');
      spend(7, _me, vary(1260), 'Groceries', 'Fruit and vegetables');
      spend(8, _rohan, vary(2140), 'Utilities', 'Electricity bill');
      spend(10, _meera, vary(890), 'Health', 'Pharmacy');
      spend(11, _me, vary(1750), 'Entertainment', 'Dinner out');
      spend(13, _rohan, vary(2200), 'Transport', 'Petrol');
      spend(14, _me, vary(1430), 'Groceries', 'Weekly shop');
      spend(16, _meera, vary(1180), 'Education', 'Notebooks and paint');
      spend(18, _rohan, vary(980), 'Utilities', 'Cooking gas');
      spend(19, _me, vary(1600), 'Health', 'Dentist visit');
      spend(21, _me, vary(1390), 'Groceries', 'Weekly shop');
      spend(22, _rohan, vary(1050), 'Entertainment', 'Movie night');
      spend(24, _meera, vary(720), 'Other', 'Birthday gift');
      spend(25, _rohan, vary(1900), 'Transport', 'Petrol');
      spend(26, _me, vary(560), 'Groceries', 'Bakery');
      spend(27, _meera, vary(340), 'Transport', 'Auto rides');
      spend(28, _rohan, vary(1240), 'Groceries', 'Weekly shop');
      addIncome(_rohan, 52000, 'Salary', null, DateTime(m.year, m.month, 1));
      final fifth = DateTime(m.year, m.month, 5);
      if (fifth.isBefore(now)) {
        addIncome(_me, 18500, 'Freelance', 'Design project', fifth);
      }
      budgets[_day(m)] = 61000;
    }
  }

  Iterable<_Row> inMonth(
    DateTime m, [
    List<_Row>? from,
    String key = 'spent_on',
  ]) {
    final p = _day(DateTime(m.year, m.month)).substring(0, 7);
    return (from ?? expenses).where((e) => (e[key] as String).startsWith(p));
  }
}

final _store = _Store()..seed();
num _sum(Iterable<_Row> r) =>
    r.fold<num>(0, (a, e) => a + (e['amount'] as num));
double _pct(num a, num b) => b == 0 ? 0 : (1000 * a / b).round() / 10;
int _newest(_Row a, _Row b) {
  final c = (b['spent_on'] as String).compareTo(a['spent_on'] as String);
  return c != 0 ? c : (b['n'] as int).compareTo(a['n'] as int);
}

class _SampleExpenses extends ExpenseRepository {
  @override
  Future<void> add({
    required String familyId,
    required double amount,
    String? categoryId,
    String? note,
    DateTime? date,
  }) async {
    _store.addExpense(_me, amount, categoryId!, note, date ?? DateTime.now());
    _store.changed();
  }

  @override
  Future<void> edit({
    required String id,
    required double amount,
    required String? categoryId,
    required String? note,
    required DateTime date,
  }) async {
    _store.expenses.firstWhere((e) => e['id'] == id).addAll({
      'amount': amount,
      'category_id': categoryId,
      'note': note,
      'spent_on': _day(date),
    });
    _store.changed();
  }

  @override
  Future<void> delete(String id) async {
    _store.expenses.removeWhere((e) => e['id'] == id);
    _store.changed();
  }

  @override
  Future<_Row?> byId(String id) async =>
      _store.expenses.where((e) => e['id'] == id).firstOrNull;
  @override
  Future<List<_Row>> search({
    required String familyId,
    String search = '',
    List<String> searchCategoryIds = const [],
    List<String> categoryIds = const [],
    DateTime? from,
    DateTime? to,
    bool byAmount = false,
    bool ascending = false,
    int limit = 50,
  }) async {
    final t = search.trim().toLowerCase();
    final r = _store.expenses
        .where(
          (e) =>
              (categoryIds.isEmpty || categoryIds.contains(e['category_id'])) &&
              (from == null || _day(from).compareTo(e['spent_on']) <= 0) &&
              (to == null || _day(to).compareTo(e['spent_on']) >= 0) &&
              (t.isEmpty ||
                  '${e['note']}'.toLowerCase().contains(t) ||
                  searchCategoryIds.contains(e['category_id'])),
        )
        .toList();
    r.sort(
      byAmount
          ? (a, b) => (b['amount'] as num).compareTo(a['amount'] as num)
          : _newest,
    );
    return (ascending ? r.reversed : r).take(limit).toList();
  }

  @override
  Stream<List<_Row>> watch(String familyId) async* {
    yield [..._store.expenses]..sort(_newest);
    yield* _store.live.stream.map((_) => [..._store.expenses]..sort(_newest));
  }
}

class _SampleIncome extends IncomeRepository {
  @override
  Future<void> add({
    required String familyId,
    required double amount,
    required String source,
    String? note,
    required DateTime date,
  }) async => _store.addIncome(_me, amount, source, note, date);
  @override
  Future<void> edit({
    required String id,
    required double amount,
    required String source,
    required String? note,
    required DateTime date,
  }) async => _store.income.firstWhere((e) => e['id'] == id).addAll({
    'amount': amount,
    'source': source,
    'note': note,
    'received_on': _day(date),
  });
  @override
  Future<void> delete(String id) async =>
      _store.income.removeWhere((e) => e['id'] == id);
  @override
  Future<List<Income>> list(
    String familyId, {
    int limit = incomeListLimit,
  }) async =>
      (([..._store.income]..sort(
                (a, b) => (b['received_on'] as String).compareTo(
                  a['received_on'] as String,
                ),
              ))
              .take(limit))
          .map(Income.fromMap)
          .toList();
  @override
  Future<Income?> byId(String id) async =>
      _store.income.where((e) => e['id'] == id).map(Income.fromMap).firstOrNull;
}

class _SampleBudgets extends BudgetRepository {
  @override
  Future<BudgetStatus> status(String familyId, DateTime month) async {
    final b = _store.budgets[_day(DateTime(month.year, month.month))];
    final s = _sum(_store.inMonth(month));
    return BudgetStatus(
      budget: b,
      spent: s,
      remaining: b == null ? null : (b > s ? b - s : 0),
      overBy: b == null ? null : (s > b ? s - b : 0),
      usedPercent: b == null ? null : _pct(s, b),
      state: b == null
          ? BudgetState.none
          : s > b
          ? BudgetState.over
          : s >= b * .9
          ? BudgetState.warning
          : BudgetState.ok,
    );
  }

  @override
  Future<void> save(String familyId, DateTime month, double amount) async =>
      _store.budgets[_day(DateTime(month.year, month.month))] = amount;
  @override
  Future<void> remove(String familyId, DateTime month) async =>
      _store.budgets.remove(_day(DateTime(month.year, month.month)));
}

class _SampleBalance extends BalanceRepository {
  @override
  Future<MonthBalance> monthBalance(String familyId, DateTime month) async {
    final i = _store.inMonth(month, _store.income, 'received_on'),
        e = _store.inMonth(month);
    return MonthBalance(
      income: _sum(i),
      spent: _sum(e),
      balance: _sum(i) - _sum(e),
      saved: _sum(i) >= _sum(e),
      incomeCount: i.length,
      expenseCount: e.length,
    );
  }
}

class _SampleReports extends ReportRepository {
  Map<String, num> _group(DateTime m, String key) {
    final r = <String, num>{};
    for (final e in _store.inMonth(m)) {
      r[e[key] as String] = (r[e[key]] ?? 0) + (e['amount'] as num);
    }
    return Map.fromEntries(
      r.entries.toList()..sort((a, b) => b.value.compareTo(a.value)),
    );
  }

  @override
  Future<List<CategoryTotal>> categoryTotals(
    String familyId,
    DateTime month,
  ) async {
    final t = _sum(_store.inMonth(month));
    return [
      for (final e in _group(month, 'category_id').entries)
        CategoryTotal(
          categoryId: e.key,
          name: e.key,
          total: e.value,
          share: _pct(e.value, t),
        ),
    ];
  }

  @override
  Future<List<MemberTotal>> memberTotals(
    String familyId,
    DateTime month,
  ) async {
    final t = _sum(_store.inMonth(month));
    return [
      for (final e in _group(month, 'user_id').entries)
        MemberTotal(userId: e.key, total: e.value, share: _pct(e.value, t)),
    ];
  }

  @override
  Future<List<MonthPoint>> monthlyTrend(
    String familyId,
    DateTime endMonth,
    int months,
  ) async => [
    for (var i = months - 1; i >= 0; i--)
      MonthPoint(
        month: DateTime(endMonth.year, endMonth.month - i),
        total: _sum(
          _store.inMonth(DateTime(endMonth.year, endMonth.month - i)),
        ),
      ),
  ];
  @override
  Future<List<DayPoint>> dailyTotals(String familyId, DateTime month) async => [
    for (var d = 1; d <= DateTime(month.year, month.month + 1, 0).day; d++)
      DayPoint(
        day: DateTime(month.year, month.month, d),
        total: _sum(
          _store.expenses.where(
            (e) => e['spent_on'] == _day(DateTime(month.year, month.month, d)),
          ),
        ),
      ),
  ];
}

class _SampleFamily extends FamilyRepository {
  @override
  Future<_Row?> myFamily() async => _store.family;
  @override
  Future<void> setCurrency(String familyId, String code) async =>
      _store.family = {..._store.family, 'currency': code};
}

class _SampleProfiles extends ProfileRepository {
  @override
  Future<Map<String, String>> displayNames() async => {..._store.names};
  @override
  Future<void> updateDisplayName(String userId, String name) async =>
      _store.names[userId] = name;
  @override
  Future<List<FamilyMember>> members(String familyId) async => const [
    FamilyMember(userId: _me, role: 'admin'),
    FamilyMember(userId: _rohan, role: 'member'),
    FamilyMember(userId: _meera, role: 'member'),
  ];
}
