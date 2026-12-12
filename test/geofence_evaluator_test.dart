import 'package:flutter_test/flutter_test.dart';
import 'package:location_based_reminder/features/location/domain/geofence_evaluator.dart';
import 'package:location_based_reminder/features/reminders/model/reminder.dart';

void main() {
  // ~0.0045° latitude ≈ 500 m.
  const lat = 23.8, lng = 90.4, away = 23.8045;

  Reminder office({TriggerType trigger = TriggerType.arrive, TimeWindow? window}) => Reminder(
        id: 'office',
        kind: ReminderKind.place,
        title: 'Submit report',
        createdAt: DateTime(2026, 1, 1),
        latitude: lat,
        longitude: lng,
        radiusMeters: 150,
        trigger: trigger,
        window: window,
      );

  final monday9 = DateTime(2026, 3, 2, 9, 30); // Monday

  test('arriving fires once', () {
    final e = GeofenceEvaluator();
    final r = office();
    expect(e.evaluate([r], away, lng, now: monday9), isEmpty);
    expect(e.evaluate([r], lat, lng, now: monday9.add(const Duration(minutes: 1))), [r]);
    expect(e.evaluate([r], lat, lng, now: monday9.add(const Duration(minutes: 2))), isEmpty);
  });

  test('leaving needs to have been inside first', () {
    final e = GeofenceEvaluator();
    final r = office(trigger: TriggerType.leave);
    expect(e.evaluate([r], away, lng, now: monday9), isEmpty);
    expect(e.evaluate([r], lat, lng, now: monday9), isEmpty);
    expect(e.evaluate([r], away, lng, now: monday9), [r]);
  });

  test('outside the time window the arrival waits, then fires when it opens', () {
    final e = GeofenceEvaluator();
    final r = office(window: const TimeWindow(startMinute: 9 * 60, endMinute: 17 * 60, weekdays: {1, 2, 3, 4, 5}));
    final early = DateTime(2026, 3, 2, 8, 30);
    expect(e.evaluate([r], away, lng, now: early), isEmpty);
    expect(e.evaluate([r], lat, lng, now: early.add(const Duration(minutes: 1))), isEmpty);
    expect(e.evaluate([r], lat, lng, now: DateTime(2026, 3, 2, 9, 1)), [r]);
  });

  test('a pending arrival is dropped if you leave before the window opens', () {
    final e = GeofenceEvaluator();
    final r = office(window: const TimeWindow(startMinute: 9 * 60, endMinute: 17 * 60));
    expect(e.evaluate([r], lat, lng, now: DateTime(2026, 3, 2, 8)), isEmpty);
    expect(e.evaluate([r], away, lng, now: DateTime(2026, 3, 2, 8, 30)), isEmpty);
    expect(e.evaluate([r], away, lng, now: DateTime(2026, 3, 2, 9, 5)), isEmpty);
  });

  test('weekdays only: no reminder on Saturday', () {
    final e = GeofenceEvaluator();
    final r = office(window: const TimeWindow(startMinute: 0, endMinute: 24 * 60 - 1, weekdays: {1, 2, 3, 4, 5}));
    final saturday = DateTime(2026, 3, 7, 12);
    expect(e.evaluate([r], away, lng, now: saturday), isEmpty);
    expect(e.evaluate([r], lat, lng, now: saturday), isEmpty);
  });

  test('overnight window (22:00–06:00)', () {
    const w = TimeWindow(startMinute: 22 * 60, endMinute: 6 * 60);
    expect(w.contains(DateTime(2026, 3, 2, 23)), isTrue);
    expect(w.contains(DateTime(2026, 3, 2, 5)), isTrue);
    expect(w.contains(DateTime(2026, 3, 2, 12)), isFalse);
  });

  test('state survives a restart (saved and restored)', () {
    final e = GeofenceEvaluator();
    final r = office(trigger: TriggerType.leave);
    e.evaluate([r], lat, lng, now: monday9);
    final restored = GeofenceEvaluator(saved: e.toJson());
    expect(restored.evaluate([r], away, lng, now: monday9.add(const Duration(minutes: 5))), [r]);
  });
}
