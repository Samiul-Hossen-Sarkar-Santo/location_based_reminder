import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Something the user did outside the app that should open a screen:
/// tapping a notification or the widget, or sharing text to the app.
class LaunchAction {
  const LaunchAction(this.type, {this.reminderId, this.text});

  /// open | home | new | voice | share
  final String type;
  final String? reminderId;
  final String? text;
}

/// A notification button pressed while the app was not looking.
class NativeEvent {
  const NativeEvent({
    required this.reminderId,
    required this.action,
    required this.occurrence,
    this.extra,
  });

  final String reminderId;

  /// fired | done | snooze
  final String action;
  final DateTime? occurrence;

  /// For snooze: the snooze end.
  final DateTime? extra;
}

/// Reliability checks reported by Android.
class DeviceStatus {
  const DeviceStatus({
    this.notifications = true,
    this.exactAlarms = true,
    this.batteryUnrestricted = true,
    this.manufacturer = '',
  });

  final bool notifications;
  final bool exactAlarms;
  final bool batteryUnrestricted;
  final String manufacturer;

  /// Phones known to need the extra "autostart" switch.
  bool get hasAutostart => const {
        'xiaomi', 'redmi', 'poco', 'oppo', 'realme', 'vivo', 'iqoo', 'huawei', 'honor', 'oneplus',
      }.contains(manufacturer);
}

/// The one place that talks to the Android side (see MainActivity.kt).
/// Every call is a safe no-op on other platforms.
class NativeBridge {
  NativeBridge() {
    if (supported) _channel.setMethodCallHandler(_onCall);
  }

  static const _channel = MethodChannel('lbr/native');

  bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  final _changes = StreamController<void>.broadcast();
  final _actions = StreamController<void>.broadcast();

  /// Notification buttons were pressed or an alarm fired.
  Stream<void> get changes => _changes.stream;

  /// A launch action is waiting; fetch it with [takePendingAction].
  Stream<void> get actionsAvailable => _actions.stream;

  Future<dynamic> _onCall(MethodCall call) async {
    switch (call.method) {
      case 'nativeChanged':
        _changes.add(null);
      case 'actionAvailable':
        _actions.add(null);
    }
  }

  Future<T?> _invoke<T>(String method, [Object? args]) async {
    if (!supported) return null;
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on PlatformException catch (e) {
      debugPrint('Native call $method failed: ${e.message}');
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static DateTime? _ms(Object? v) =>
      v is num && v > 0 ? DateTime.fromMillisecondsSinceEpoch(v.toInt()) : null;

  Future<LaunchAction?> takePendingAction() async {
    final m = await _invoke<Map>('takePendingAction');
    if (m == null) return null;
    final rid = m['rid'] as String?;
    return LaunchAction(
      m['type'] as String? ?? 'home',
      reminderId: rid == null || rid.isEmpty ? null : rid,
      text: m['text'] as String?,
    );
  }

  Future<void> setLabels(Map<String, Object> labels) => _invoke('setLabels', labels);

  /// Replaces every scheduled alarm (see AlarmPlan).
  Future<void> scheduleAlarms(List<Map<String, Object>> alarms) => _invoke('scheduleAlarms', alarms);

  /// Shows (or quietly refreshes) the must-handle notification.
  Future<void> showDue({
    required String reminderId,
    required int notificationId,
    required String title,
    required String body,
    required DateTime occurrence,
    required bool allowSnooze,
  }) =>
      _invoke('showDue', {
        'rid': reminderId,
        'notifId': notificationId,
        'title': title,
        'body': body,
        'occ': occurrence.millisecondsSinceEpoch,
        'snooze': allowSnooze,
      });

  Future<void> dismiss(String reminderId, int notificationId) =>
      _invoke('dismiss', {'rid': reminderId, 'notifId': notificationId});

  /// Reminders whose must-handle notification is currently up.
  Future<Set<String>> dueIds() async =>
      ((await _invoke<List>('dueIds')) ?? const []).cast<String>().toSet();

  Future<List<NativeEvent>> takeEvents() async {
    final list = await _invoke<List>('takeEvents') ?? const [];
    return [
      for (final e in list.cast<Map>())
        NativeEvent(
          reminderId: e['rid'] as String,
          action: e['action'] as String,
          occurrence: _ms(e['occ']),
          extra: _ms(e['extra']),
        ),
    ];
  }

  Future<void> setHasPlaceReminders(bool value) => _invoke('setHasPlaceReminders', value);
  Future<void> cancelResumeHint() => _invoke('cancelResumeHint');
  Future<void> updateWidget(Map<String, Object> data) => _invoke('updateWidget', data);

  Future<DeviceStatus> status() async {
    final m = await _invoke<Map>('status');
    if (m == null) return const DeviceStatus();
    return DeviceStatus(
      notifications: m['notifications'] as bool? ?? true,
      exactAlarms: m['exactAlarms'] as bool? ?? true,
      batteryUnrestricted: m['batteryUnrestricted'] as bool? ?? true,
      manufacturer: m['manufacturer'] as String? ?? '',
    );
  }

  Future<bool> requestNotificationPermission() async =>
      await _invoke<bool>('requestNotificationPermission') ?? false;
  Future<void> openNotificationSettings() => _invoke('openNotificationSettings');
  Future<void> openExactAlarmSettings() => _invoke('openExactAlarmSettings');
  Future<void> requestIgnoreBattery() => _invoke('requestIgnoreBattery');
  Future<void> openAutostart() => _invoke('openAutostart');
  /// Opens a Google Maps link in the Maps app (or a browser). False if
  /// nothing on the phone could open it.
  Future<bool> openMapsUrl(Uri url) async => await _invoke<bool>('openMapsUrl', '$url') ?? false;
  /// Lets the user choose where to save [text]. False if they backed out,
  /// null if it could not be saved.
  Future<bool?> saveFile(String name, String text) => _invoke<bool>('saveFile', {'name': name, 'text': text});

  /// Lets the user choose a file and reads it as text (null = unreadable).
  Future<({bool cancelled, String? text})> openFile() async {
    final m = await _invoke<Map>('openFile');
    return (cancelled: m?['cancelled'] == true, text: m?['text'] as String?);
  }

  Future<void> openAppSettings() => _invoke('openAppSettings');
}
