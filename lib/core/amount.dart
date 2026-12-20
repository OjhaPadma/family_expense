/// The largest amount a form accepts (the PRD's limit for an expense or budget).
const maxAmountText = '99,999,999.99';
const _maxAmount = 99999999.99;

final _amountPattern = RegExp(r'^\d+(\.\d{1,2})?$');

/// Validates typed money for expense and budget forms: required, a plain number
/// with at most 2 decimals, more than 0, and not above [maxAmountText].
/// Returns the message to show, or null when the text is fine.
String? validateAmount(String? value) {
  final v = value?.trim() ?? '';
  if (v.isEmpty) return 'Enter amount';
  if (!_amountPattern.hasMatch(v)) return 'Use a number with up to 2 decimals';
  final n = double.parse(v);
  if (n <= 0) return 'Must be more than 0';
  if (n > _maxAmount) return 'The most you can enter is $maxAmountText';
  return null;
}
