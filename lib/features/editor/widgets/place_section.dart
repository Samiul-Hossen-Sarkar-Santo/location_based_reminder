import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../../app/app_scope.dart';
import '../../../app/theme.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/widgets/pill_segmented.dart';
import '../../../core/widgets/section_card.dart';
import '../../location/ui/map_picker.dart';
import '../../location/ui/place_search_field.dart';
import '../../reminders/model/reminder.dart';
import 'repeat_conditions.dart';
import 'category_picker.dart';
import 'time_window_editor.dart';

/// Where and when for a place reminder: search, map, radius, arrive/leave,
/// "every time" and active hours.
class PlaceSection extends StatelessWidget {
  const PlaceSection({
    super.key,
    required this.mapController,
    required this.point,
    required this.category,
    required this.onCategoryChanged,
    required this.placeName,
    required this.radius,
    required this.trigger,
    required this.repeat,
    required this.oncePerDay,
    required this.repeatUntil,
    required this.window,
    required this.locating,
    required this.onPointChanged,
    required this.onPlaceNamed,
    required this.onRadiusChanged,
    required this.onTriggerChanged,
    required this.onRepeatChanged,
    required this.onOncePerDayChanged,
    required this.onRepeatUntilChanged,
    required this.onWindowChanged,
    required this.onUseMyLocation,
    required this.onMapReady,
  });

  final MapPickerController mapController;
  final LatLng? point;

  /// Null = one fixed place, picked on the map.
  final PlaceCategory? category;
  final ValueChanged<PlaceCategory?> onCategoryChanged;
  final TextEditingController placeName;
  final double radius;
  final TriggerType trigger;
  final bool repeat;
  final bool oncePerDay;
  final DateTime? repeatUntil;
  final TimeWindow? window;
  final bool locating;
  final ValueChanged<LatLng> onPointChanged;
  final void Function(LatLng point, String name) onPlaceNamed;
  final ValueChanged<double> onRadiusChanged;
  final ValueChanged<TriggerType> onTriggerChanged;
  final ValueChanged<bool> onRepeatChanged;
  final ValueChanged<bool> onOncePerDayChanged;
  final ValueChanged<DateTime?> onRepeatUntilChanged;
  final ValueChanged<TimeWindow?> onWindowChanged;
  final VoidCallback onUseMyLocation;
  final VoidCallback onMapReady;

  /// Tapping a side adds or removes it; one always stays chosen.
  TriggerType _toggled(TriggerType side) {
    if (trigger == side) return side;
    if (trigger != TriggerType.both) return TriggerType.both;
    return side == TriggerType.arrive ? TriggerType.leave : TriggerType.arrive;
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final tone = TonalColors.of(context).place;
    final pos = app.monitor.lastPosition;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          children: [
            PillSegmented<bool>(
              options: {false: s.onePlace, true: s.anyPlace},
              value: category != null,
              onChanged: (any) => onCategoryChanged(any ? PlaceCategory.grocery : null),
            ),
            const SizedBox(height: 12),
            if (category != null)
              CategoryPicker(value: category!, onChanged: onCategoryChanged)
            else ...[
              PlaceSearchField(
                nearLat: point?.latitude ?? pos?.latitude,
                nearLng: point?.longitude ?? pos?.longitude,
                onSelected: (r) => onPlaceNamed(LatLng(r.latitude, r.longitude), r.name),
              ),
              const SizedBox(height: 12),
              MapPicker(
                controller: mapController,
                point: point,
                radiusMeters: radius,
                onTap: onPointChanged,
                onReady: onMapReady,
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(child: Text(s.tapMapHint, style: TextStyle(color: scheme.onSurfaceVariant))),
                  TextButton.icon(
                    onPressed: locating ? null : onUseMyLocation,
                    icon: locating
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.my_location),
                    label: Text(s.useMyLocation),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: placeName,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: s.placeName, prefixIcon: const Icon(Icons.label_outline)),
              ),
            ],
            const SizedBox(height: 16),
            // "Radius" with the value set big, as in the design.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(child: Text(s.radiusLabel, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
                  Text(
                    s.meters(radius.round()),
                    style: TextStyle(
                      fontFamily: kDisplayFont,
                      fontFamilyFallback: kFontFallback,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: tone.accent,
                    ),
                  ),
                ],
              ),
            ),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: tone.accent,
                inactiveTrackColor: scheme.surfaceContainerHigh,
                thumbColor: tone.accent,
                overlayColor: tone.accent.withValues(alpha: 0.12),
                trackHeight: 8,
              ),
              child: Slider(
                value: radius,
                min: 50,
                max: 1000,
                divisions: 19,
                label: s.radius(radius.round()),
                onChanged: onRadiusChanged,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SectionCard(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          children: [
            Row(
              children: [
                for (final t in const [TriggerType.arrive, TriggerType.leave]) ...[
                  if (t != TriggerType.arrive) const SizedBox(width: 6),
                  Expanded(
                    child: _TriggerOption(
                      label: t == TriggerType.arrive ? s.whenArrive : s.whenLeave,
                      selected: trigger == t || trigger == TriggerType.both,
                      tone: tone,
                      onTap: () => onTriggerChanged(_toggled(t)),
                    ),
                  ),
                ],
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
              child: Text(s.arriveLeaveHint, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
            ),
            const SizedBox(height: 4),
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
              title: Text(s.keepAfterDone),
              subtitle: Text(s.keepAfterDoneHint),
              value: repeat,
              onChanged: onRepeatChanged,
            ),
            if (repeat) ...[
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                title: Text(s.oncePerDay),
                value: oncePerDay,
                onChanged: onOncePerDayChanged,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: RepeatEndTile(value: repeatUntil, earliest: DateTime.now(), onChanged: onRepeatUntilChanged),
              ),
            ],
            TimeWindowEditor(value: window, onChanged: onWindowChanged),
          ],
        ),
      ],
    );
  }
}

/// One half of the "When I arrive / When I leave" pair: a pill that fills
/// with the place colour when chosen. Either or both can be on.
class _TriggerOption extends StatelessWidget {
  const _TriggerOption({required this.label, required this.selected, required this.tone, required this.onTap});

  final String label;
  final bool selected;
  final KindTone tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final field = Theme.of(context).inputDecorationTheme.fillColor ?? scheme.surfaceContainerHigh;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? tone.container : field,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 48,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? tone.onContainer : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
