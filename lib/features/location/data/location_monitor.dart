import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/settings/settings_store.dart';
import '../../reminders/data/reminder_store.dart';
import '../../reminders/model/reminder.dart';
import '../domain/geofence_evaluator.dart';
import 'nearby_places.dart';

enum MonitorStatus {
  idle,
  running,
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  unsupported,
}

/// Watches the phone's location while any place reminder is active and
/// reports reminders that go off via [onTriggered].
///
/// Uses GPS on the phone, so it needs no mobile data. On Android a
/// foreground service (with its own small notification) keeps updates
/// coming while the app is in the background.
class LocationMonitor extends ChangeNotifier {
  LocationMonitor({
    required this.store,
    required this.settings,
    required this.prefs,
    required this.nearby,
    required this.onTriggered,
  }) {
    _evaluator = GeofenceEvaluator(saved: _loadState());
    _fingerprints = _currentFingerprints();
    store.addListener(_onRemindersChanged);
    settings.addListener(_onSettingsChanged);
  }

  static const _stateKey = 'geofence_state_v1';

  final ReminderStore store;
  final SettingsStore settings;
  final SharedPreferences prefs;
  final NearbyPlaces nearby;
  final Future<void> Function(List<Reminder> fired) onTriggered;

  late final GeofenceEvaluator _evaluator;
  late Map<String, String> _fingerprints;
  StreamSubscription<Position>? _sub;
  Timer? _ticker;
  bool _gpsOnlyInUse = false;
  String _languageInUse = '';

  MonitorStatus status = MonitorStatus.idle;
  Position? lastPosition;

  bool get isRunning => _sub != null;

  static bool get platformSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  // ---------------------------------------------------------------- state

  Map<String, Object?>? _loadState() {
    final raw = prefs.getString(_stateKey);
    if (raw == null) return null;
    try {
      return (jsonDecode(raw) as Map).cast<String, Object?>();
    } catch (_) {
      return null;
    }
  }

  void _saveState() => prefs.setString(_stateKey, jsonEncode(_evaluator.toJson()));

  /// The place itself; a change means "evaluate afresh". Fired/done state
  /// is deliberately left out so marking done on the spot does not re-fire.
  Map<String, String> _currentFingerprints() => {
        for (final r in store.all)
          if (r.isPlace)
            r.id: '${r.latitude},${r.longitude},${r.radiusMeters},${r.trigger.name},${r.category?.name}',
      };

  void _onRemindersChanged() {
    final next = _currentFingerprints();
    for (final e in next.entries) {
      if (_fingerprints[e.key] != e.value) _evaluator.reset(e.key);
    }
    _evaluator.retainOnly(next.keys.toSet());
    _fingerprints = next;
    sync();
  }

  void _onSettingsChanged() {
    final changed = settings.gpsOnly != _gpsOnlyInUse || settings.language.code != _languageInUse;
    if (isRunning && changed) {
      stop().then((_) => sync());
    }
  }

  // ------------------------------------------------------------ permission

  Future<MonitorStatus> ensurePermission({bool request = true}) async {
    if (!platformSupported) return MonitorStatus.unsupported;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return MonitorStatus.serviceDisabled;
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied && request) {
        perm = await Geolocator.requestPermission();
      }
      return switch (perm) {
        LocationPermission.deniedForever => MonitorStatus.permissionDeniedForever,
        LocationPermission.denied || LocationPermission.unableToDetermine => MonitorStatus.permissionDenied,
        _ => MonitorStatus.running,
      };
    } catch (e) {
      debugPrint('Location permission check failed: $e');
      return MonitorStatus.unsupported;
    }
  }

  // --------------------------------------------------------------- running

  /// Starts watching if any place reminder needs it, otherwise stops.
  Future<void> sync({bool requestPermission = true}) async {
    try {
      if (!store.hasWatchedPlaces) {
        await stop();
        return;
      }
      if (isRunning) {
        _evaluateLast();
        return;
      }
      final result = await ensurePermission(request: requestPermission);
      if (result != MonitorStatus.running) {
        _setStatus(result);
        return;
      }
      _gpsOnlyInUse = settings.gpsOnly;
      _languageInUse = settings.language.code;
      _sub = Geolocator.getPositionStream(locationSettings: _locationSettings()).listen(
        _onPosition,
        onError: (Object e) {
          debugPrint('Location stream error: $e');
          _sub = null;
          _setStatus(MonitorStatus.permissionDenied);
        },
      );
      // Active hours can open while you stand still (no new positions).
      _ticker = Timer.periodic(const Duration(minutes: 1), (_) => _evaluateLast());
      _setStatus(MonitorStatus.running);
    } catch (e) {
      debugPrint('Could not start location monitoring: $e');
      _setStatus(MonitorStatus.unsupported);
    }
  }

  Future<void> stop() async {
    _ticker?.cancel();
    _ticker = null;
    await _sub?.cancel();
    _sub = null;
    _setStatus(MonitorStatus.idle);
  }

  /// One-off current position, e.g. to centre the map. Null if unavailable.
  Future<Position?> currentPosition() async {
    if (await ensurePermission() != MonitorStatus.running) return null;
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
    } catch (_) {
      try {
        return await Geolocator.getLastKnownPosition();
      } catch (_) {
        return null;
      }
    }
  }

  LocationSettings _locationSettings() {
    final s = settings.strings;
    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 15,
        intervalDuration: const Duration(seconds: 10),
        forceLocationManager: settings.gpsOnly,
        foregroundNotificationConfig: ForegroundNotificationConfig(
          notificationTitle: s.trackingNotifTitle,
          notificationText: s.trackingNotifText,
          notificationIcon: const AndroidResource(name: 'ic_stat_reminder', defType: 'drawable'),
          enableWakeLock: true,
          setOngoing: true,
        ),
      );
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 15,
        allowBackgroundLocationUpdates: true,
        pauseLocationUpdatesAutomatically: false,
        showBackgroundLocationIndicator: true,
      );
    }
    return const LocationSettings(distanceFilter: 15);
  }

  void _onPosition(Position p) {
    lastPosition = p;
    notifyListeners();
    _evaluate(p);
  }

  void _evaluateLast() {
    final p = lastPosition;
    if (p != null) _evaluate(p);
  }

  /// How far [r]'s place is, or the closest known one of its kind. Null
  /// while either end is unknown.
  double? distanceTo(Reminder r) {
    final p = lastPosition;
    if (p == null || !r.isWatchable) return null;
    final kind = r.category;
    return kind == null
        ? GeofenceEvaluator.distanceMeters(r, p.latitude, p.longitude)
        : GeofenceEvaluator.nearest(nearby.known[kind], p.latitude, p.longitude)?.$2;
  }

  /// Looks up places for "any pharmacy"-style reminders when needed, then
  /// checks the reminders again with what was found.
  Future<void> _refreshNearby(Position p) async {
    final kinds = {for (final r in store.watchedPlaces) ?r.category};
    if (kinds.isEmpty) return;
    final learned = await nearby.refresh(kinds, p.latitude, p.longitude, language: settings.language.code);
    if (!learned || !isRunning) return;
    notifyListeners();
    final latest = lastPosition;
    if (latest != null) _check(latest);
  }

  void _evaluate(Position p) {
    _check(p);
    _refreshNearby(p);
  }

  void _check(Position p) {
    final fired = _evaluator.evaluate(
      store.watchedPlaces,
      p.latitude,
      p.longitude,
      now: DateTime.now(),
      accuracyMeters: p.accuracy,
      nearby: nearby.known,
    );
    _saveState();
    if (fired.isNotEmpty) onTriggered(fired);
  }

  void _setStatus(MonitorStatus s) {
    if (status == s) return;
    status = s;
    notifyListeners();
  }

  @override
  void dispose() {
    store.removeListener(_onRemindersChanged);
    settings.removeListener(_onSettingsChanged);
    _ticker?.cancel();
    _sub?.cancel();
    super.dispose();
  }
}
