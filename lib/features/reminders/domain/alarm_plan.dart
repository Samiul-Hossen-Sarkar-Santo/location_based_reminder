import '../../../core/l10n/formatters.dart';
import '../model/reminder.dart';
import 'reminder_timing.dart';

/// One alarm for Android to set.
class PlannedAlarm {
  const PlannedAlarm({
    required this.key,
    required this.reminder,
    required this.isHeadsUp,
    required this.at,
    required this.occurrence,
    required this.title,
    required this.body,
  });

  final String key;
  final Reminder reminder;
  final bool isHeadsUp;
  final DateTime at;
  final DateTime occurrence;
  final String title;
  final String body;

  Map<String, Object> toNative() => {
        'key': key,
        'rid': reminder.id,
        'kind': isHeadsUp ? 'pre' : 'main',
        'at': at.millisecondsSinceEpoch,
        'occ': occurrence.millisecondsSinceEpoch,
        'title': title,
        'body': body,
        'notifId': reminder.notificationId,
        'allowSnooze': true,
        'snooze': false,
      };
}

/// Works out every alarm the phone should hold: each time reminder's next
/// few occurrences plus their heads-ups. Pure, so it is easy to test.
class AlarmPlan {
  const AlarmPlan(this.format);

  final Formatters format;

  /// How many future occurrences of a repeating reminder to pre-schedule, so
  /// it keeps going off even if the app is not opened for a while.
  static const occurrencesAhead = 3;

  /// Hourly reminders need far more, or they would go quiet within hours.
  /// They share [hourlyBudget] so they cannot crowd out everything else.
  static const hourlyAhead = 48;
  static const hourlyBudget = 96;

  /// Android caps alarms per app (500); stay well below.
  static const maxAlarms = 200;

  /// Body text of the must-handle notification.
  String dueBody(Reminder r) =>
      r.note.isNotEmpty ? '${r.note}\n${format.s.notifTapHint}' : format.s.notifTapHint;

  List<PlannedAlarm> build(Iterable<Reminder> reminders, DateTime now) {
    final out = <PlannedAlarm>[];
    final hourly = reminders
        .where((r) => r.isTime && r.enabled && !r.isCompleted && r.recurrence == Recurrence.hourly)
        .length;
    final perHourly = hourly == 0 ? 0 : (hourlyBudget ~/ hourly).clamp(occurrencesAhead, hourlyAhead);
    for (final r in reminders) {
      if (!r.isTime || !r.enabled || r.isCompleted || r.dueAt == null) continue;

      if (r.isSnoozed(now)) {
        out.add(PlannedAlarm(
          key: 'snooze:${r.id}',
          reminder: r,
          isHeadsUp: false,
          at: r.snoozedUntil!,
          occurrence: r.dueOccurrence(now) ?? r.snoozedUntil!,
          title: r.title,
          body: dueBody(r),
        ));
      }

      var from = now;
      if (r.doneUntil != null && r.doneUntil!.isAfter(from)) from = r.doneUntil!;
      // Heads-ups are relative to occurrences that may be weeks away, so
      // look at occurrences after the later of now / doneUntil.
      final ahead = r.recurrence == Recurrence.hourly ? perHourly : occurrencesAhead;
      for (var i = 0; i < ahead; i++) {
        final occ = r.occurrenceAfter(from);
        if (occ == null) break;
        from = occ;
        final ms = occ.millisecondsSinceEpoch;
        out.add(PlannedAlarm(
          key: '${r.id}:main:$ms',
          reminder: r,
          isHeadsUp: false,
          at: occ,
          occurrence: occ,
          title: r.title,
          body: dueBody(r),
        ));
        for (final minutes in r.preReminders) {
          final at = occ.subtract(Duration(minutes: minutes));
          if (!at.isAfter(now)) continue;
          out.add(PlannedAlarm(
            key: '${r.id}:pre:$ms:$minutes',
            reminder: r,
            isHeadsUp: true,
            at: at,
            occurrence: occ,
            title: r.title,
            body: format.s.comingIn(format.offset(minutes), format.dateTime(occ, now: at)),
          ));
        }
      }
    }
    out.sort((a, b) => a.at.compareTo(b.at));
    return out.length > maxAlarms ? out.sublist(0, maxAlarms) : out;
  }
}
