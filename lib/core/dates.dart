import 'package:intl/intl.dart';

/// Header text for a day in a list: "Today", "Yesterday", "Tue, 9 Dec", or
/// "9 Dec 2025" when the day is in another year. [today] is injectable for tests.
String formatDayHeader(DateTime day, {DateTime? today}) {
  final now = today ?? DateTime.now();
  final d = DateTime(day.year, day.month, day.day);
  final t = DateTime(now.year, now.month, now.day);
  final diff = t.difference(d).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  if (d.year == t.year) return DateFormat('EEE, d MMM').format(d);
  return DateFormat('d MMM y').format(d);
}

/// Quick date ranges for filtering. `all` means no limit.
enum DatePreset { all, thisWeek, thisMonth, lastMonth, thisYear, custom }

/// The inclusive day range for [preset] relative to [today] (weeks start on
/// Monday), or null for [DatePreset.all] and [DatePreset.custom].
({DateTime from, DateTime to})? presetRange(DatePreset preset, DateTime today) {
  final t = DateTime(today.year, today.month, today.day);
  switch (preset) {
    case DatePreset.thisWeek:
      final start = t.subtract(Duration(days: t.weekday - 1));
      return (from: start, to: start.add(const Duration(days: 6)));
    case DatePreset.thisMonth:
      return (
        from: DateTime(t.year, t.month, 1),
        to: DateTime(t.year, t.month + 1, 0),
      );
    case DatePreset.lastMonth:
      return (
        from: DateTime(t.year, t.month - 1, 1),
        to: DateTime(t.year, t.month, 0),
      );
    case DatePreset.thisYear:
      return (from: DateTime(t.year, 1, 1), to: DateTime(t.year, 12, 31));
    case DatePreset.all:
    case DatePreset.custom:
      return null;
  }
}

/// The last day a date picker offers: today, or [selected] when that is later
/// (saved from a timezone ahead of this one), which the picker requires.
DateTime lastPickableDay(DateTime selected, {DateTime? today}) {
  final now = today ?? DateTime.now();
  return selected.isAfter(now) ? selected : now;
}
