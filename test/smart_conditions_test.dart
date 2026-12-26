import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:location_based_reminder/app/app.dart';
import 'package:location_based_reminder/app/app_services.dart';
import 'package:location_based_reminder/core/l10n/formatters.dart';
import 'package:location_based_reminder/core/l10n/strings.dart';
import 'package:location_based_reminder/features/location/domain/geofence_evaluator.dart';
import 'package:location_based_reminder/features/reminders/domain/alarm_plan.dart';
import 'package:location_based_reminder/features/reminders/domain/reminder_timing.dart';
import 'package:location_based_reminder/features/reminders/model/reminder.dart';
import 'package:shared_preferences/shared_preferences.dart';

Reminder repeating(
  DateTime due,
  Recurrence recurrence, {
  String id = 't',
  int interval = 1,
  Set<int> weekdays = const {},
  TimeWindow? window,
  DateTime? until,
}) =>
    Reminder(
      id: id,
      kind: ReminderKind.time,
      title: 'Drink water',
      createdAt: DateTime(2026),
      dueAt: due,
      recurrence: recurrence,
      interval: interval,
      weekdays: weekdays,
      window: window,
      repeatUntil: until,
    );

List<DateTime> next(Reminder r, DateTime from, int count) {
  final out = <DateTime>[];
  DateTime? t = from;
  while (out.length < count && (t = r.occurrenceAfter(t!)) != null) {
    out.add(t!);
  }
  return out;
}

void main() {
  setUpAll(() => initializeDateFormatting());
  // 2026-03-02 is a Monday.

  test('weekdays only skips the weekend, forwards and backwards', () {
    final r = repeating(DateTime(2026, 3, 2, 9), Recurrence.daily, weekdays: {1, 2, 3, 4, 5});
    expect(next(r, DateTime(2026, 3, 5, 10), 2), [DateTime(2026, 3, 6, 9), DateTime(2026, 3, 9, 9)]);
    expect(r.occurrenceAtOrBefore(DateTime(2026, 3, 8, 12)), DateTime(2026, 3, 6, 9));
  });

  test('one chosen day is still found long after the start', () {
    final r = repeating(DateTime(2026, 3, 2, 9), Recurrence.daily, weekdays: {4});
    expect(r.occurrenceAfter(DateTime(2026, 9, 4)), DateTime(2026, 9, 10, 9));
    expect(r.occurrenceAtOrBefore(DateTime(2026, 9, 9)), DateTime(2026, 9, 3, 9));
    expect(r.occurrenceAtOrBefore(DateTime(2026, 3, 3)), isNull);
  });

  test('every 2 weeks and every 3 months', () {
    final w = repeating(DateTime(2026, 3, 2, 9), Recurrence.weekly, interval: 2);
    expect(next(w, DateTime(2026, 6, 1), 2), [DateTime(2026, 6, 8, 9), DateTime(2026, 6, 22, 9)]);
    final m = repeating(DateTime(2026, 1, 31, 9), Recurrence.monthly, interval: 3);
    expect(next(m, DateTime(2026, 2), 2), [DateTime(2026, 4, 30, 9), DateTime(2026, 7, 31, 9)]);
  });

  test('chosen days are ignored with a longer interval, so it can never be silent', () {
    final r = repeating(DateTime(2026, 3, 2, 9), Recurrence.daily, interval: 7, weekdays: {5});
    expect(r.occurrenceAfter(DateTime(2026, 3, 3)), DateTime(2026, 3, 9, 9));
  });

  group('hourly between set hours', () {
    const hours = TimeWindow(weekdays: {1, 2, 3, 4, 5});

    test('counts from the start of the hours and skips the weekend', () {
      final r = repeating(DateTime(2026, 3, 6, 12, 20), Recurrence.hourly, interval: 2, window: hours);
      expect(next(r, DateTime(2026, 3, 1), 4), [
        DateTime(2026, 3, 6, 13),
        DateTime(2026, 3, 6, 15),
        DateTime(2026, 3, 6, 17),
        DateTime(2026, 3, 9, 9),
      ]);
      expect(r.occurrenceAtOrBefore(DateTime(2026, 3, 8, 12)), DateTime(2026, 3, 6, 17));
      expect(r.occurrenceAtOrBefore(DateTime(2026, 3, 6, 12, 30)), isNull);
    });

    test('hours that run past midnight', () {
      final r = repeating(DateTime(2026, 3, 2), Recurrence.hourly,
          interval: 4, window: const TimeWindow(startMinute: 22 * 60, endMinute: 6 * 60));
      expect(next(r, DateTime(2026, 3, 2, 21), 4), [
        DateTime(2026, 3, 2, 22),
        DateTime(2026, 3, 3, 2),
        DateTime(2026, 3, 3, 6),
        DateTime(2026, 3, 3, 22),
      ]);
      expect(r.occurrenceAtOrBefore(DateTime(2026, 3, 3, 4)), DateTime(2026, 3, 3, 2));
    });

    test('without hours it runs around the clock', () {
      final r = repeating(DateTime(2026, 3, 2, 9, 15), Recurrence.hourly, interval: 5);
      expect(next(r, DateTime(2026, 3, 2, 20), 2), [DateTime(2026, 3, 3, 0, 15), DateTime(2026, 3, 3, 5, 15)]);
    });
  });

  test('last day: goes off on it, then ends once handled', () {
    final r = repeating(DateTime(2026, 3, 2, 9), Recurrence.daily, until: DateTime(2026, 3, 4));
    expect(next(r, DateTime(2026, 3, 1), 9).last, DateTime(2026, 3, 4, 9));
    final later = DateTime(2026, 3, 20);
    expect(r.dueOccurrence(later), DateTime(2026, 3, 4, 9));
    expect(r.hasEnded(later), isFalse); // still waiting to be handled
    expect(r.markDone(later).hasEnded(later), isTrue);
    expect(r.markDone(DateTime(2026, 3, 3, 10)).hasEnded(DateTime(2026, 3, 3, 10)), isFalse);
  });

  test('a repeat without a last day never ends', () {
    final r = repeating(DateTime(2026, 3, 2, 9), Recurrence.daily);
    expect(r.markDone(DateTime(2030)).hasEnded(DateTime(2030)), isFalse);
  });

  test('hourly reminders get enough alarms without crowding out others', () {
    final plan = AlarmPlan(Formatters(const S(AppLanguage.en)));
    final start = DateTime(2026, 3, 2);
    final one = repeating(start, Recurrence.hourly);
    expect(plan.build([one], start).length, AlarmPlan.hourlyAhead);
    final trip = repeating(DateTime(2026, 5), Recurrence.none, id: 'trip');
    final many = [for (var i = 0; i < 8; i++) repeating(start, Recurrence.hourly, id: 'h$i'), trip];
    expect(plan.build(many, start).map((a) => a.reminder.id), contains('trip'));
  });

  test('conditions survive saving', () {
    final r = repeating(DateTime(2026, 3, 2, 9), Recurrence.hourly,
            interval: 3, weekdays: {1, 3}, window: const TimeWindow(), until: DateTime(2026, 4))
        .copyWith(oncePerDay: true);
    final back = Reminder.fromJson(r.toJson());
    expect(back.toJson(), r.toJson());
    expect(back.weekdays, {1, 3});
    expect((back.interval, back.repeatUntil, back.oncePerDay), (3, DateTime(2026, 4), true));
  });

  group('repeating place', () {
    const lat = 23.8, lng = 90.4, away = 23.8045;
    final shop = Reminder(
      id: 'p',
      kind: ReminderKind.place,
      title: 'Buy milk',
      createdAt: DateTime(2026),
      latitude: lat,
      longitude: lng,
      repeat: true,
    );

    test('at most once a day', () {
      final e = GeofenceEvaluator();
      final r = shop.copyWith(oncePerDay: true, lastTriggeredAt: DateTime(2026, 3, 2, 9));
      e.evaluate([r], away, lng, now: DateTime(2026, 3, 2, 12));
      expect(e.evaluate([r], lat, lng, now: DateTime(2026, 3, 2, 13)), isEmpty);
      e.evaluate([r], away, lng, now: DateTime(2026, 3, 2, 23));
      expect(e.evaluate([r], lat, lng, now: DateTime(2026, 3, 3, 9)), [r]);
    });

    test('stops after its last day', () {
      final r = shop.copyWith(repeatUntil: DateTime(2026, 3, 2));
      expect(GeofenceEvaluator().evaluate([r], lat, lng, now: DateTime(2026, 3, 2, 23)), [r]);
      expect(GeofenceEvaluator().evaluate([r], lat, lng, now: DateTime(2026, 3, 3)), isEmpty);
      expect(r.hasEnded(DateTime(2026, 3, 3)), isTrue);
    });
  });

  Future<AppServices> pump(WidgetTester tester, Reminder r) async {
    tester.view.physicalSize = const Size(1200, 4000);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final app = AppServices.create(await SharedPreferences.getInstance());
    await app.store.upsertAll([r]);
    await tester.pumpWidget(ReminderApp(services: app, routeActions: false));
    await tester.pumpAndSettle();
    return app;
  }

  testWidgets('the editor saves weekdays and an interval', (tester) async {
    final start = DateTime.now().add(const Duration(days: 1));
    final app = await pump(tester, repeating(start, Recurrence.daily));
    await tester.tap(find.text('Drink water'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ActionChip, 'Weekdays'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(app.store.all.single.weekdays, {1, 2, 3, 4, 5});
  });

  test('an ended repeat moves to Done, and Restore brings it back for good', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final app = AppServices.create(await SharedPreferences.getInstance());
    final r = repeating(DateTime(2026, 3, 2, 9), Recurrence.daily, until: DateTime(2026, 3, 4));
    await app.store.upsert(r.markDone(DateTime(2026, 3, 5)));
    await app.engine.sync();
    expect(app.store.all.single.isCompleted, isTrue);
    await app.engine.restore(app.store.all.single);
    await app.engine.sync();
    expect(app.store.all.single.isCompleted, isFalse);
  });
}
