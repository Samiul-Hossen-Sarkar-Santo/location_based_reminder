import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/place_category.dart';
import 'place_search.dart';

/// What one lookup found, and the area it speaks for.
class _Area {
  _Area({required this.center, required this.coverage, required this.at, required this.places});

  final LatLng center;

  /// Every place of the kind within this many metres of [center] is known.
  final double coverage;
  final DateTime at;
  final List<NearbyPlace> places;

  Map<String, Object> toJson() => {
        'a': center.latitude,
        'o': center.longitude,
        'c': coverage,
        't': at.millisecondsSinceEpoch,
        'p': [for (final p in places) p.toJson()],
      };

  factory _Area.fromJson(Map<String, dynamic> j) => _Area(
        center: LatLng((j['a'] as num).toDouble(), (j['o'] as num).toDouble()),
        coverage: (j['c'] as num).toDouble(),
        at: DateTime.fromMillisecondsSinceEpoch((j['t'] as num).toInt()),
        places: [
          for (final p in j['p'] as List) NearbyPlace.fromJson((p as Map).cast<String, dynamic>()),
        ],
      );
}

/// Knows the groceries, pharmacies… around the user, for reminders that
/// wait for any place of a kind.
///
/// Every lookup is a billed Google request, so results are kept on the phone
/// and reused until the user nears the edge of the area they cover. Lookups
/// are also spaced out and capped per day. Between lookups everything works
/// offline.
class NearbyPlaces {
  NearbyPlaces({required this.search, required this.prefs, DateTime Function()? clock})
      : _clock = clock ?? DateTime.now {
    _load();
  }

  static const _areasKey = 'nearby_places_v1';
  static const _countKey = 'nearby_places_count_v1';

  static const searchRadius = 3000.0;

  /// Shops open and close; look again after this long even without moving.
  static const maxAge = Duration(days: 7);
  static const minGap = Duration(minutes: 2);

  /// After Google refuses (key, quota), retrying soon is pointless.
  static const rejectedGap = Duration(hours: 1);
  static const maxPerDay = 60;

  static const _distance = Distance();

  final PlaceSearch search;
  final SharedPreferences prefs;
  final DateTime Function() _clock;

  final _areas = <PlaceCategory, _Area>{};
  final _notBefore = <PlaceCategory, DateTime>{};
  bool _busy = false;

  /// Known places per kind. A kind that was never looked up is missing.
  Map<PlaceCategory, List<NearbyPlace>> get known => {
        for (final e in _areas.entries) e.key: e.value.places,
      };

  void _load() {
    final raw = prefs.getString(_areasKey);
    if (raw == null) return;
    try {
      final byName = PlaceCategory.values.asNameMap();
      (jsonDecode(raw) as Map<String, dynamic>).forEach((name, j) {
        final kind = byName[name];
        if (kind != null) _areas[kind] = _Area.fromJson((j as Map).cast<String, dynamic>());
      });
    } catch (e) {
      debugPrint('Could not read saved nearby places: $e');
      _areas.clear();
    }
  }

  Future<void> _save() => prefs.setString(
        _areasKey,
        jsonEncode({for (final e in _areas.entries) e.key.name: e.value.toJson()}),
      );

  bool _needsLookup(PlaceCategory kind, LatLng here, DateTime now) {
    final a = _areas[kind];
    if (a == null || now.difference(a.at) > maxAge) return true;
    // Look again halfway to the edge, so there is time before running out.
    return _distance.as(LengthUnit.Meter, a.center, here) > a.coverage / 2;
  }

  /// Counts one request against today's allowance; false when it is used up.
  bool _takeOne(DateTime now) {
    final today = '${now.year}-${now.month}-${now.day}';
    final saved = prefs.getStringList(_countKey);
    final used = saved != null && saved.length == 2 && saved[0] == today ? int.tryParse(saved[1]) ?? 0 : 0;
    if (used >= maxPerDay) return false;
    prefs.setStringList(_countKey, [today, '${used + 1}']);
    return true;
  }

  /// Looks up any of [kinds] not known around this position. True if
  /// something new was learned. Never throws.
  Future<bool> refresh(Set<PlaceCategory> kinds, double lat, double lng, {String language = 'en'}) async {
    if (_busy) return false;
    _busy = true;
    var learned = false;
    try {
      final here = LatLng(lat, lng);
      for (final kind in kinds) {
        final now = _clock();
        if (!_needsLookup(kind, here, now)) continue;
        if (_notBefore[kind]?.isAfter(now) ?? false) continue;
        if (!_takeOne(now)) break;
        _notBefore[kind] = now.add(minGap);
        try {
          final found = await search.nearby(kind.types, lat, lng, radius: searchRadius, language: language);
          // A full page means there are more: only as far as the farthest
          // one is the list complete.
          final full = found.length >= PlaceSearch.nearbyLimit;
          final farthest = found.fold(0.0, (m, p) {
            final d = _distance.as(LengthUnit.Meter, here, LatLng(p.latitude, p.longitude)).toDouble();
            return d > m ? d : m;
          });
          _areas[kind] = _Area(center: here, coverage: full ? farthest : searchRadius, at: now, places: found);
          learned = true;
        } catch (e) {
          debugPrint('Nearby lookup failed: $e');
          if (e is PlaceSearchRejected) _notBefore[kind] = now.add(rejectedGap);
        }
      }
      if (learned) await _save();
    } finally {
      _busy = false;
    }
    return learned;
  }
}
