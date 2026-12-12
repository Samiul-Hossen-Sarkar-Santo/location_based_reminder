import 'package:flutter_test/flutter_test.dart';
import 'package:location_based_reminder/features/reminders/domain/reminder_timing.dart';
import 'package:location_based_reminder/features/reminders/model/reminder.dart';

Reminder timeReminder(DateTime due, {Recurrence recurrence = Recurrence.none}) => Reminder(
      id: 't1',
      kind: ReminderKind.time,
      title: 'Pay rent',
      createdAt: DateTime(2026, 1, 1),
      dueAt: due,
      recurrence: recurrence,
    );

void main() {
  group('one-off time reminder', () {
    final r = timeReminder(DateTime(2026, 3, 10, 9));

    test('is not due before its time, due after', () {
      expect(r.isDue(DateTime(2026, 3, 10, 8, 59)), isFalse);
      expect(r.isDue(DateTime(2026, 3, 10, 9)), isTrue);
      expect(r.nextFire(DateTime(2026, 3, 1)), DateTime(2026, 3, 10, 9));
    });

    test('Done completes it', () {
      final done = r.markDone(DateTime(2026, 3, 10, 9, 5));
      expect(done.isCompleted, isTrue);
      expect(done.isDue(DateTime(2026, 3, 11)), isFalse);
    });

    test('snooze hides it until the snooze ends', () {
      final s = r.copyWith(snoozedUntil: DateTime(2026, 3, 10, 9, 10));
      expect(s.isDue(DateTime(2026, 3, 10, 9, 5)), isFalse);
      expect(s.isDue(DateTime(2026, 3, 10, 9, 10)), isTrue);
    });
  });

  group('recurring time reminder', () {
    test('daily: Done on the due one moves to the next day', () {
      final r = timeReminder(DateTime(2026, 3, 10, 9), recurrence: Recurrence.daily);
      final now = DateTime(2026, 3, 12, 10);
      expect(r.dueOccurrence(now), DateTime(2026, 3, 12, 9));
      final done = r.markDone(now);
      expect(done.isCompleted, isFalse);
      expect(done.isDue(now), isFalse);
      expect(done.nextFire(now), DateTime(2026, 3, 13, 9));
    });

    test('daily: Done early skips the next one', () {
      final r = timeReminder(DateTime(2026, 3, 10, 9), recurrence: Recurrence.daily)
          .copyWith(doneUntil: DateTime(2026, 3, 12, 9));
      final now = DateTime(2026, 3, 12, 20);
      final skipped = r.markDone(now);
      expect(skipped.nextFire(now), DateTime(2026, 3, 14, 9));
    });

    test('monthly on the 31st clamps to short months', () {
      final r = timeReminder(DateTime(2026, 1, 31, 8), recurrence: Recurrence.monthly);
      expect(r.occurrence(1), DateTime(2026, 2, 28, 8));
      expect(r.occurrence(2), DateTime(2026, 3, 31, 8));
    });

    test('yearly on 29 Feb falls on 28 Feb in normal years', () {
      final r = timeReminder(DateTime(2028, 2, 29, 8), recurrence: Recurrence.yearly);
      expect(r.occurrence(1), DateTime(2029, 2, 28, 8));
      expect(r.occurrence(4), DateTime(2032, 2, 29, 8));
    });

    test('weekly next fire after a long gap', () {
      final r = timeReminder(DateTime(2026, 1, 5, 18), recurrence: Recurrence.weekly); // a Monday
      final next = r.nextFire(DateTime(2026, 6, 3, 12))!; // a Wednesday
      expect(next.weekday, DateTime.monday);
      expect(next, DateTime(2026, 6, 8, 18));
    });
  });

  group('place reminder', () {
    final r = Reminder(
      id: 'p1',
      kind: ReminderKind.place,
      title: 'Buy milk',
      createdAt: DateTime(2026, 1, 1),
      latitude: 23.8,
      longitude: 90.4,
    );

    test('due only once fired', () {
      expect(r.isDue(DateTime(2026, 3, 1)), isFalse);
      expect(r.copyWith(firedAt: DateTime(2026, 3, 1)).isDue(DateTime(2026, 3, 1)), isTrue);
    });

    test('Done completes a one-time place reminder, re-arms a repeating one', () {
      final fired = r.copyWith(firedAt: DateTime(2026, 3, 1));
      expect(fired.markDone(DateTime(2026, 3, 1)).isCompleted, isTrue);
      final rearmed = fired.copyWith(repeat: true).markDone(DateTime(2026, 3, 1));
      expect(rearmed.isCompleted, isFalse);
      expect(rearmed.firedAt, isNull);
    });
  });

  test('v1 data (no kind field) loads as a place reminder', () {
    final r = Reminder.fromJson({
      'id': 'old',
      'title': 'Pick up parcel',
      'createdAt': DateTime(2025, 12, 1).toIso8601String(),
      'latitude': 23.75,
      'longitude': 90.39,
      'radiusMeters': 200.0,
      'placeName': 'Post office',
      'trigger': 'arrive',
      'repeat': false,
      'enabled': true,
    });
    expect(r.kind, ReminderKind.place);
    expect(r.placeName, 'Post office');
    expect(r.radiusMeters, 200);
    expect(Reminder.fromJson(r.toJson()).toJson(), r.toJson());
  });
}
