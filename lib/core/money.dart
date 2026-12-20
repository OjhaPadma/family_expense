import 'dart:ui' show FontFeature;

/// Money display. Amounts are `double` only at the boundary with Supabase
/// (the form parses one, the database returns one). Never add, subtract,
/// multiply or compare amounts in Dart: totals come from the SQL
/// `monthly_summary`.
///
/// Formats [amount] with exactly two decimals. Accepts the `num` or `String`
/// that Supabase may return for a `numeric` column; anything else (including
/// null) gives an empty string.
String formatAmount(Object? amount) {
  final value = switch (amount) {
    num n => n,
    String s => num.tryParse(s),
    _ => null,
  };
  return value == null ? '' : value.toStringAsFixed(2);
}

/// Use on amount text so the digits line up in lists (the PRD asks for
/// tabular figures): `TextStyle(fontFeatures: tabularFigures)`.
const tabularFigures = [FontFeature.tabularFigures()];
