import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../main.dart';

/// A family's month in money, computed by the SQL function `month_balance`:
/// income, spending, what is left ([balance] = income − spent) and whether
/// that is a saving ([saved], true when balance is zero or more). For display
/// only; never add or compare amounts in Dart.
class MonthBalance {
  const MonthBalance({
    required this.income,
    required this.spent,
    required this.balance,
    required this.saved,
    required this.incomeCount,
    required this.expenseCount,
  });

  final num income;
  final num spent;
  final num balance;
  final bool saved;
  final int incomeCount;
  final int expenseCount;

  factory MonthBalance.fromRow(Map<String, dynamic> r) => MonthBalance(
    income: num.parse('${r['income']}'),
    spent: num.parse('${r['spent']}'),
    balance: num.parse('${r['balance']}'),
    saved: r['saved'] as bool,
    incomeCount: (r['income_count'] as num).toInt(),
    expenseCount: (r['expense_count'] as num).toInt(),
  );
}

class BalanceRepository {
  Future<MonthBalance> monthBalance(String familyId, DateTime month) async {
    final start = DateTime(
      month.year,
      month.month,
      1,
    ).toIso8601String().substring(0, 10);
    final rows =
        await supabase.rpc(
              'month_balance',
              params: {'fid': familyId, 'month_start': start},
            )
            as List;
    return MonthBalance.fromRow(rows.first as Map<String, dynamic>);
  }
}

final balanceRepositoryProvider = Provider<BalanceRepository>(
  (ref) => BalanceRepository(),
);

/// The month's income, spending and savings for a family. [month] is any day
/// in that month.
final monthBalanceProvider = FutureProvider.autoDispose
    .family<MonthBalance, ({String familyId, DateTime month})>(
      (ref, key) => ref
          .watch(balanceRepositoryProvider)
          .monthBalance(key.familyId, key.month),
    );
