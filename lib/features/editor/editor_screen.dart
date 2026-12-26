import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:uuid/uuid.dart';

import '../../app/app_scope.dart';
import '../../app/theme.dart';
import '../../core/l10n/strings.dart';
import '../location/domain/shared_place.dart';
import '../location/ui/map_picker.dart';
import '../reminders/domain/reminder_timing.dart';
import '../reminders/model/reminder.dart';
import '../reminders/ui/reminder_actions.dart';
import '../reminders/ui/widgets/reminder_sheet.dart';
import '../voice/domain/voice_parser.dart';
import '../voice/ui/voice_sheet.dart';
import 'widgets/place_section.dart';
import 'widgets/time_section.dart';

/// Create or edit a reminder. One screen for both kinds; a switch at the
/// top flips between "Time" and "Place".
class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key, this.existing, this.copyOf, this.kind, this.voice, this.sharedPlace});

  final Reminder? existing;

  /// Start a new reminder filled in like this one.
  final Reminder? copyOf;
  final ReminderKind? kind;
  final VoiceCommand? voice;
  final SharedPlace? sharedPlace;

  static Future<void> open(
    BuildContext context, {
    Reminder? existing,
    Reminder? copyOf,
    ReminderKind? kind,
    VoiceCommand? voice,
    SharedPlace? sharedPlace,
  }) {
    return Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => EditorScreen(existing: existing, copyOf: copyOf, kind: kind, voice: voice, sharedPlace: sharedPlace),
    ));
  }

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  final _formKey = GlobalKey<FormState>();
  final _mapController = MapPickerController();
  late final TextEditingController _title;
  late final TextEditingController _note;
  late final TextEditingController _placeName;

  late ReminderKind _kind;
  // time
  late DateTime _dueAt;
  late Recurrence _recurrence;
  late int _interval;
  late Set<int> _weekdays;
  TimeWindow? _hours; // hourly repeats
  DateTime? _repeatUntil; // both kinds
  late List<int> _headsUps;
  // place
  LatLng? _point;
  PlaceCategory? _category; // any of a kind, instead of _point
  late double _radius;
  late TriggerType _trigger;
  late bool _repeat;
  late bool _oncePerDay;
  TimeWindow? _window;

  bool _locating = false;
  bool _mapReady = false;

  bool get _isNew => widget.existing == null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing ?? widget.copyOf;
    final v = widget.voice;
    final shared = widget.sharedPlace;
    final settings = AppScope.read(context).settings;

    _kind = e?.kind ??
        widget.kind ??
        (shared != null ? ReminderKind.place : ReminderKind.time);
    _title = TextEditingController(text: e?.title ?? (v?.title.isNotEmpty == true ? v!.title : v?.heard ?? ''));
    _note = TextEditingController(text: e?.note ?? '');
    _placeName = TextEditingController(text: e?.placeName ?? shared?.name ?? '');

    _dueAt = e?.dueAt ?? v?.when ?? _defaultTime();
    _recurrence = e?.recurrence ?? Recurrence.none;
    // A copy of something already over would be due the moment it is saved.
    if (widget.copyOf != null && _recurrence == Recurrence.none && !_dueAt.isAfter(DateTime.now())) {
      _dueAt = _defaultTime();
    }
    _interval = e?.interval ?? 1;
    _weekdays = {...?e?.weekdays};
    _repeatUntil = e?.repeatUntil;
    _headsUps = [...(e?.preReminders ?? settings.defaultHeadsUps)];

    if (e?.hasPlace == true) _point = LatLng(e!.latitude!, e.longitude!);
    if (shared?.hasCoordinates == true) _point = LatLng(shared!.latitude!, shared.longitude!);
    if (shared == null) _category = e?.category;
    _radius = e?.radiusMeters ?? 150;
    _trigger = e?.trigger ?? TriggerType.arrive;
    _repeat = e?.repeat ?? false;
    _oncePerDay = e?.oncePerDay ?? false;
    if (e?.isTime == true) {
      _hours = e!.window;
    } else {
      _window = e?.window;
    }

    if (_isNew && _kind == ReminderKind.place && _category == null && _point == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _useMyLocation(quiet: shared != null));
    }
  }

  /// Next full hour, at least 30 minutes away.
  static DateTime _defaultTime() {
    final t = DateTime.now().add(const Duration(minutes: 30));
    return DateTime(t.year, t.month, t.day, t.hour + 1);
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    _placeName.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _moveMap(LatLng p) {
    if (_mapReady) _mapController.move(p, 16);
  }

  Future<void> _useMyLocation({bool quiet = false}) async {
    final app = AppScope.read(context);
    final s = S.of(context);
    setState(() => _locating = true);
    final pos = await app.monitor.currentPosition();
    if (!mounted) return;
    setState(() => _locating = false);
    if (pos == null) {
      if (!quiet) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.locationUnavailable)));
      return;
    }
    final here = LatLng(pos.latitude, pos.longitude);
    setState(() => _point = here);
    _moveMap(here);
  }

  Future<void> _dictate() async {
    final cmd = await showVoiceSheet(context);
    if (cmd == null || !mounted) return;
    setState(() {
      _title.text = cmd.title.isNotEmpty ? cmd.title : cmd.heard;
      if (cmd.when != null) {
        _dueAt = cmd.when!;
        _kind = ReminderKind.time;
      }
    });
  }

  Future<void> _save() async {
    final s = S.of(context);
    if (!_formKey.currentState!.validate()) return;
    if (_kind == ReminderKind.place && _category == null && _point == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.pickPlaceFirst)));
      return;
    }
    final app = AppScope.read(context);
    final base = widget.existing ??
        Reminder(id: const Uuid().v4(), kind: _kind, title: '', createdAt: DateTime.now());

    final scheduleChanged = base.kind != _kind ||
        base.dueAt != _dueAt ||
        base.recurrence != _recurrence ||
        base.category != _category ||
        (_category == null && (base.latitude != _point?.latitude || base.longitude != _point?.longitude)) ||
        base.trigger != _trigger;

    var r = base.copyWith(
      kind: _kind,
      title: _title.text.trim(),
      note: _note.text.trim(),
      enabled: true,
      clearCompleted: true,
    );
    if (_kind == ReminderKind.time) {
      final hourly = _recurrence == Recurrence.hourly;
      final until = _recurrence == Recurrence.none ? null : _repeatUntil;
      r = r.copyWith(
        dueAt: _dueAt,
        recurrence: _recurrence,
        interval: _interval,
        weekdays: _weekdays,
        window: hourly ? _hours : null,
        clearWindow: !hourly || _hours == null,
        repeatUntil: until,
        clearRepeatUntil: until == null,
        preReminders: hourly ? const [] : [..._headsUps],
      );
      // The conditions can rule out every single occurrence.
      if (r.occurrenceAfter(_dueAt.subtract(const Duration(minutes: 1))) == null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.neverGoesOff)));
        return;
      }
    } else {
      r = r.copyWith(
        latitude: _point?.latitude,
        longitude: _point?.longitude,
        clearLocation: _category != null,
        category: _category,
        clearCategory: _category == null,
        placeName: _category == null ? _placeName.text.trim() : '',
        radiusMeters: _radius,
        trigger: _trigger,
        repeat: _repeat,
        oncePerDay: _oncePerDay,
        repeatUntil: _repeat ? _repeatUntil : null,
        clearRepeatUntil: !_repeat || _repeatUntil == null,
        window: _window,
        clearWindow: _window == null,
      );
    }
    if (scheduleChanged) {
      r = r.copyWith(clearDoneUntil: true, clearSnooze: true, clearFiredAt: true, clearLastTriggered: true);
    }
    await app.engine.save(r);
    if (mounted) Navigator.of(context).pop();
    // Ask at the moment it matters (no-ops once granted).
    await app.bridge.requestNotificationPermission();
    if (r.isPlace) await app.monitor.sync(requestPermission: true);
  }

  void _delete() {
    final r = widget.existing;
    if (r == null) return;
    ReminderActions.delete(context, r);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: _KindToggle(
          value: _kind,
          timeLabel: s.filterTime,
          placeLabel: s.place,
          onChanged: (k) {
            setState(() => _kind = k);
            if (_kind == ReminderKind.place && _category == null && _point == null) _useMyLocation(quiet: true);
          },
        ),
        actions: [
          if (!_isNew)
            IconButton(
              tooltip: s.delete,
              icon: Icon(Icons.delete_outline, color: scheme.error),
              onPressed: _delete,
            )
          else
            const SizedBox(width: 48),
          const SizedBox(width: 8),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _title,
                    autofocus: _isNew && widget.copyOf == null && widget.voice == null && widget.sharedPlace == null,
                    textCapitalization: TextCapitalization.sentences,
                    minLines: 1,
                    maxLines: 3,
                    style: Theme.of(context).textTheme.headlineSmall,
                    decoration: InputDecoration(
                      hintText: s.remindMeTo,
                      hintStyle: Theme.of(context).textTheme.headlineSmall?.copyWith(color: scheme.outline),
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty) ? s.titleRequired : null,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: s.dictate,
                  style: IconButton.styleFrom(
                    backgroundColor: scheme.surfaceContainerHigh,
                    foregroundColor: scheme.onSurface,
                    fixedSize: const Size(44, 44),
                  ),
                  icon: const Icon(Icons.mic_none),
                  onPressed: _dictate,
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _note,
              textCapitalization: TextCapitalization.sentences,
              minLines: 1,
              maxLines: 3,
              decoration: InputDecoration(hintText: s.note, prefixIcon: const Icon(Icons.notes)),
            ),
            const SizedBox(height: 16),
            if (_kind == ReminderKind.time)
              TimeSection(
                dueAt: _dueAt,
                recurrence: _recurrence,
                interval: _interval,
                weekdays: _weekdays,
                window: _hours,
                repeatUntil: _repeatUntil,
                headsUps: _headsUps,
                onDueAtChanged: (v) => setState(() => _dueAt = v),
                onRecurrenceChanged: (v) => setState(() {
                  _recurrence = v;
                  _interval = 1;
                }),
                onIntervalChanged: (v) => setState(() => _interval = v),
                onWeekdaysChanged: (v) => setState(() => _weekdays = v),
                onWindowChanged: (v) => setState(() => _hours = v),
                onRepeatUntilChanged: (v) => setState(() => _repeatUntil = v),
                onHeadsUpsChanged: (v) => setState(() => _headsUps = v),
              )
            else
              PlaceSection(
                mapController: _mapController,
                point: _point,
                category: _category,
                onCategoryChanged: (c) {
                  setState(() => _category = c);
                  if (c != null) _mapReady = false; // the map is gone until switched back
                  if (c == null && _point == null) _useMyLocation(quiet: true);
                },
                placeName: _placeName,
                radius: _radius,
                trigger: _trigger,
                repeat: _repeat,
                oncePerDay: _oncePerDay,
                repeatUntil: _repeatUntil,
                window: _window,
                locating: _locating,
                onPointChanged: (p) => setState(() => _point = p),
                onPlaceNamed: (p, name) {
                  setState(() {
                    _point = p;
                    _placeName.text = name;
                  });
                  _moveMap(p);
                },
                onRadiusChanged: (v) => setState(() => _radius = v),
                onTriggerChanged: (v) => setState(() => _trigger = v),
                onRepeatChanged: (v) => setState(() => _repeat = v),
                onOncePerDayChanged: (v) => setState(() => _oncePerDay = v),
                onRepeatUntilChanged: (v) => setState(() => _repeatUntil = v),
                onWindowChanged: (v) => setState(() => _window = v),
                onUseMyLocation: _useMyLocation,
                onMapReady: () {
                  _mapReady = true;
                  if (_point != null) _moveMap(_point!);
                },
              ),
            const SizedBox(height: 20),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
                textStyle: const TextStyle(fontFamily: kBodyFont, fontSize: 16, fontWeight: FontWeight.w600),
              ),
              onPressed: _save,
              child: Text(s.save),
            ),
            if (!_isNew) ...[
              const SizedBox(height: 10),
              DeleteButton(onPressed: _delete),
            ],
          ],
        ),
      ),
    );
  }
}

/// Time / Place switch from the Tonal design: a pill track; the chosen side
/// takes its kind's colour (sky for time, sage for place).
class _KindToggle extends StatelessWidget {
  const _KindToggle({
    required this.value,
    required this.timeLabel,
    required this.placeLabel,
    required this.onChanged,
  });

  final ReminderKind value;
  final String timeLabel;
  final String placeLabel;
  final ValueChanged<ReminderKind> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tones = TonalColors.of(context);
    Widget option(ReminderKind kind, String label, KindTone tone) {
      final selected = value == kind;
      return Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? tone.container : Colors.transparent,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: selected ? null : () => onChanged(kind),
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: kBodyFont,
                  fontFamilyFallback: kFontFallback,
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

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: ShapeDecoration(color: scheme.surfaceContainerHigh, shape: const StadiumBorder()),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          option(ReminderKind.time, timeLabel, tones.time),
          option(ReminderKind.place, placeLabel, tones.place),
        ],
      ),
    );
  }
}
