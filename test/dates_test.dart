import 'package:family_expense/core/dates.dart';
import 'package:family_expense/features/expense/expense.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = DateTime(2026, 12, 18, 23, 59);

  group('formatDayHeader', () {
    test('says Today and Yesterday', () {
      expect(formatDayHeader(DateTime(2026, 12, 18), today: today), 'Today');
      expect(formatDayHeader(DateTime(2026, 12, 17), today: today), 'Yesterday');
    });

    test('uses weekday and day for earlier days this year', () {
      expect(formatDayHeader(DateTime(2026, 12, 9), today: today), 'Wed, 9 Dec');
    });

    test('adds the year for another year', () {
      expect(formatDayHeader(DateTime(2025, 12, 9), today: today), '9 Dec 2025');
    });

    test('ignores the time of day', () {
      expect(
        formatDayHeader(DateTime(2026, 12, 18, 0, 5), today: DateTime(2026, 12, 18, 23, 59)),
        'Today',
      );
    });
  });

  group('Expense.fromMap', () {
    test('parses a row and trims the note', () {
      final e = Expense.fromMap({
        'id': 'e1',
        'user_id': 'u1',
        'category_id': null,
        'amount': '12.50',
        'note': '  Lunch ',
        'spent_on': '2026-12-18',
      });
      expect(e.amount, 12.5);
      expect(e.note, 'Lunch');
      expect(e.categoryId, isNull);
      expect(e.spentOn, DateTime(2026, 12, 18));
    });

    test('treats a blank note as no note', () {
      final e = Expense.fromMap({
        'id': 'e1',
        'user_id': 'u1',
        'category_id': 'c1',
        'amount': 7,
        'note': '   ',
        'spent_on': '2026-12-18',
      });
      expect(e.note, isNull);
      expect(e.amount, 7);
    });
  });

  group('presetRange', () {
    // Thursday 18 Dec 2026
    final t = DateTime(2026, 12, 18, 15, 30);

    test('this week runs Monday to Sunday', () {
      final r = presetRange(DatePreset.thisWeek, t)!;
      expect(r.from, DateTime(2026, 12, 14));
      expect(r.to, DateTime(2026, 12, 20));
    });

    test('this month and last month', () {
      expect(presetRange(DatePreset.thisMonth, t)!.from, DateTime(2026, 12, 1));
      expect(presetRange(DatePreset.thisMonth, t)!.to, DateTime(2026, 12, 31));
      expect(presetRange(DatePreset.lastMonth, t)!.from, DateTime(2026, 11, 1));
      expect(presetRange(DatePreset.lastMonth, t)!.to, DateTime(2026, 11, 30));
    });

    test('last month wraps over the new year', () {
      final jan = DateTime(2027, 1, 10);
      expect(presetRange(DatePreset.lastMonth, jan)!.from, DateTime(2026, 12, 1));
      expect(presetRange(DatePreset.lastMonth, jan)!.to, DateTime(2026, 12, 31));
    });

    test('this year', () {
      expect(presetRange(DatePreset.thisYear, t)!.from, DateTime(2026, 1, 1));
      expect(presetRange(DatePreset.thisYear, t)!.to, DateTime(2026, 12, 31));
    });

    test('all and custom have no preset range', () {
      expect(presetRange(DatePreset.all, t), isNull);
      expect(presetRange(DatePreset.custom, t), isNull);
    });
  });
}
