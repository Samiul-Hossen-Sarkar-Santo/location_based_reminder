import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:location_based_reminder/core/l10n/formatters.dart';
import 'package:location_based_reminder/core/l10n/strings.dart';
import 'package:location_based_reminder/features/reminders/domain/alarm_plan.dart';
import 'package:location_based_reminder/features/reminders/model/reminder.dart';

void main() {
  setUpAll(() => initializeDateFormatting());

  final plan = AlarmPlan(Formatters(const S(AppLanguage.en)));
  final now = DateTime(2026, 3, 1, 12);

  Reminder trip({List<int> headsUps = const [], Recurrence recurrence = Recurrence.none}) => Reminder(
        id: 'trip',
        kind: ReminderKind.time,
        title: 'Flight to Sylhet',
        createdAt: DateTime(2026, 1, 1),
        dueAt: DateTime(2026, 4, 10, 9),
        recurrence: recurrence,
        preReminders: headsUps,
      );

  test('one main alarm plus one per heads-up', () {
    final alarms = plan.build([trip(headsUps: [30 * 24 * 60, 10 * 24 * 60])], now);
    final mains = alarms.where((a) => !a.isHeadsUp).toList();
    final pre = alarms.where((a) => a.isHeadsUp).toList();
    expect(mains.single.at, DateTime(2026, 4, 10, 9));
    expect(pre.map((a) => a.at), containsAll([DateTime(2026, 3, 11, 9), DateTime(2026, 3, 31, 9)]));
    expect(pre.first.body, contains('days'));
  });

  test('heads-ups already in the past are skipped', () {
    final alarms = plan.build([trip(headsUps: [60 * 24 * 60])], now); // 60 days before = Feb
    expect(alarms.where((a) => a.isHeadsUp), isEmpty);
  });

  test('keys are unique and stable', () {
    final a = plan.build([trip(headsUps: [60], recurrence: Recurrence.daily)], now);
    final b = plan.build([trip(headsUps: [60], recurrence: Recurrence.daily)], now);
    expect(a.map((x) => x.key).toSet().length, a.length);
    expect(a.map((x) => x.key), b.map((x) => x.key));
  });

  test('recurring reminders schedule a few occurrences ahead', () {
    final alarms = plan.build([trip(recurrence: Recurrence.daily)], DateTime(2026, 4, 10, 10));
    expect(alarms.where((a) => !a.isHeadsUp).length, AlarmPlan.occurrencesAhead);
  });

  test('disabled and completed reminders get no alarms', () {
    expect(plan.build([trip().copyWith(enabled: false)], now), isEmpty);
    expect(plan.build([trip().copyWith(completedAt: now)], now), isEmpty);
  });
}
