import 'package:intl/intl.dart';

import 'strings.dart';

/// Locale-aware dates, times and durations built on [S].
class Formatters {
  const Formatters(this.s);

  final S s;

  String get _locale => s.lang.code;

  /// "9:30 AM" / "সকাল ৯:৩০"
  String time(DateTime t) => DateFormat.jm(_locale).format(t);

  /// "Tue, 15 Dec" (+ year if not this year)
  String date(DateTime t, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    final pattern = t.year == ref.year ? DateFormat.MMMEd(_locale) : DateFormat.yMMMEd(_locale);
    return pattern.format(t);
  }

  /// "Today, 9:30 AM" / "Tomorrow, 9:30 AM" / "Tue, 15 Dec, 9:30 AM"
  String dateTime(DateTime t, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    return '${dayLabel(t, now: ref)}, ${time(t)}';
  }

  String dayLabel(DateTime t, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    final d = DateTime(t.year, t.month, t.day)
        .difference(DateTime(ref.year, ref.month, ref.day))
        .inDays;
    if (d == 0) return s.today;
    if (d == 1) return s.tomorrow;
    if (d == -1) return s.yesterday;
    return date(t, now: ref);
  }

  /// Compact length: "45 min", "3 h", "12 d".
  String shortDuration(Duration d) {
    final m = d.inMinutes.abs();
    if (m < 60) return s.minutesShort(m < 1 ? 1 : m);
    if (m < 48 * 60) return s.hoursShort((m / 60).round());
    return s.daysShort((m / (24 * 60)).round());
  }

  /// "in 3 h" / "3 h ago".
  String relative(DateTime t, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    final diff = t.difference(ref);
    if (diff.inSeconds.abs() < 60) return s.now;
    return diff.isNegative
        ? s.agoDuration(shortDuration(diff))
        : s.inDuration(shortDuration(diff));
  }

  /// Heads-up offsets in full words: "30 days", "2 weeks", "1 hour".
  String offset(int minutes) {
    if (minutes % (7 * 24 * 60) == 0 && minutes >= 7 * 24 * 60) {
      final w = minutes ~/ (7 * 24 * 60);
      // "14 days" reads better than "2 weeks" only for non-round counts.
      return s.weeksLong(w);
    }
    if (minutes % (24 * 60) == 0) return s.daysLong(minutes ~/ (24 * 60));
    if (minutes % 60 == 0) return s.hoursLong(minutes ~/ 60);
    return s.minutesLong(minutes);
  }

  String minuteOfDay(int minutes) =>
      time(DateTime(2000, 1, 1, minutes ~/ 60, minutes % 60));

  /// Short weekday names, Monday first (index 0 = DateTime.monday).
  List<String> weekdayInitials() {
    final f = DateFormat.E(_locale);
    // 2024-01-01 was a Monday.
    return [for (var i = 0; i < 7; i++) f.format(DateTime(2024, 1, 1 + i))];
  }

  /// "350 m" / "2.1 km": the key fact on place tiles.
  String compactDistance(double meters) => meters >= 1000
      ? s.km(s.n((meters / 1000).toStringAsFixed(1)))
      : s.meters(meters.round());

  String distance(double meters) => meters >= 1000
      ? s.kmAway(s.n((meters / 1000).toStringAsFixed(1)))
      : s.metersAway(meters.round());
}
