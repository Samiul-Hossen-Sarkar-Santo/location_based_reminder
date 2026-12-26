import '../model/reminder.dart';

/// Date maths for time reminders: occurrences of repeating reminders, what
/// is due now, what comes next and what "Done" means.
extension ReminderTiming on Reminder {

  /// The [n]th step of the repeat (0 = [dueAt]), before conditions such as
  /// weekdays or the end date are applied.
  DateTime? occurrence(int n) {
    final a = dueAt;
    if (a == null) return null;
    if (n == 0) return a;
    final k = n * interval;
    switch (recurrence) {
      case Recurrence.none:
        return null;
      case Recurrence.hourly:
        return a.add(Duration(hours: k));
      case Recurrence.daily:
        return DateTime(a.year, a.month, a.day + k, a.hour, a.minute);
      case Recurrence.weekly:
        return DateTime(a.year, a.month, a.day + 7 * k, a.hour, a.minute);
      case Recurrence.monthly:
        final y = a.year + (a.month - 1 + k) ~/ 12;
        final m = (a.month - 1 + k) % 12 + 1;
        return DateTime(y, m, _clampDay(y, m, a.day), a.hour, a.minute);
      case Recurrence.yearly:
        final y = a.year + k;
        return DateTime(y, a.month, _clampDay(y, a.month, a.day), a.hour, a.minute);
    }
  }

  int _clampDay(int y, int m, int d) {
    final last = DateTime(y, m + 1, 0).day;
    return d > last ? last : d;
  }

  /// Rough index of the occurrence near [t], to avoid looping from 0. Low
  /// enough that a full week of skipped days still lies after it.
  int _estimate(DateTime t) {
    final a = dueAt!;
    if (!t.isAfter(a)) return 0;
    final days = t.difference(a).inDays;
    final steps = switch (recurrence) {
      Recurrence.none => 0,
      Recurrence.hourly => t.difference(a).inHours,
      Recurrence.daily => days,
      Recurrence.weekly => days ~/ 7,
      Recurrence.monthly => (t.year - a.year) * 12 + t.month - a.month,
      Recurrence.yearly => t.year - a.year,
    };
    final n = steps ~/ interval - 8;
    return n < 0 ? 0 : n;
  }

  bool _onChosenDay(DateTime o) => repeatDays.isEmpty || repeatDays.contains(o.weekday);

  /// First moment after the last day the reminder repeats on.
  DateTime? get _repeatEnd {
    final u = repeatUntil;
    return u == null ? null : DateTime(u.year, u.month, u.day + 1);
  }

  /// Has the last day of the repeat passed?
  bool isPastRepeatEnd(DateTime t) {
    final end = _repeatEnd;
    return end != null && !t.isBefore(end);
  }

  /// Hourly with set hours: that day's times, counted from the start of the
  /// hours (every 2 h, 9–17 = 9, 11, 13, 15, 17).
  Iterable<DateTime> _hoursOn(DateTime day, TimeWindow w) sync* {
    if (w.weekdays.isNotEmpty && !w.weekdays.contains(day.weekday)) return;
    final length = w.allDay ? 24 * 60 - 1 : (w.endMinute - w.startMinute) % (24 * 60);
    for (var m = 0; m <= length; m += interval * 60) {
      final o = DateTime(day.year, day.month, day.day, 0, w.startMinute + m);
      if (!o.isBefore(dueAt!)) yield o;
    }
  }

  bool get _hasHours => recurrence == Recurrence.hourly && window != null;

  /// First occurrence strictly after [t].
  DateTime? occurrenceAfter(DateTime t) {
    if (dueAt == null) return null;
    if (recurrence == Recurrence.none) return dueAt!.isAfter(t) ? dueAt : null;
    final next = _hasHours ? _hoursAfter(t) : _stepAfter(t);
    return next == null || isPastRepeatEnd(next) ? null : next;
  }

  DateTime? _stepAfter(DateTime t) {
    for (var n = _estimate(t); n < 1000000; n++) {
      final o = occurrence(n)!;
      if (o.isAfter(t) && _onChosenDay(o)) return o;
    }
    return null;
  }

  DateTime? _hoursAfter(DateTime t) {
    final from = t.isAfter(dueAt!) ? t : dueAt!;
    // From the day before, for hours that run past midnight.
    for (var i = -1; i <= 8; i++) {
      for (final o in _hoursOn(DateTime(from.year, from.month, from.day + i), window!)) {
        if (o.isAfter(t)) return o;
      }
    }
    return null;
  }

  /// Latest occurrence at or before [t].
  DateTime? occurrenceAtOrBefore(DateTime t) {
    if (dueAt == null || dueAt!.isAfter(t)) return null;
    if (recurrence == Recurrence.none) return dueAt;
    if (isPastRepeatEnd(t)) {
      t = _repeatEnd!.subtract(const Duration(microseconds: 1));
      if (dueAt!.isAfter(t)) return null;
    }
    if (_hasHours) return _hoursAtOrBefore(t);
    DateTime? last;
    for (var n = _estimate(t); n < 1000000; n++) {
      final o = occurrence(n)!;
      if (o.isAfter(t)) break;
      if (_onChosenDay(o)) last = o;
    }
    return last;
  }

  DateTime? _hoursAtOrBefore(DateTime t) {
    for (var i = 0; i <= 8; i++) {
      final past = _hoursOn(DateTime(t.year, t.month, t.day - i), window!).where((o) => !o.isAfter(t));
      if (past.isNotEmpty) return past.last;
    }
    return null;
  }

  /// The occurrence that is due (went off, not yet done), if any.
  DateTime? dueOccurrence(DateTime now) {
    if (!isTime || !enabled || isCompleted) return null;
    final o = occurrenceAtOrBefore(now);
    if (o == null) return null;
    if (doneUntil != null && !o.isAfter(doneUntil!)) return null;
    return o;
  }

  /// Is this reminder going off right now (and not snoozed)?
  bool isDue(DateTime now) {
    if (!enabled || isCompleted) return false;
    if (snoozedUntil != null && snoozedUntil!.isAfter(now)) return false;
    return isPlace ? firedAt != null : dueOccurrence(now) != null;
  }

  bool isSnoozed(DateTime now) =>
      snoozedUntil != null && snoozedUntil!.isAfter(now) && !isCompleted;

  /// Next time this reminder will go off (time reminders only).
  DateTime? nextFire(DateTime now) {
    if (!isTime || !enabled || isCompleted) return null;
    if (isSnoozed(now)) return snoozedUntil;
    var from = now;
    if (doneUntil != null && doneUntil!.isAfter(from)) from = doneUntil!;
    return occurrenceAfter(from);
  }

  /// A repeating reminder whose end date leaves nothing more to do: nothing
  /// is due and it will not go off again. It then belongs under "Done".
  bool hasEnded(DateTime now) {
    if (repeatUntil == null || !enabled || isCompleted || isDue(now) || isSnoozed(now)) return false;
    return isPlace
        ? repeat && isPastRepeatEnd(now)
        : recurrence != Recurrence.none && nextFire(now) == null;
  }

  /// Applies "Done" for [occurrence] (or the currently due one).
  Reminder markDone(DateTime now, {DateTime? occurrence}) {
    if (isPlace) {
      // Both ways: handling the arrival leaves the leaving still to come.
      return repeat || (firedAt != null && onlyLeaveLeft)
          ? copyWith(clearFiredAt: true, clearSnooze: true)
          : copyWith(clearFiredAt: true, clearSnooze: true, completedAt: now);
    }
    if (recurrence == Recurrence.none) {
      return copyWith(completedAt: now, doneUntil: dueAt, clearSnooze: true);
    }
    // Nothing due yet: "Done" early skips the next occurrence.
    final from = doneUntil != null && doneUntil!.isAfter(now) ? doneUntil! : now;
    final occ = occurrence ?? dueOccurrence(now) ?? occurrenceAfter(from);
    if (occ == null) return copyWith(clearSnooze: true);
    final keep = doneUntil != null && doneUntil!.isAfter(occ) ? doneUntil : occ;
    return copyWith(doneUntil: keep, clearSnooze: true);
  }
}
