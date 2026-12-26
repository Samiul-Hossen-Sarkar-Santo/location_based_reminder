import 'package:latlong2/latlong.dart';

import '../../reminders/domain/reminder_timing.dart';
import '../../reminders/model/reminder.dart';

/// Per-reminder memory between location updates.
class _FenceState {
  _FenceState(this.inside, this.pending, this.updated);

  bool inside;

  /// The trigger happened outside the reminder's active hours; fire when
  /// they start if it still applies.
  bool pending;
  DateTime updated;

  Map<String, Object> toJson() => {
        'i': inside,
        'p': pending,
        'u': updated.millisecondsSinceEpoch,
      };

  static _FenceState? fromJson(Object? j) {
    if (j is! Map) return null;
    return _FenceState(
      j['i'] == true,
      j['p'] == true,
      DateTime.fromMillisecondsSinceEpoch((j['u'] as num?)?.toInt() ?? 0),
    );
  }
}

/// Decides which place reminders go off for a new position.
///
/// It fires on the transition (arrive = outside → inside, leave = inside →
/// outside), not on every update, uses a small GPS-accuracy margin so jitter
/// at the edge does not re-fire, and respects active hours.
class GeofenceEvaluator {
  GeofenceEvaluator({Map<String, Object?>? saved}) {
    saved?.forEach((id, j) {
      final s = _FenceState.fromJson(j);
      if (s != null) _state[id] = s;
    });
  }

  static const _distance = Distance();

  /// Saved state older than this is ignored (you may have moved meanwhile).
  static const maxStateAge = Duration(hours: 12);

  final Map<String, _FenceState> _state = {};

  static double distanceMeters(Reminder r, double lat, double lng) =>
      _distance.as(LengthUnit.Meter, LatLng(r.latitude!, r.longitude!), LatLng(lat, lng));

  /// Forget a reminder (deleted or edited).
  void reset([String? id]) {
    if (id == null) {
      _state.clear();
    } else {
      _state.remove(id);
    }
  }

  void retainOnly(Set<String> ids) => _state.removeWhere((id, _) => !ids.contains(id));

  Map<String, Object> toJson() => _state.map((k, v) => MapEntry(k, v.toJson()));

  /// "At most once a day" and it already went off today, or its last day
  /// has passed.
  static bool _quietToday(Reminder r, DateTime now) {
    if (!r.repeat) return false;
    if (r.isPastRepeatEnd(now)) return true;
    final last = r.lastTriggeredAt;
    return r.oncePerDay && last != null && last.year == now.year && last.month == now.month && last.day == now.day;
  }

  /// Returns the reminders that should go off now.
  List<Reminder> evaluate(
    Iterable<Reminder> reminders,
    double lat,
    double lng, {
    required DateTime now,
    double accuracyMeters = 0,
  }) {
    final fired = <Reminder>[];
    for (final r in reminders) {
      if (!r.hasPlace || !r.enabled || r.isCompleted || r.firedAt != null) continue;

      final d = distanceMeters(r, lat, lng);
      final buffer = accuracyMeters.clamp(0, 50) / 2;
      var prev = _state[r.id];
      if (prev != null && now.difference(prev.updated) > maxStateAge) prev = null;

      final bool inside;
      if (prev?.inside == true) {
        inside = d <= r.radiusMeters + buffer;
      } else {
        inside = d <= r.radiusMeters - buffer || d <= r.radiusMeters * 0.5;
      }

      final arrive = r.trigger == TriggerType.arrive;
      // First fix: only "arrive" can fire (you may already be there); "leave"
      // needs to see you inside first.
      final transition = prev == null
          ? arrive && inside
          : arrive
              ? !prev.inside && inside
              : prev.inside && !inside;
      final stillApplies = arrive ? inside : !inside;

      var pending = (prev?.pending ?? false) && stillApplies;
      final open = r.window?.contains(now) ?? true;
      if (_quietToday(r, now)) {
        pending = false;
      } else if ((transition || pending) && open) {
        fired.add(r);
        pending = false;
      } else if (transition && !open) {
        pending = true;
      }
      _state[r.id] = _FenceState(inside, pending, now);
    }
    return fired;
  }
}
