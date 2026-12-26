import '../../../core/l10n/formatters.dart';
import '../../../core/l10n/strings.dart';
import '../domain/reminder_timing.dart';
import '../model/reminder.dart';

/// Human-readable descriptions of reminders, shared by cards, the details
/// sheet and the editor.
class ReminderText {
  const ReminderText(this.f);

  final Formatters f;
  S get s => f.s;

  String recurrence(Recurrence r) => switch (r) {
        Recurrence.none => s.repeatNever,
        Recurrence.hourly => s.repeatHourly,
        Recurrence.daily => s.repeatDaily,
        Recurrence.weekly => s.repeatWeekly,
        Recurrence.monthly => s.repeatMonthly,
        Recurrence.yearly => s.repeatYearly,
      };

  /// "Every week", "Every 2 weeks".
  String every(Recurrence r, int interval) => interval == 1 ? recurrence(r) : s.everyN(r, interval);

  /// The whole rule: "Every 2 hours · 9:00–17:00 · Weekdays · until 5 Jan".
  String repeatRule(Reminder r) => [
        r.repeatDays.isEmpty ? every(r.recurrence, r.interval) : weekdays(r.repeatDays),
        if (r.recurrence == Recurrence.hourly && r.window != null) window(r.window!),
        if (r.repeatUntil != null) s.until(f.date(r.repeatUntil!)),
      ].join(' · ');

  /// The same for a place reminder that keeps watching.
  String placeRepeat(Reminder r) => [
        r.oncePerDay ? s.oncePerDay : s.keepAfterDone,
        if (r.repeatUntil != null) s.until(f.date(r.repeatUntil!)),
      ].join(' · ');

  String placeLabel(Reminder r) => r.category != null
      ? s.anyOf(r.category!)
      : r.placeName.isNotEmpty
      ? r.placeName
      : r.hasPlace
          ? '${r.latitude!.toStringAsFixed(4)}, ${r.longitude!.toStringAsFixed(4)}'
          : s.yourPlace;

  String trigger(Reminder r) =>
      '${r.trigger == TriggerType.arrive ? s.arriveAt : s.leave}: ${placeLabel(r)}';

  String weekdays(Set<int> days) {
    if (days.isEmpty || days.length == 7) return s.everyDay;
    if (days.length == 5 && days.containsAll({1, 2, 3, 4, 5})) return s.weekdaysOnly;
    final names = f.weekdayInitials();
    return (days.toList()..sort()).map((d) => names[d - 1]).join(', ');
  }

  String window(TimeWindow w) =>
      '${f.minuteOfDay(w.startMinute)}–${f.minuteOfDay(w.endMinute)} · ${weekdays(w.weekdays)}';

  /// Main line under the title.
  String headline(Reminder r, DateTime now) {
    if (r.isCompleted) return s.completedOn(f.dayLabel(r.completedAt!, now: now));
    if (r.isSnoozed(now)) return s.snoozedUntil(f.time(r.snoozedUntil!));
    if (r.isPlace) return trigger(r);
    final due = r.dueOccurrence(now);
    if (due != null) return f.dateTime(due, now: now);
    final next = r.nextFire(now);
    return next != null ? f.dateTime(next, now: now) : f.dateTime(r.dueAt!, now: now);
  }

  /// Small extra facts: repeat, heads-ups, active hours.
  List<String> facts(Reminder r) => [
        if (r.isTime && r.recurrence != Recurrence.none) repeatRule(r),
        if (r.isTime && r.preReminders.isNotEmpty) s.headsUpCount(r.preReminders.length),
        if (r.isPlace && r.repeat) placeRepeat(r),
        if (r.isPlace && r.window != null) window(r.window!),
      ];

  /// Short right-hand hint: "in 3 h", "Due now".
  String? trailing(Reminder r, DateTime now) {
    if (r.isCompleted || !r.enabled) return null;
    if (r.isDue(now)) return s.dueNow;
    final next = r.nextFire(now);
    return next == null ? null : f.relative(next, now: now);
  }
}
