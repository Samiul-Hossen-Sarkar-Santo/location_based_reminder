import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gm;
import 'package:latlong2/latlong.dart';

import '../../../app/app_scope.dart';
import '../../../app/theme.dart';
import '../../../core/l10n/strings.dart';
import '../../location/data/location_monitor.dart';
import '../../location/domain/geofence_evaluator.dart';
import '../../location/ui/map_picker.dart';
import '../../reminders/model/reminder.dart';
import '../../reminders/ui/reminder_text.dart';
import '../../reminders/ui/widgets/reminder_sheet.dart';
import '../../reminders/ui/widgets/straight_line_note.dart';
import '../domain/map_places.dart';
import 'directions_sheet.dart';
import 'reminder_layers.dart';

/// Every place reminder on one map, with the same reminders in a list
/// below. Everything the pins do can also be done from the list, so the
/// screen works with TalkBack and without precise tapping.
class RemindersMapScreen extends StatefulWidget {
  const RemindersMapScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const RemindersMapScreen()));

  @override
  State<RemindersMapScreen> createState() => _RemindersMapScreenState();
}

class _RemindersMapScreenState extends State<RemindersMapScreen> {
  gm.GoogleMapController? _map;
  final _tileKeys = <String, GlobalKey>{};
  String? _selectedId;
  bool _satellite = false;
  bool _locating = false;

  /// Location permission is known to be granted, so the blue dot is allowed.
  bool _canShowMe = false;

  @override
  void dispose() {
    _map?.dispose();
    super.dispose();
  }

  Future<void> _camera(gm.CameraUpdate update) => moveCamera(_map, update);

  Future<void> _showAll(List<Reminder> places) => showAllPlaces(_map, places);

  Future<void> _goToMe() async {
    final monitor = AppScope.read(context).monitor;
    final messenger = ScaffoldMessenger.of(context);
    final unavailable = S.of(context).myLocationUnavailable;
    setState(() => _locating = true);
    final pos = await monitor.currentPosition();
    if (!mounted) return;
    setState(() {
      _locating = false;
      if (pos != null) _canShowMe = true;
    });
    if (pos == null) {
      messenger.showSnackBar(SnackBar(content: Text(unavailable)));
      return;
    }
    await _camera(gm.CameraUpdate.newLatLngZoom(gm.LatLng(pos.latitude, pos.longitude), 15));
  }

  /// Selected in the list: bring its pin into view.
  void _selectFromList(Reminder r) {
    setState(() => _selectedId = r.id);
    _camera(gm.CameraUpdate.newLatLngZoom(gm.LatLng(r.latitude!, r.longitude!), 16));
  }

  /// Selected on the map: bring its row into view.
  void _selectFromMap(Reminder r) {
    setState(() => _selectedId = r.id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _tileKeys[r.id]?.currentContext;
      if (row == null || !row.mounted) return;
      final still = MediaQuery.disableAnimationsOf(row);
      Scrollable.ensureVisible(row, duration: still ? Duration.zero : const Duration(milliseconds: 250));
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.mapTitle)),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([app.store, app.engine, app.monitor]),
          builder: (context, _) {
            final pos = app.monitor.lastPosition;
            final here = pos == null ? null : LatLng(pos.latitude, pos.longitude);
            final places = mapReminders(app.store.all, here: here);
            if (places.isEmpty) return const _NoPlaces();
            _tileKeys.removeWhere((id, _) => !places.any((r) => r.id == id));
            final map = _mapArea(places);
            final list = _list(places, here);
            return OrientationBuilder(
              builder: (context, orientation) => orientation == Orientation.portrait
                  ? Column(children: [Expanded(flex: 3, child: map), Expanded(flex: 2, child: list)])
                  : Row(children: [Expanded(flex: 3, child: map), Expanded(flex: 2, child: list)]),
            );
          },
        ),
      ),
    );
  }

  Widget _mapArea(List<Reminder> places) {
    final app = AppScope.of(context);
    final s = S.of(context);
    final text = ReminderText(app.format);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final first = places.first;
    return Stack(
      children: [
        gm.GoogleMap(
          initialCameraPosition: gm.CameraPosition(target: gm.LatLng(first.latitude!, first.longitude!), zoom: 12),
          onMapCreated: (map) {
            _map = map;
            _showAll(places);
          },
          onTap: (_) => setState(() => _selectedId = null),
          mapType: _satellite ? gm.MapType.hybrid : gm.MapType.normal,
          style: dark && !_satellite ? MapPicker.darkStyle : null,
          myLocationEnabled: _canShowMe || app.monitor.status == MonitorStatus.running,
          myLocationButtonEnabled: false,
          zoomControlsEnabled: false,
          mapToolbarEnabled: false,
          circles: reminderCircles(places, selectedId: _selectedId),
          markers: reminderMarkers(
            places,
            text: text,
            selectedId: _selectedId,
            onTap: _selectFromMap,
            onOpen: (r) => showReminderSheet(context, r.id),
          ),
        ),
        PositionedDirectional(
          top: 12,
          end: 12,
          child: Column(
            children: [
              _MapButton(icon: Icons.zoom_out_map, label: s.mapShowAll, onPressed: () => _showAll(places)),
              _MapButton(
                icon: Icons.my_location,
                label: s.useMyLocation,
                busy: _locating,
                onPressed: _goToMe,
              ),
              _MapButton(
                icon: _satellite ? Icons.map_outlined : Icons.satellite_alt_outlined,
                label: _satellite ? s.mapPlain : s.mapSatellite,
                onPressed: () => setState(() => _satellite = !_satellite),
              ),
              _MapButton(icon: Icons.add, label: s.mapZoomIn, onPressed: () => _camera(gm.CameraUpdate.zoomIn())),
              _MapButton(icon: Icons.remove, label: s.mapZoomOut, onPressed: () => _camera(gm.CameraUpdate.zoomOut())),
            ],
          ),
        ),
      ],
    );
  }

  Widget _list(List<Reminder> places, LatLng? here) {
    final app = AppScope.of(context);
    final s = S.of(context);
    final text = ReminderText(app.format);
    final scheme = Theme.of(context).colorScheme;
    final tone = TonalColors.of(context).place;
    String details(Reminder r) => [
          text.trigger(r),
          if (here != null) app.format.distance(GeofenceEvaluator.distanceMeters(r, here.latitude, here.longitude)),
          if (r.firedAt != null) s.dueNow,
          if (!r.enabled) s.sectionPaused,
        ].join(' · ');

    // Not lazy: a tapped pin must find its row, and there are only a few.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      child: Column(
        children: [
          if (here != null) const StraightLineNote(),
          for (final r in places)
            Card(
              key: _tileKeys.putIfAbsent(r.id, GlobalKey.new),
              color: r.id == _selectedId ? tone.container : null,
              margin: const EdgeInsets.only(bottom: 8),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  ListTile(
                    selected: r.id == _selectedId,
                    selectedColor: tone.onContainer,
                    title: Text(r.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(details(r)),
                    onTap: () => _selectFromList(r),
                    trailing: IconButton(
                      tooltip: s.directionsToPlace(r.title),
                      icon: Icon(Icons.directions, color: r.enabled ? tone.accent : scheme.outline),
                      onPressed: () => showDirectionsSheet(context, to: r),
                    ),
                  ),
                  if (r.id == _selectedId)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                        child: TextButton(
                          onPressed: () => showReminderSheet(context, r.id),
                          child: Text(s.mapDetails),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _MapButton extends StatelessWidget {
  const _MapButton({required this.icon, required this.label, required this.onPressed, this.busy = false});

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: IconButton.filled(
        tooltip: label,
        style: IconButton.styleFrom(
          backgroundColor: scheme.surfaceContainerLowest,
          foregroundColor: scheme.onSurface,
          fixedSize: const Size(48, 48),
          elevation: 2,
        ),
        onPressed: busy ? null : onPressed,
        icon: busy
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : Icon(icon),
      ),
    );
  }
}

class _NoPlaces extends StatelessWidget {
  const _NoPlaces();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.map_outlined, size: 48, color: scheme.outline),
            const SizedBox(height: 16),
            Text(
              S.of(context).mapEmpty,
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
