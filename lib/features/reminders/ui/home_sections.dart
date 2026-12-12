import '../domain/reminder_timing.dart';
import '../model/reminder.dart';

enum HomeFilter { all, time, places, done }

enum HomeSection { due, upcoming, places, paused, done }

/// Groups and orders reminders for the home list. Pure, so it is testable.
Map<HomeSection, List<Reminder>> buildHomeSections(
  Iterable<Reminder> reminders,
  HomeFilter filter,
  DateTime now,
) {
  final visible = reminders.where((r) => switch (filter) {
        HomeFilter.all => !r.isCompleted,
        HomeFilter.time => r.isTime && !r.isCompleted,
        HomeFilter.places => r.isPlace && !r.isCompleted,
        HomeFilter.done => r.isCompleted,
      });

  final out = {for (final s in HomeSection.values) s: <Reminder>[]};
  for (final r in visible) {
    final HomeSection section;
    if (r.isCompleted) {
      section = HomeSection.done;
    } else if (!r.enabled) {
      section = HomeSection.paused;
    } else if (r.isDue(now)) {
      section = HomeSection.due;
    } else if (r.isPlace) {
      section = HomeSection.places;
    } else {
      section = HomeSection.upcoming;
    }
    out[section]!.add(r);
  }

  final far = DateTime(9999);
  out[HomeSection.upcoming]!.sort((a, b) => (a.nextFire(now) ?? far).compareTo(b.nextFire(now) ?? far));
  out[HomeSection.done]!.sort((a, b) => b.completedAt!.compareTo(a.completedAt!));
  out[HomeSection.places]!.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
  out.removeWhere((_, list) => list.isEmpty);
  return out;
}
