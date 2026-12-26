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

  /// The [places] entry closest to a position, and how far it is.
  static (NearbyPlace, double)? nearest(List<NearbyPlace>? places, double lat, double lng) {
    (NearbyPlace, double)? best;
    for (final p in places ?? const <NearbyPlace>[]) {
      final d = _distance.as(LengthUnit.Meter, LatLng(p.latitude, p.longitude), LatLng(lat, lng)).toDouble();
      if (best == null || d < best.$2) best = (p, d);
    }
    return best;
  }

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
  static bool _quietToday(Reminder r, DateTime now, {required bool arrive}) {
    if (!r.repeat) return false;
    if (r.isPastRepeatEnd(now)) return true;
    // Arriving and leaving each get their own once a day.
    final last = r.trigger != TriggerType.both ? r.lastTriggeredAt : (arrive ? r.lastArrivedAt : r.lastLeftAt);
    return r.oncePerDay && last != null && last.year == now.year && last.month == now.month && last.day == now.day;
  }

  /// Returns the reminders that should go off now. [nearby] holds the known
  /// places for reminders that wait for a kind of place; one whose kind has
  /// not been looked up yet is left alone.
  List<Reminder> evaluate(
    Iterable<Reminder> reminders,
    double lat,
    double lng, {
    required DateTime now,
    double accuracyMeters = 0,
    Map<PlaceCategory, List<NearbyPlace>> nearby = const {},
  }) {
    final fired = <Reminder>[];
    for (final r in reminders) {
      if (!r.isWatchable || !r.enabled || r.isCompleted || !r.canGoOff) continue;

      final kind = r.category;
      if (kind != null && !nearby.containsKey(kind)) continue;
      final closest = kind == null ? null : nearest(nearby[kind], lat, lng);
      final d = kind == null ? distanceMeters(r, lat, lng) : closest?.$2 ?? double.infinity;
      final buffer = accuracyMeters.clamp(0, 50) / 2;
      var prev = _state[r.id];
      final place = closest?.$1.name ?? '';
      if (prev != null && now.difference(prev.updated) > maxStateAge) prev = null;

      final bool inside;
      if (prev?.inside == true) {
        inside = d <= r.radiusMeters + buffer;
      } else {
        inside = d <= r.radiusMeters - buffer || d <= r.radiusMeters * 0.5;
      }

      final both = r.trigger == TriggerType.both;
      // With both, being inside can only mean you arrived, and outside that
      // you left. Once a one-time arrival has gone off, only leaving counts.
      final arrive = both ? inside && !r.onlyLeaveLeft : r.trigger == TriggerType.arrive;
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
      if (_quietToday(r, now, arrive: arrive)) {
        pending = false;
      } else if ((transition || pending) && open) {
        // Name the place you reached; when leaving, the closest is a guess.
        var hit = kind == null ? r : r.copyWith(matchedPlace: arrive ? place : '');
        if (both) hit = arrive ? hit.copyWith(lastArrivedAt: now) : hit.copyWith(lastLeftAt: now);
        fired.add(hit);
        pending = false;
      } else if (transition && !open) {
        pending = true;
      }
      _state[r.id] = _FenceState(inside, pending, now);
    }
    return fired;
  }
}
