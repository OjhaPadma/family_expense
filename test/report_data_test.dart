import 'package:family_expense/core/colors.dart';
import 'package:family_expense/features/reports/report_data.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('CategoryTotal reads a row, including an uncategorized one', () {
    final c = CategoryTotal.fromRow({
      'category_id': 'c1',
      'category_name': 'Groceries',
      'total': 300.5,
      'share': 75.0,
    });
    expect(c.categoryId, 'c1');
    expect(c.name, 'Groceries');
    expect(c.total, 300.5);
    expect(c.share, 75);

    final u = CategoryTotal.fromRow({
      'category_id': null,
      'category_name': null,
      'total': '40.00',
      'share': '25.0',
    });
    expect(u.categoryId, isNull);
    expect(u.name, isNull);
    expect(u.total, 40);
  });

  test('MemberTotal reads a row', () {
    final m = MemberTotal.fromRow({'user_id': 'u1', 'total': 400, 'share': 100});
    expect(m.userId, 'u1');
    expect(m.total, 400);
  });

  test('MonthPoint and DayPoint read dates as plain days', () {
    final m = MonthPoint.fromRow({'month': '2026-07-01', 'total': 0});
    expect(m.month, DateTime(2026, 7, 1));
    expect(m.total, 0);
    final d = DayPoint.fromRow({'day': '2026-12-15', 'total': '300.00'});
    expect(d.day, DateTime(2026, 12, 15));
    expect(d.total, 300);
  });

  group('colorFromHex', () {
    test('parses #RRGGBB with or without the hash', () {
      expect(colorFromHex('#4CAF50'), const Color(0xFF4CAF50));
      expect(colorFromHex('3f51b5'), const Color(0xFF3F51B5));
    });

    test('returns null for anything else', () {
      expect(colorFromHex(null), isNull);
      expect(colorFromHex(''), isNull);
      expect(colorFromHex('#FFF'), isNull);
      expect(colorFromHex('red'), isNull);
    });
  });
}
