import 'package:family_expense/features/budget/budget_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BudgetStatus.fromRow', () {
    test('reads a month with a budget', () {
      final s = BudgetStatus.fromRow({
        'budget': 1000.00,
        'spent': '920.00',
        'remaining': 80,
        'over_by': 0,
        'used_percent': 92.0,
        'status': 'warning',
      });
      expect(s.hasBudget, isTrue);
      expect(s.budget, 1000);
      expect(s.spent, 920);
      expect(s.remaining, 80);
      expect(s.overBy, 0);
      expect(s.usedPercent, 92);
      expect(s.state, BudgetState.warning);
    });

    test('reads a month with no budget (nulls)', () {
      final s = BudgetStatus.fromRow({
        'budget': null,
        'spent': 400,
        'remaining': null,
        'over_by': null,
        'used_percent': null,
        'status': 'none',
      });
      expect(s.hasBudget, isFalse);
      expect(s.budget, isNull);
      expect(s.remaining, isNull);
      expect(s.spent, 400);
      expect(s.state, BudgetState.none);
    });

    test('maps each status word, and an unknown word to none', () {
      BudgetState of(String? w) => BudgetStatus.fromRow({
            'budget': 1, 'spent': 0, 'remaining': 1, 'over_by': 0,
            'used_percent': 0, 'status': w,
          }).state;
      expect(of('ok'), BudgetState.ok);
      expect(of('warning'), BudgetState.warning);
      expect(of('over'), BudgetState.over);
      expect(of('none'), BudgetState.none);
      expect(of('surprise'), BudgetState.none);
      expect(of(null), BudgetState.none);
    });
  });
}
