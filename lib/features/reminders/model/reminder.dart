import '../../location/domain/place_category.dart';
import 'time_window.dart';

export '../../location/domain/place_category.dart';
export 'time_window.dart';

/// What makes a reminder go off.
enum ReminderKind { time, place }

/// When a place reminder fires relative to its place.
enum TriggerType { arrive, leave, both }

/// How a time reminder repeats.
enum Recurrence { none, hourly, daily, weekly, monthly, yearly }

/// A reminder, either for a time (optionally repeating, with heads-ups
/// before it) or for a place (arrive / leave).
class Reminder {
  const Reminder({
    required this.id,
    required this.kind,
    required this.title,
    this.note = '',
    required this.createdAt,
    // time
    this.dueAt,
    this.recurrence = Recurrence.none,
    this.interval = 1,
    this.weekdays = const {},
    this.repeatUntil,
    this.preReminders = const [],
    this.doneUntil,
    this.snoozedUntil,
    // place
    this.latitude,
    this.longitude,
    this.radiusMeters = 150,
    this.placeName = '',
    this.category,
    this.matchedPlace = '',
    this.trigger = TriggerType.arrive,
    this.repeat = false,
    this.oncePerDay = false,
    this.window,
    this.firedAt,
    // common
    this.enabled = true,
    this.completedAt,
    this.lastTriggeredAt,
    this.lastArrivedAt,
    this.lastLeftAt,
  });

  final String id;
  final ReminderKind kind;
  final String title;
  final String note;
  final DateTime createdAt;

  /// Time reminders: the first occurrence. Repeats are computed from it.
  final DateTime? dueAt;
  final Recurrence recurrence;

  /// Every [interval] hours / days / weeks / months / years.
  final int interval;

  /// Daily repeats: only on these DateTime.weekday values. Empty = all.
  /// Read it through [repeatDays].
  final Set<int> weekdays;

  /// Repeating reminders of both kinds: the last day they may go off.
  final DateTime? repeatUntil;

  /// Heads-ups before each occurrence, in minutes (e.g. 43200 = 30 days).
  final List<int> preReminders;

  /// Occurrences at or before this moment have been marked done.
  final DateTime? doneUntil;
  final DateTime? snoozedUntil;

  final double? latitude;
  final double? longitude;
  final double radiusMeters;
  final String placeName;

  /// Any place of this kind, instead of one fixed place. Such a reminder has
  /// no coordinates of its own.
  final PlaceCategory? category;

  /// With [category]: the place that last set it off.
  final String matchedPlace;
  final TriggerType trigger;

  /// Place reminders: keep watching after it has been marked done.
  final bool repeat;

  /// With [repeat]: stay quiet after the first time each day.
  final bool oncePerDay;

  /// Place reminders: when they may go off. Hourly time reminders: the hours
  /// (and days) they run through.
  final TimeWindow? window;

  /// Place reminders: when it went off. Non-null = waiting to be handled.
  final DateTime? firedAt;

  final bool enabled;

  /// Finished for good (one-time reminder done). Shown under "Done".
  final DateTime? completedAt;
  final DateTime? lastTriggeredAt;

  /// [TriggerType.both] only: when it last went off for each side.
  final DateTime? lastArrivedAt;
  final DateTime? lastLeftAt;

  /// Which side set it off last.
  TriggerType get firedOn {
    if (trigger != TriggerType.both) return trigger;
    final left = lastLeftAt, arrived = lastArrivedAt;
    return left != null && (arrived == null || left.isAfter(arrived)) ? TriggerType.leave : TriggerType.arrive;
  }

  /// One time, both ways, and the arrival is behind you: leaving is next.
  bool get onlyLeaveLeft =>
      trigger == TriggerType.both && !repeat && lastArrivedAt != null && firedOn == TriggerType.arrive;

  /// Can still go off. Usually not while waiting to be handled, but with
  /// both sides, leaving must be noticed even if the arrival was never
  /// marked done.
  bool get canGoOff => firedAt == null || (trigger == TriggerType.both && (repeat || onlyLeaveLeft));

  /// The side to show: what set it off, or what it is waiting for.
  TriggerType get shownTrigger => firedAt != null ? firedOn : (onlyLeaveLeft ? TriggerType.leave : trigger);

  /// Days a daily reminder is limited to. Only for a plain "every day":
  /// combined with "every 7 days" the two could rule each other out.
  Set<int> get repeatDays => recurrence == Recurrence.daily && interval == 1 ? weekdays : const {};

  static int maxInterval(Recurrence r) => switch (r) {
        Recurrence.none => 1,
        Recurrence.hourly => 12,
        Recurrence.daily => 90,
        Recurrence.weekly => 26,
        Recurrence.monthly => 24,
        Recurrence.yearly => 10,
      };

  bool get isTime => kind == ReminderKind.time;
  bool get isPlace => kind == ReminderKind.place;
  bool get isCompleted => completedAt != null;
  /// Has something to watch for: a fixed place or a kind of place.
  bool get isWatchable => isPlace && (hasPlace || category != null);
  bool get hasPlace => latitude != null && longitude != null;

  /// Stable positive id for notifications (leaves room for +1..+4).
  int get notificationId => (id.hashCode & 0x3fffffff) + 16;

  // ------------------------------------------------------------- copy/json

  Reminder copyWith({
    ReminderKind? kind,
    String? title,
    String? note,
    DateTime? dueAt,
    Recurrence? recurrence,
    int? interval,
    Set<int>? weekdays,
    DateTime? repeatUntil,
    bool clearRepeatUntil = false,
    List<int>? preReminders,
    DateTime? doneUntil,
    bool clearDoneUntil = false,
    DateTime? snoozedUntil,
    bool clearSnooze = false,
    double? latitude,
    double? longitude,
    bool clearLocation = false,
    PlaceCategory? category,
    bool clearCategory = false,
    String? matchedPlace,
    double? radiusMeters,
    String? placeName,
    TriggerType? trigger,
    bool? repeat,
    bool? oncePerDay,
    TimeWindow? window,
    bool clearWindow = false,
    DateTime? firedAt,
    bool clearFiredAt = false,
    bool? enabled,
    DateTime? completedAt,
    bool clearCompleted = false,
    DateTime? lastTriggeredAt,
    DateTime? lastArrivedAt,
    DateTime? lastLeftAt,
    bool clearLastTriggered = false,
  }) {
    return Reminder(
      id: id,
      kind: kind ?? this.kind,
      title: title ?? this.title,
      note: note ?? this.note,
      createdAt: createdAt,
      dueAt: dueAt ?? this.dueAt,
      recurrence: recurrence ?? this.recurrence,
      interval: interval ?? this.interval,
      weekdays: weekdays ?? this.weekdays,
      repeatUntil: clearRepeatUntil ? null : (repeatUntil ?? this.repeatUntil),
      preReminders: preReminders ?? this.preReminders,
      doneUntil: clearDoneUntil ? null : (doneUntil ?? this.doneUntil),
      snoozedUntil: clearSnooze ? null : (snoozedUntil ?? this.snoozedUntil),
      latitude: clearLocation ? null : (latitude ?? this.latitude),
      longitude: clearLocation ? null : (longitude ?? this.longitude),
      category: clearCategory ? null : (category ?? this.category),
      matchedPlace: matchedPlace ?? this.matchedPlace,
      radiusMeters: radiusMeters ?? this.radiusMeters,
      placeName: placeName ?? this.placeName,
      trigger: trigger ?? this.trigger,
      repeat: repeat ?? this.repeat,
      oncePerDay: oncePerDay ?? this.oncePerDay,
      window: clearWindow ? null : (window ?? this.window),
      firedAt: clearFiredAt ? null : (firedAt ?? this.firedAt),
      enabled: enabled ?? this.enabled,
      completedAt: clearCompleted ? null : (completedAt ?? this.completedAt),
      lastTriggeredAt: clearLastTriggered ? null : (lastTriggeredAt ?? this.lastTriggeredAt),
      lastArrivedAt: clearLastTriggered ? null : (lastArrivedAt ?? this.lastArrivedAt),
      lastLeftAt: clearLastTriggered ? null : (lastLeftAt ?? this.lastLeftAt),
    );
  }

  static String? _date(DateTime? d) => d?.toIso8601String();
  static DateTime? _parse(Object? v) => v is String ? DateTime.tryParse(v) : null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'title': title,
        'note': note,
        'createdAt': _date(createdAt),
        'dueAt': _date(dueAt),
        'recurrence': recurrence.name,
        'interval': interval,
        'weekdays': weekdays.toList()..sort(),
        'repeatUntil': _date(repeatUntil),
        'preReminders': preReminders,
        'doneUntil': _date(doneUntil),
        'snoozedUntil': _date(snoozedUntil),
        'latitude': latitude,
        'longitude': longitude,
        'radiusMeters': radiusMeters,
        'placeName': placeName,
        'category': category?.name,
        'matchedPlace': matchedPlace,
        'trigger': trigger.name,
        'repeat': repeat,
        'oncePerDay': oncePerDay,
        'window': window?.toJson(),
        'firedAt': _date(firedAt),
        'enabled': enabled,
        'completedAt': _date(completedAt),
        'lastTriggeredAt': _date(lastTriggeredAt),
        'lastArrivedAt': _date(lastArrivedAt),
        'lastLeftAt': _date(lastLeftAt),
      };

  /// Also reads reminders saved by version 1 (place-only, no "kind").
  factory Reminder.fromJson(Map<String, dynamic> j) {
    T byName<T extends Enum>(List<T> values, Object? name, T fallback) =>
        values.firstWhere((v) => v.name == name, orElse: () => fallback);
    final recurrence = byName(Recurrence.values, j['recurrence'], Recurrence.none);
    return Reminder(
      id: j['id'] as String,
      kind: byName(ReminderKind.values, j['kind'], ReminderKind.place),
      title: j['title'] as String? ?? '',
      note: j['note'] as String? ?? '',
      createdAt: _parse(j['createdAt']) ?? DateTime.now(),
      dueAt: _parse(j['dueAt']),
      recurrence: recurrence,
      interval: ((j['interval'] as num?)?.toInt() ?? 1).clamp(1, maxInterval(recurrence)),
      weekdays: ((j['weekdays'] as List?) ?? const []).map((e) => (e as num).toInt()).toSet(),
      repeatUntil: _parse(j['repeatUntil']),
      preReminders: ((j['preReminders'] as List?) ?? const [])
          .map((e) => (e as num).toInt())
          .toList(),
      doneUntil: _parse(j['doneUntil']),
      snoozedUntil: _parse(j['snoozedUntil']),
      latitude: (j['latitude'] as num?)?.toDouble(),
      longitude: (j['longitude'] as num?)?.toDouble(),
      radiusMeters: (j['radiusMeters'] as num?)?.toDouble() ?? 150,
      placeName: j['placeName'] as String? ?? '',
      category: PlaceCategory.values.asNameMap()[j['category']],
      matchedPlace: j['matchedPlace'] as String? ?? '',
      trigger: byName(TriggerType.values, j['trigger'], TriggerType.arrive),
      repeat: j['repeat'] as bool? ?? false,
      oncePerDay: j['oncePerDay'] as bool? ?? false,
      window: j['window'] is Map
          ? TimeWindow.fromJson((j['window'] as Map).cast<String, dynamic>())
          : null,
      firedAt: _parse(j['firedAt']),
      enabled: j['enabled'] as bool? ?? true,
      completedAt: _parse(j['completedAt']),
      lastTriggeredAt: _parse(j['lastTriggeredAt']),
      lastArrivedAt: _parse(j['lastArrivedAt']),
      lastLeftAt: _parse(j['lastLeftAt']),
    );
  }
}
