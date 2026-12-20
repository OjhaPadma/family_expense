import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../main.dart';

// Every number here is computed by the database (the SQL functions
// `category_totals`, `member_totals`, `monthly_trend` and `daily_totals`).
// The amounts are for display and drawing only: never add or compare them.

num _num(Object? v) => num.parse('$v');

DateTime _day(Object? v) {
  final d = DateTime.parse(v as String);
  return DateTime(d.year, d.month, d.day);
}

/// One category's spending in a month. [categoryId] and [name] are null for
/// expenses with no category. [share] is a percentage, rounded by the database.
class CategoryTotal {
  const CategoryTotal({
    required this.categoryId,
    required this.name,
    required this.total,
    required this.share,
  });

  final String? categoryId;
  final String? name;
  final num total;
  final num share;

  factory CategoryTotal.fromRow(Map<String, dynamic> r) => CategoryTotal(
    categoryId: r['category_id'] as String?,
    name: r['category_name'] as String?,
    total: _num(r['total']),
    share: _num(r['share']),
  );
}

/// One family member's spending in a month.
class MemberTotal {
  const MemberTotal({
    required this.userId,
    required this.total,
    required this.share,
  });

  final String userId;
  final num total;
  final num share;

  factory MemberTotal.fromRow(Map<String, dynamic> r) => MemberTotal(
    userId: r['user_id'] as String,
    total: _num(r['total']),
    share: _num(r['share']),
  );
}

/// Spending in one month (the first day of it), for the month-by-month chart.
class MonthPoint {
  const MonthPoint({required this.month, required this.total});

  final DateTime month;
  final num total;

  factory MonthPoint.fromRow(Map<String, dynamic> r) =>
      MonthPoint(month: _day(r['month']), total: _num(r['total']));
}

/// Spending on one day, for the trend line. Days with no spending are included.
class DayPoint {
  const DayPoint({required this.day, required this.total});

  final DateTime day;
  final num total;

  factory DayPoint.fromRow(Map<String, dynamic> r) =>
      DayPoint(day: _day(r['day']), total: _num(r['total']));
}

class ReportRepository {
  Future<List<Map<String, dynamic>>> _rows(
    String fn,
    Map<String, dynamic> params,
  ) async {
    final rows = await supabase.rpc(fn, params: params) as List;
    return rows.cast<Map<String, dynamic>>();
  }

  String _date(DateTime d) =>
      DateTime(d.year, d.month, d.day).toIso8601String().substring(0, 10);

  Future<List<CategoryTotal>> categoryTotals(
    String familyId,
    DateTime month,
  ) async => (await _rows('category_totals', {
    'fid': familyId,
    'month_start': _date(month),
  })).map(CategoryTotal.fromRow).toList();

  Future<List<MemberTotal>> memberTotals(
    String familyId,
    DateTime month,
  ) async => (await _rows('member_totals', {
    'fid': familyId,
    'month_start': _date(month),
  })).map(MemberTotal.fromRow).toList();

  /// [months] months ending with [endMonth], oldest first, zero months included.
  Future<List<MonthPoint>> monthlyTrend(
    String familyId,
    DateTime endMonth,
    int months,
  ) async => (await _rows('monthly_trend', {
    'fid': familyId,
    'end_month': _date(endMonth),
    'month_count': months,
  })).map(MonthPoint.fromRow).toList();

  Future<List<DayPoint>> dailyTotals(String familyId, DateTime month) async =>
      (await _rows('daily_totals', {
        'fid': familyId,
        'month_start': _date(month),
      })).map(DayPoint.fromRow).toList();
}

final reportRepositoryProvider = Provider<ReportRepository>(
  (ref) => ReportRepository(),
);

/// A family and a month (any day in it).
typedef ReportKey = ({String familyId, DateTime month});

/// A family, the last month shown, and how many months to show.
typedef TrendKey = ({String familyId, DateTime endMonth, int months});

final categoryTotalsProvider = FutureProvider.autoDispose
    .family<List<CategoryTotal>, ReportKey>(
      (ref, k) => ref
          .watch(reportRepositoryProvider)
          .categoryTotals(k.familyId, k.month),
    );

final memberTotalsProvider = FutureProvider.autoDispose
    .family<List<MemberTotal>, ReportKey>(
      (ref, k) =>
          ref.watch(reportRepositoryProvider).memberTotals(k.familyId, k.month),
    );

final dailyTotalsProvider = FutureProvider.autoDispose
    .family<List<DayPoint>, ReportKey>(
      (ref, k) =>
          ref.watch(reportRepositoryProvider).dailyTotals(k.familyId, k.month),
    );

final monthlyTrendProvider = FutureProvider.autoDispose
    .family<List<MonthPoint>, TrendKey>(
      (ref, k) => ref
          .watch(reportRepositoryProvider)
          .monthlyTrend(k.familyId, k.endMonth, k.months),
    );
