import '../model/reminder.dart';

/// Date maths for time reminders: occurrences of repeating reminders, what
/// is due now, what comes next and what "Done" means.
extension ReminderTiming on Reminder {

  /// The [n]th occurrence (0 = [dueAt]).
  DateTime? occurrence(int n) {
    final a = dueAt;
    if (a == null) return null;
    if (n == 0) return a;
    switch (recurrence) {
      case Recurrence.none:
        return null;
      case Recurrence.daily:
        return DateTime(a.year, a.month, a.day + n, a.hour, a.minute);
      case Recurrence.weekly:
        return DateTime(a.year, a.month, a.day + 7 * n, a.hour, a.minute);
      case Recurrence.monthly:
        final y = a.year + (a.month - 1 + n) ~/ 12;
        final m = (a.month - 1 + n) % 12 + 1;
        return DateTime(y, m, _clampDay(y, m, a.day), a.hour, a.minute);
      case Recurrence.yearly:
        final y = a.year + n;
        return DateTime(y, a.month, _clampDay(y, a.month, a.day), a.hour, a.minute);
    }
  }

  int _clampDay(int y, int m, int d) {
    final last = DateTime(y, m + 1, 0).day;
    return d > last ? last : d;
  }

  /// Rough index of the occurrence near [t], to avoid looping from 0.
  int _estimate(DateTime t) {
    final a = dueAt!;
    if (!t.isAfter(a)) return 0;
    final days = t.difference(a).inDays;
    final n = switch (recurrence) {
      Recurrence.none => 0,
      Recurrence.daily => days,
      Recurrence.weekly => days ~/ 7,
      Recurrence.monthly => (t.year - a.year) * 12 + t.month - a.month,
      Recurrence.yearly => t.year - a.year,
    };
    return n < 2 ? 0 : n - 2;
  }

  /// First occurrence strictly after [t].
  DateTime? occurrenceAfter(DateTime t) {
    if (dueAt == null) return null;
    if (recurrence == Recurrence.none) return dueAt!.isAfter(t) ? dueAt : null;
    for (var n = _estimate(t); n < 100000; n++) {
      final o = occurrence(n)!;
      if (o.isAfter(t)) return o;
    }
    return null;
  }

  /// Latest occurrence at or before [t].
  DateTime? occurrenceAtOrBefore(DateTime t) {
    if (dueAt == null || dueAt!.isAfter(t)) return null;
    if (recurrence == Recurrence.none) return dueAt;
    DateTime? last;
    for (var n = _estimate(t); n < 100000; n++) {
      final o = occurrence(n)!;
      if (o.isAfter(t)) break;
      last = o;
    }
    return last;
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

  /// Applies "Done" for [occurrence] (or the currently due one).
  Reminder markDone(DateTime now, {DateTime? occurrence}) {
    if (isPlace) {
      return repeat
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
