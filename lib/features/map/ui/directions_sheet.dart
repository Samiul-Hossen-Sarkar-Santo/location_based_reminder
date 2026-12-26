import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../../app/app_scope.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/widgets/pill_segmented.dart';
import '../../location/domain/geofence_evaluator.dart';
import '../../reminders/model/reminder.dart';
import '../domain/map_places.dart';

/// Directions to [to], from where you are or from another reminder.
Future<void> showDirectionsSheet(BuildContext context, {required Reminder to}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => DirectionsSheet(to: to),
  );
}

class DirectionsSheet extends StatefulWidget {
  const DirectionsSheet({super.key, required this.to});

  final Reminder to;

  @override
  State<DirectionsSheet> createState() => _DirectionsSheetState();
}

class _DirectionsSheetState extends State<DirectionsSheet> {
  /// Null = the phone's own location.
  String? _fromId;
  late String _toId = widget.to.id;
  TravelMode _mode = TravelMode.driving;

  static LatLng _at(Reminder r) => LatLng(r.latitude!, r.longitude!);

  Future<void> _open(Reminder? from, Reminder to) async {
    final app = AppScope.read(context);
    final s = S.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final url = directionsUrl(from: from == null ? null : _at(from), to: _at(to), mode: _mode);
    final opened = await app.bridge.openMapsUrl(url);
    if (mounted) nav.pop();
    if (!opened) messenger.showSnackBar(SnackBar(content: Text(s.couldNotOpenMaps)));
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = S.of(context);
    final places = mapReminders(app.store.all);
    Reminder? find(String? id) => places.where((r) => r.id == id).firstOrNull;
    final from = find(_fromId);
    final to = find(_toId);
    final ready = to != null && from?.id != to.id;
    final apart = ready && from != null
        ? GeofenceEvaluator.distanceMeters(from, to.latitude!, to.longitude!)
        : null;

    final reminderItems = [
      for (final r in places)
        DropdownMenuItem<String?>(value: r.id, child: Text(r.title, overflow: TextOverflow.ellipsis)),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.directions, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    _End(
                      icon: Icons.trip_origin,
                      label: s.directionsFrom,
                      value: from?.id,
                      items: [
                        DropdownMenuItem<String?>(child: Text(s.useMyLocation, overflow: TextOverflow.ellipsis)),
                        ...reminderItems,
                      ],
                      onChanged: (v) => setState(() => _fromId = v),
                    ),
                    const SizedBox(height: 8),
                    _End(
                      icon: Icons.place_outlined,
                      label: s.directionsTo,
                      value: to?.id,
                      items: reminderItems,
                      onChanged: (v) => setState(() => _toId = v!),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: s.swapDirections,
                icon: const Icon(Icons.swap_vert),
                // "My location" can only be the start.
                onPressed: from == null || to == null
                    ? null
                    : () => setState(() {
                          _fromId = to.id;
                          _toId = from.id;
                        }),
              ),
            ],
          ),
          const SizedBox(height: 14),
          PillSegmented<TravelMode>(
            options: {
              TravelMode.driving: s.travelDrive,
              TravelMode.walking: s.travelWalk,
              TravelMode.transit: s.travelTransit,
              TravelMode.cycling: s.travelCycle,
            },
            value: _mode,
            onChanged: (m) => setState(() => _mode = m),
          ),
          if (apart != null) ...[
            const SizedBox(height: 12),
            Text(
              s.straightLine(app.format.compactDistance(apart)),
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: ready ? () => _open(from, to) : null,
            icon: const Icon(Icons.directions),
            label: Text(s.openInMaps),
          ),
        ],
      ),
    );
  }
}

/// One end of the trip.
class _End extends StatelessWidget {
  const _End({
    required this.icon,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final String? value;
  final List<DropdownMenuItem<String?>> items;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          value: value,
          isExpanded: true,
          isDense: true,
          borderRadius: BorderRadius.circular(16),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}
