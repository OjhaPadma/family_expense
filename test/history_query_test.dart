import 'package:family_expense/features/expense/expense_repository.dart';
import 'package:family_expense/features/history/history_query.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HistoryQuery', () {
    test('equal queries are equal (needed as a provider key)', () {
      const a = HistoryQuery(familyId: 'f', search: 'milk', categoryIds: ['c1', 'c2']);
      const b = HistoryQuery(familyId: 'f', search: 'milk', categoryIds: ['c1', 'c2']);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('different fields make different queries', () {
      const base = HistoryQuery(familyId: 'f');
      expect(base == const HistoryQuery(familyId: 'f', search: 'x'), isFalse);
      expect(base == const HistoryQuery(familyId: 'f', categoryIds: ['c']), isFalse);
      expect(base == const HistoryQuery(familyId: 'f', sort: HistorySort.oldest), isFalse);
      expect(base == const HistoryQuery(familyId: 'f', limit: 100), isFalse);
      expect(base == HistoryQuery(familyId: 'f', from: DateTime(2026, 1, 1)), isFalse);
    });

    test('only filters count as filters, not sorting or paging', () {
      expect(const HistoryQuery(familyId: 'f').hasFilters, isFalse);
      expect(
        const HistoryQuery(familyId: 'f', sort: HistorySort.highest, limit: 100)
            .hasFilters,
        isFalse,
      );
      expect(const HistoryQuery(familyId: 'f', search: '  ').hasFilters, isFalse);
      expect(const HistoryQuery(familyId: 'f', search: 'a').hasFilters, isTrue);
      expect(const HistoryQuery(familyId: 'f', categoryIds: ['c']).hasFilters, isTrue);
      expect(HistoryQuery(familyId: 'f', to: DateTime(2026, 1, 1)).hasFilters, isTrue);
    });
  });

  group('HistorySort', () {
    test('maps to column and direction', () {
      expect(HistorySort.newest.byAmount, isFalse);
      expect(HistorySort.newest.ascending, isFalse);
      expect(HistorySort.oldest.ascending, isTrue);
      expect(HistorySort.highest.byAmount, isTrue);
      expect(HistorySort.highest.ascending, isFalse);
      expect(HistorySort.lowest.byAmount, isTrue);
      expect(HistorySort.lowest.ascending, isTrue);
    });
  });

  group('likeValueFor', () {
    test('wraps the text so it matches anywhere, in double quotes', () {
      expect(likeValueFor('milk'), '"*milk*"');
    });

    test('drops wildcard and escape characters', () {
      expect(likeValueFor('50%_off*"x"\\'), '"*50offx*"');
    });

    test('keeps commas and brackets inside the quotes', () {
      expect(likeValueFor('a,b(c)'), '"*a,b(c)*"');
    });

    test('an empty or all-symbol term still gives a valid pattern', () {
      expect(likeValueFor('%%'), '"**"');
    });
  });
}
