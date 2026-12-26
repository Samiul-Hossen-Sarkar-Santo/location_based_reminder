import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gm;

import '../../../app/app_scope.dart';
import '../../../app/theme.dart';
import '../../../core/l10n/strings.dart';
import '../../location/data/location_monitor.dart';
import '../../location/ui/map_picker.dart';
import '../../reminders/model/reminder.dart';
import '../../reminders/ui/reminder_text.dart';
import '../../reminders/ui/widgets/reminder_sheet.dart';
import 'reminder_layers.dart';
import 'reminders_map_screen.dart';

/// The small map that stays put on Home's "All" list while the reminders
/// scroll above it. [places] must not be empty.
class HomeMapPanel extends StatefulWidget {
  const HomeMapPanel({super.key, required this.places});

  final List<Reminder> places;

  @override
  State<HomeMapPanel> createState() => _HomeMapPanelState();
}

class _HomeMapPanelState extends State<HomeMapPanel> {
  gm.GoogleMapController? _map;

  /// Which spots are shown, whatever their order.
  static Set<String> _spots(List<Reminder> places) => {for (final r in places) '${r.latitude},${r.longitude}'};

  @override
  void didUpdateWidget(HomeMapPanel old) {
    super.didUpdateWidget(old);
    final before = _spots(old.places), after = _spots(widget.places);
    if (before.length != after.length || !before.containsAll(after)) {
      showAllPlaces(_map, widget.places, padding: 40);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final first = widget.places.first;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(28)),
      // Drawn over the map, which would otherwise cover it.
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: Border.fromBorderSide(TonalColors.of(context).place.edge),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          gm.GoogleMap(
            initialCameraPosition: gm.CameraPosition(target: gm.LatLng(first.latitude!, first.longitude!), zoom: 12),
            onMapCreated: (map) {
              _map = map;
              showAllPlaces(map, widget.places, padding: 40);
            },
            style: dark ? MapPicker.darkStyle : null,
            myLocationEnabled: app.monitor.status == MonitorStatus.running,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
            compassEnabled: false,
            rotateGesturesEnabled: false,
            tiltGesturesEnabled: false,
            circles: reminderCircles(widget.places),
            markers: reminderMarkers(
              widget.places,
              text: ReminderText(app.format),
              onTap: (_) {}, // the pin's bubble names it; tapping that opens it
              onOpen: (r) => showReminderSheet(context, r.id),
            ),
          ),
          PositionedDirectional(
            top: 8,
            end: 8,
            child: IconButton.filled(
              tooltip: s.mapExpand,
              style: IconButton.styleFrom(
                backgroundColor: scheme.surfaceContainerLowest,
                foregroundColor: scheme.onSurface,
                fixedSize: const Size(48, 48),
                elevation: 2,
              ),
              icon: const Icon(Icons.open_in_full, size: 20),
              onPressed: () => RemindersMapScreen.open(context),
            ),
          ),
        ],
      ),
    );
  }
}
