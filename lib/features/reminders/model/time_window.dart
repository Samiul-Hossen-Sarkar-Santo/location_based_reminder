/// Hours and days during which a place reminder may fire, e.g. 9:00–17:00
/// on weekdays. Outside the window an arrival is remembered and fires when
/// the window opens, if you are still there.
class TimeWindow {
  const TimeWindow({
    this.startMinute = 9 * 60,
    this.endMinute = 17 * 60,
    this.weekdays = const {},
  });

  /// Minutes after midnight. If start > end the window runs overnight.
  final int startMinute;
  final int endMinute;

  /// DateTime.weekday values (1 = Monday … 7 = Sunday). Empty = every day.
  final Set<int> weekdays;

  bool get allDay => startMinute == endMinute;

  bool contains(DateTime t) {
    if (weekdays.isNotEmpty && !weekdays.contains(t.weekday)) return false;
    if (allDay) return true;
    final m = t.hour * 60 + t.minute;
    return startMinute < endMinute
        ? m >= startMinute && m < endMinute
        : m >= startMinute || m < endMinute;
  }

  TimeWindow copyWith({int? startMinute, int? endMinute, Set<int>? weekdays}) =>
      TimeWindow(
        startMinute: startMinute ?? this.startMinute,
        endMinute: endMinute ?? this.endMinute,
        weekdays: weekdays ?? this.weekdays,
      );

  Map<String, dynamic> toJson() => {
        'start': startMinute,
        'end': endMinute,
        'days': weekdays.toList()..sort(),
      };

  factory TimeWindow.fromJson(Map<String, dynamic> j) => TimeWindow(
        startMinute: (j['start'] as num?)?.toInt() ?? 9 * 60,
        endMinute: (j['end'] as num?)?.toInt() ?? 17 * 60,
        weekdays: ((j['days'] as List?) ?? const [])
            .map((e) => (e as num).toInt())
            .toSet(),
      );
}
