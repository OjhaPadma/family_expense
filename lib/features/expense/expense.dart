/// One row of the `expenses` table, as the app displays it.
///
/// [amount] is kept only for display (see `formatAmount`). Do not add or
/// compare amounts in Dart; totals come from SQL.
class Expense {
  const Expense({
    required this.id,
    required this.userId,
    required this.categoryId,
    required this.amount,
    required this.note,
    required this.spentOn,
  });

  final String id;
  final String userId;
  final String? categoryId;
  final num amount;
  final String? note;

  /// The calendar day, with no time of day.
  final DateTime spentOn;

  factory Expense.fromMap(Map<String, dynamic> row) {
    final day = DateTime.parse(row['spent_on'] as String);
    final note = (row['note'] as String?)?.trim();
    return Expense(
      id: row['id'] as String,
      userId: row['user_id'] as String,
      categoryId: row['category_id'] as String?,
      amount: num.parse('${row['amount']}'),
      note: (note == null || note.isEmpty) ? null : note,
      spentOn: DateTime(day.year, day.month, day.day),
    );
  }
}
