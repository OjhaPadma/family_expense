import 'dart:ui';

/// Parses a `#RRGGBB` string (the format stored in `categories.color`).
/// Returns null for anything else, so callers can fall back to a default.
Color? colorFromHex(String? hex) {
  if (hex == null) return null;
  final m = RegExp(r'^#?([0-9a-fA-F]{6})$').firstMatch(hex.trim());
  if (m == null) return null;
  return Color(0xFF000000 | int.parse(m.group(1)!, radix: 16));
}
