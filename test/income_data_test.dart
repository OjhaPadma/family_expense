import 'package:family_expense/features/income/income.dart';
import 'package:family_expense/features/summary/month_balance.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Income.fromMap reads a row and trims the note', () {
    final i = Income.fromMap({
      'id': 'i1',
      'user_id': 'u1',
      'amount': '50000.00',
      'source': 'Salary',
      'note': '  December pay ',
      'received_on': '2026-12-01',
    });
    expect(i.amount, 50000);
    expect(i.source, 'Salary');
    expect(i.note, 'December pay');
    expect(i.receivedOn, DateTime(2026, 12, 1));
  });

  test('a blank income note is no note', () {
    final i = Income.fromMap({
      'id': 'i1', 'user_id': 'u1', 'amount': 5, 'source': 'Gift',
      'note': '  ', 'received_on': '2026-12-01',
    });
    expect(i.note, isNull);
  });

  test('MonthBalance.fromRow reads a saving month and an overspent month', () {
    final saved = MonthBalance.fromRow({
      'income': 1000, 'spent': '400.00', 'balance': '600.00', 'saved': true,
      'income_count': 1, 'expense_count': 2,
    });
    expect(saved.income, 1000);
    expect(saved.spent, 400);
    expect(saved.balance, 600);
    expect(saved.saved, isTrue);
    expect(saved.incomeCount, 1);
    expect(saved.expenseCount, 2);

    final over = MonthBalance.fromRow({
      'income': 0, 'spent': 400, 'balance': -400, 'saved': false,
      'income_count': 0, 'expense_count': 2,
    });
    expect(over.balance, -400);
    expect(over.saved, isFalse);
  });
}
