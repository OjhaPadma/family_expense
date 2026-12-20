import 'package:family_expense/core/amount.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('validateAmount', () {
    test('accepts plain amounts with up to 2 decimals', () {
      for (final ok in ['1', '12.5', '12.50', ' 7 ', '99999999.99', '0.01']) {
        expect(validateAmount(ok), isNull, reason: ok);
      }
    });

    test('asks for an amount when empty', () {
      expect(validateAmount(null), 'Enter amount');
      expect(validateAmount('  '), 'Enter amount');
    });

    test('rejects non-numbers, negatives and extra decimals', () {
      for (final bad in ['abc', '-5', '1.234', '1,000', '1e3', '.5', '5.']) {
        expect(validateAmount(bad), 'Use a number with up to 2 decimals', reason: bad);
      }
    });

    test('rejects zero', () {
      expect(validateAmount('0'), 'Must be more than 0');
      expect(validateAmount('0.00'), 'Must be more than 0');
    });

    test('rejects more than 99,999,999.99', () {
      expect(validateAmount('100000000'), contains('99,999,999.99'));
      expect(validateAmount('99999999.99'), isNull);
    });
  });
}
