import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/l10n/formatters.dart';
import '../../../core/platform/native_bridge.dart';
import '../../../core/settings/settings_store.dart';
import '../data/reminder_store.dart';
import '../model/reminder.dart';
import 'alarm_plan.dart';
import 'reminder_timing.dart';

/// Keeps reminders, Android alarms, notifications and the home-screen widget
/// in step, and is the one place UI actions (done, snooze, delete…) go
/// through.
///
/// Native side effects are best effort: the reminder list stays correct even
/// if a call fails, and the next sync repairs it.
class ReminderEngine extends ChangeNotifier {
  ReminderEngine({
    required this.store,
    required this.settings,
    required this.bridge,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final ReminderStore store;
  final SettingsStore settings;
  final NativeBridge bridge;
  final DateTime Function() _clock;

  final _subs = <StreamSubscription<void>>[];
  Timer? _debounce;
  Timer? _ticker;
  Future<void> _syncing = Future.value();

  DateTime get now => _clock();
  Formatters get format => Formatters(settings.strings);

  Future<void> start() async {
    store.addListener(_scheduleSync);
    settings.addListener(_onSettingsChanged);
    _subs.add(bridge.changes.listen((_) => sync()));
    // Re-check every 30 s so "due" state and the list stay fresh while open.
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      notifyListeners();
      sync();
    });
    await _pushLabels();
    await sync();
  }

  void _scheduleSync() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), sync);
  }

  void _onSettingsChanged() {
    _pushLabels();
    _scheduleSync();
  }

  /// Applies pending notification-button presses, then brings alarms,
  /// notifications and the widget in line with the reminder list.
  Future<void> sync() => _syncing = _syncing.then((_) => _sync()).catchError((Object e) {
        debugPrint('Sync failed: $e');
      });

  Future<void> _sync() async {
    await _applyNativeEvents();
    final t = now;
    // Repeats whose end date has passed move to Done.
    await store.upsertAll([
      for (final r in store.all)
        if (r.hasEnded(t)) r.copyWith(completedAt: t),
    ]);
    final reminders = store.all;

    // 1. Must-handle notifications: show what is due, remove what is not.
    final shown = await bridge.dueIds();
    final due = reminders.where((r) => r.isDue(t)).toList();
    for (final r in due) {
      await _showDue(r, t);
    }
    final dueIds = due.map((r) => r.id).toSet();
    for (final id in shown.difference(dueIds)) {
      final r = store.byId(id);
      await bridge.dismiss(id, r?.notificationId ?? 0);
    }

    // 2. Alarms for upcoming times and heads-ups.
    final plan = AlarmPlan(format).build(reminders, t);
    await bridge.scheduleAlarms([for (final a in plan) a.toNative()]);

    // 3. Widget + whether a reboot should prompt to resume place tracking.
    await bridge.updateWidget(_widgetData(reminders, t));
    await bridge.setHasPlaceReminders(store.hasWatchedPlaces);
  }

  Future<void> _applyNativeEvents() async {
    final events = await bridge.takeEvents();
    if (events.isEmpty) return;
    final t = now;
    final changed = <String, Reminder>{};
    for (final e in events) {
      final r = changed[e.reminderId] ?? store.byId(e.reminderId);
      if (r == null) continue;
      switch (e.action) {
        case 'done':
          // Done was for the arrival, but leaving has gone off since.
          if (r.isPlace && r.firedAt != null && e.occurrence != null &&
              r.firedAt!.millisecondsSinceEpoch > e.occurrence!.millisecondsSinceEpoch) {
            continue;
          }
          changed[r.id] = r.markDone(t, occurrence: r.isTime ? e.occurrence : null);
        case 'snooze':
          if (e.extra != null) changed[r.id] = r.copyWith(snoozedUntil: e.extra);
        case 'fired':
          changed[r.id] = r.copyWith(lastTriggeredAt: e.occurrence ?? t);
      }
    }
    await store.upsertAll(changed.values);
  }

  Future<void> _showDue(Reminder r, DateTime t) {
    final s = settings.strings;
    final occurrence = r.isPlace ? r.firedAt! : (r.dueOccurrence(t) ?? t);
    var body = AlarmPlan(format).dueBody(r);
    if (r.isPlace) {
      final place = r.category != null && r.matchedPlace.isNotEmpty ? r.matchedPlace : _placeName(r);
      final what = r.firedOn == TriggerType.arrive ? s.arrivedAt(place) : s.leftPlace(place);
      body = '$what\n$body';
    }
    return bridge.showDue(
      reminderId: r.id,
      notificationId: r.notificationId,
      title: r.title,
      body: body,
      occurrence: occurrence,
      allowSnooze: r.isTime,
    );
  }

  String _placeName(Reminder r) {
    final s = settings.strings;
    if (r.category != null) return s.anyOf(r.category!);
    return r.placeName.isNotEmpty ? r.placeName : s.yourPlace;
  }

  Map<String, Object> _widgetData(List<Reminder> reminders, DateTime t) {
    final s = settings.strings;
    final f = format;
    final due = reminders.where((r) => r.isDue(t));
    final upcoming = reminders
        .where((r) => !r.isDue(t) && r.nextFire(t) != null)
        .toList()
      ..sort((a, b) => a.nextFire(t)!.compareTo(b.nextFire(t)!));
    final places = reminders.where((r) => !r.isDue(t) && store.watchedPlaces.contains(r));
    // Short key fact shown on the right of a widget row and set huge on the
    // "Now" widget: a time today, else the weekday.
    String when(DateTime d) => d.year == t.year && d.month == t.month && d.day == t.day ? f.time(d) : f.weekdayInitials()[d.weekday - 1];
    final items = <Map<String, String>>[
      for (final (i, r) in due.indexed)
        {
          'rid': r.id,
          // Only the most urgent row is peach; other due rows keep their
          // kind's colour, so the widget stays colour-coded as designed.
          'tone': i == 0 ? 'now' : (r.isTime ? 'time' : 'place'),
          'title': r.title,
          'sub': s.dueNow,
          'fact': r.isTime ? f.time(r.dueOccurrence(t) ?? r.dueAt!) : '',
          'caption': r.isTime ? s.dueNow : _placeName(r),
        },
      for (final r in upcoming)
        {
          'rid': r.id,
          'tone': 'time',
          'title': r.title,
          'sub': f.dateTime(r.nextFire(t)!, now: t),
          'fact': when(r.nextFire(t)!),
          'caption': f.dayLabel(r.nextFire(t)!, now: t),
        },
      for (final r in places)
        {
          'rid': r.id,
          'tone': 'place',
          'title': r.title,
          'sub': '${s.triggerName(r.shownTrigger)}: ${_placeName(r)}',
          'fact': '',
          'caption': _placeName(r),
        },
    ];
    return {
      'header': s.upNext,
      'empty': s.widgetNothing,
      'nowLabel': s.sectionDue,
      'nextLabel': s.upNext,
      'items': items.take(3).toList(),
    };
  }

  Future<void> _pushLabels() {
    final s = settings.strings;
    return bridge.setLabels({
      'done': s.done,
      'snooze': s.snooze,
      'channelDue': s.channelDue,
      'channelPre': s.channelPre,
      'resumeTitle': s.resumeTitle,
      'resumeBody': s.resumeBody,
      'snoozeMinutes': settings.snoozeMinutes,
    });
  }

  // ------------------------------------------------------------ actions

  Future<void> save(Reminder r) async {
    // Editing resets any "went off" state so it is evaluated afresh.
    await store.upsert(r);
  }

  Future<void> markDone(Reminder r) async {
    await bridge.dismiss(r.id, r.notificationId);
    await store.upsert(r.markDone(now));
  }

  Future<void> snooze(Reminder r) async {
    await bridge.dismiss(r.id, r.notificationId);
    await store.upsert(r.copyWith(
      snoozedUntil: now.add(Duration(minutes: settings.snoozeMinutes)),
    ));
  }

  Future<void> setEnabled(Reminder r, bool enabled) =>
      store.upsert(r.copyWith(enabled: enabled, clearFiredAt: !enabled, clearSnooze: !enabled));

  /// Brings a finished reminder back. Time reminders resume from now.
  Future<void> restore(Reminder r) {
    var restored = r.copyWith(clearCompleted: true, clearFiredAt: true, clearSnooze: true, enabled: true);
    // Both ways: start over with the arrival.
    if (r.trigger == TriggerType.both) restored = restored.copyWith(clearLastTriggered: true);
    if (r.isTime && r.recurrence == Recurrence.none) {
      restored = restored.copyWith(clearDoneUntil: true);
    }
    // Its end date has passed, which would finish it again at once.
    if (restored.hasEnded(now)) restored = restored.copyWith(clearRepeatUntil: true);
    return store.upsert(restored);
  }

  Future<void> delete(Reminder r) async {
    await bridge.dismiss(r.id, r.notificationId);
    await store.remove(r.id);
  }

  Future<void> clearCompleted() => store.removeWhere((r) => r.isCompleted);

  /// Called by the location monitor when a place reminder goes off.
  Future<void> placesTriggered(List<Reminder> fired) async {
    final t = now;
    await store.upsertAll([
      for (final r in fired) (store.byId(r.id) ?? r).copyWith(
          firedAt: t,
          lastTriggeredAt: t,
          matchedPlace: r.matchedPlace,
          lastArrivedAt: r.lastArrivedAt,
          lastLeftAt: r.lastLeftAt,
        ),
    ]);
    await sync();
  }

  @override
  void dispose() {
    store.removeListener(_scheduleSync);
    settings.removeListener(_onSettingsChanged);
    for (final s in _subs) {
      s.cancel();
    }
    _debounce?.cancel();
    _ticker?.cancel();
    super.dispose();
  }
}
