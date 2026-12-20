import 'package:family_expense/core/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatAmount', () {
    test('always shows two decimals', () {
      expect(formatAmount(12.5), '12.50');
      expect(formatAmount(12), '12.00');
      expect(formatAmount(0.1), '0.10');
      expect(formatAmount(1234567.89), '1234567.89');
    });

    test('accepts the string form of a numeric column', () {
      expect(formatAmount('12.5'), '12.50');
      expect(formatAmount('7'), '7.00');
    });

    test('returns an empty string for missing or unreadable values', () {
      expect(formatAmount(null), '');
      expect(formatAmount('abc'), '');
      expect(formatAmount(const <int>[]), '');
    });
  });
}
