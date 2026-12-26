import 'package:latlong2/latlong.dart';

import '../../location/domain/geofence_evaluator.dart';
import '../../reminders/model/reminder.dart';

/// How to travel, for directions. [param] is Google Maps' name for it.
enum TravelMode {
  driving('driving'),
  walking('walking'),
  transit('transit'),
  cycling('bicycling');

  const TravelMode(this.param);
  final String param;
}

/// The reminders that belong on the map: unfinished ones with a fixed place.
/// Nearest first when [here] is known, otherwise by title.
List<Reminder> mapReminders(Iterable<Reminder> all, {LatLng? here}) {
  final out = all.where((r) => r.isPlace && r.hasPlace && !r.isCompleted).toList();
  int byTitle(Reminder a, Reminder b) => a.title.toLowerCase().compareTo(b.title.toLowerCase());
  if (here == null) return out..sort(byTitle);
  final away = {
    for (final r in out) r.id: GeofenceEvaluator.distanceMeters(r, here.latitude, here.longitude),
  };
  return out
    ..sort((a, b) {
      final d = away[a.id]!.compareTo(away[b.id]!);
      return d != 0 ? d : byTitle(a, b);
    });
}

/// Smallest box around [points] (which must not be empty).
({LatLng southWest, LatLng northEast}) boundsOf(Iterable<LatLng> points) {
  var south = 90.0, west = 180.0, north = -90.0, east = -180.0;
  for (final p in points) {
    if (p.latitude < south) south = p.latitude;
    if (p.latitude > north) north = p.latitude;
    if (p.longitude < west) west = p.longitude;
    if (p.longitude > east) east = p.longitude;
  }
  return (southWest: LatLng(south, west), northEast: LatLng(north, east));
}

/// A Google Maps directions link. Without [from], Maps starts from wherever
/// the phone is. It is a plain link, so it needs no key and costs nothing.
Uri directionsUrl({LatLng? from, required LatLng to, TravelMode mode = TravelMode.driving}) {
  String at(LatLng p) => '${p.latitude},${p.longitude}';
  return Uri.https('www.google.com', '/maps/dir/', {
    'api': '1',
    if (from != null) 'origin': at(from),
    'destination': at(to),
    'travelmode': mode.param,
  });
}
