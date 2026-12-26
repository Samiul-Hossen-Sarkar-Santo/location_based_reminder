import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gm;
import 'package:latlong2/latlong.dart';

import '../../location/ui/map_picker.dart';
import '../../reminders/model/reminder.dart';
import '../../reminders/ui/reminder_text.dart';
import '../domain/map_places.dart';

/// The reminders' circles, shared by the full map and the one on Home.
Set<gm.Circle> reminderCircles(List<Reminder> places, {String? selectedId}) => {
      for (final r in places)
        gm.Circle(
          circleId: gm.CircleId(r.id),
          center: gm.LatLng(r.latitude!, r.longitude!),
          radius: r.radiusMeters,
          fillColor: MapPicker.ringColor.withValues(alpha: r.enabled ? 0.16 : 0.06),
          strokeColor: MapPicker.ringColor.withValues(alpha: r.enabled ? 1 : 0.4),
          strokeWidth: r.id == selectedId ? 4 : 2,
        ),
    };

/// The reminders' pins: red, yellow when due, faded when paused.
Set<gm.Marker> reminderMarkers(
  List<Reminder> places, {
  required ReminderText text,
  required ValueChanged<Reminder> onTap,
  required ValueChanged<Reminder> onOpen,
  String? selectedId,
}) =>
    {
      for (final r in places)
        gm.Marker(
          markerId: gm.MarkerId(r.id),
          position: gm.LatLng(r.latitude!, r.longitude!),
          alpha: r.enabled ? 1 : 0.5,
          zIndexInt: r.id == selectedId ? 1 : 0,
          icon: gm.BitmapDescriptor.defaultMarkerWithHue(
            r.firedAt != null ? gm.BitmapDescriptor.hueYellow : gm.BitmapDescriptor.hueRed,
          ),
          infoWindow: gm.InfoWindow(title: r.title, snippet: text.trigger(r), onTap: () => onOpen(r)),
          onTap: () => onTap(r),
        ),
    };

Future<void> moveCamera(gm.GoogleMapController? map, gm.CameraUpdate update) async {
  try {
    await map?.animateCamera(update);
  } catch (e) {
    // The map can refuse to move before it has a size; not worth a message.
    debugPrint('Map camera: $e');
  }
}

/// Moves the camera so every place is in view.
Future<void> showAllPlaces(gm.GoogleMapController? map, List<Reminder> places, {double padding = 56}) async {
  if (places.isEmpty) return;
  final b = boundsOf(places.map((r) => LatLng(r.latitude!, r.longitude!)));
  final sw = gm.LatLng(b.southWest.latitude, b.southWest.longitude);
  final ne = gm.LatLng(b.northEast.latitude, b.northEast.longitude);
  // One spot (or almost): a box around it would zoom in far too much.
  final tiny = ne.latitude - sw.latitude < 0.004 && ne.longitude - sw.longitude < 0.004;
  await moveCamera(
    map,
    tiny
        ? gm.CameraUpdate.newLatLngZoom(
            gm.LatLng((sw.latitude + ne.latitude) / 2, (sw.longitude + ne.longitude) / 2),
            15,
          )
        : gm.CameraUpdate.newLatLngBounds(gm.LatLngBounds(southwest: sw, northeast: ne), padding),
  );
}
