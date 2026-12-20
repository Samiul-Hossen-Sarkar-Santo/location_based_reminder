import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../../app/app_scope.dart';
import '../../../app/theme.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/platform/native_bridge.dart';
import '../../../core/widgets/section_card.dart';
import '../../location/data/location_monitor.dart';

/// Checklist of everything a phone can do to stop reminders, each with a
/// one-tap fix. Re-checks when you come back from a settings screen.
class ReliabilityCard extends StatefulWidget {
  const ReliabilityCard({super.key});

  @override
  State<ReliabilityCard> createState() => _ReliabilityCardState();
}

class _Check {
  const _Check(this.label, this.ok, this.fix, {this.hint, this.manual = false});
  final String label;
  final bool ok;
  final Future<void> Function() fix;
  final String? hint;

  /// We cannot detect it; show an "Open" button instead of a status.
  final bool manual;
}

class _ReliabilityCardState extends State<ReliabilityCard> with WidgetsBindingObserver {
  DeviceStatus? _device;
  MonitorStatus? _location;
  bool _locationService = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final app = AppScope.read(context);
    final device = await app.bridge.status();
    final location = await app.monitor.ensurePermission(request: false);
    var service = true;
    if (LocationMonitor.platformSupported) {
      try {
        service = await Geolocator.isLocationServiceEnabled();
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _device = device;
      _location = location;
      _locationService = service;
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = S.of(context);
    final d = _device;
    if (!app.bridge.supported || d == null) return const SizedBox.shrink();

    final checks = [
      _Check(s.checkNotifications, d.notifications, () async {
        final granted = await app.bridge.requestNotificationPermission();
        if (!granted) await app.bridge.openNotificationSettings();
      }),
      _Check(s.checkExactAlarms, d.exactAlarms, app.bridge.openExactAlarmSettings),
      _Check(s.checkBattery, d.batteryUnrestricted, app.bridge.requestIgnoreBattery),
      _Check(
        s.checkLocation,
        _location == MonitorStatus.running || _location == MonitorStatus.serviceDisabled,
        () async {
          final st = await app.monitor.ensurePermission();
          if (st == MonitorStatus.permissionDeniedForever) await Geolocator.openAppSettings();
          await _refresh();
        },
      ),
      _Check(s.checkLocationService, _locationService, () async {
        await Geolocator.openLocationSettings();
      }),
      if (d.hasAutostart)
        _Check(s.checkAutostart, true, app.bridge.openAutostart, hint: s.checkAutostartHint, manual: true),
    ];
    final allOk = checks.every((c) => c.ok);
    final scheme = Theme.of(context).colorScheme;

    return RowGroup(
      title: s.reliability,
      rows: [
        SettingsRow(label: allOk ? s.allGood : s.reliabilityHint),
        for (final c in checks)
          SettingsRow(
            leading: Icon(
              c.manual
                  ? Icons.rocket_launch_outlined
                  : c.ok
                      ? Icons.check_circle
                      : Icons.error_outline,
              size: 20,
              color: c.manual
                  ? scheme.onSurfaceVariant
                  : c.ok
                      ? TonalColors.of(context).place.accent
                      : scheme.error,
            ),
            label: c.label,
            hint: c.hint,
            trailing: c.manual
                ? TextButton(onPressed: c.fix, child: Text(s.open))
                : c.ok
                    ? null
                    : FilledButton(
                        style: FilledButton.styleFrom(minimumSize: const Size(0, 36)),
                        onPressed: c.fix,
                        child: Text(s.fix),
                      ),
          ),
      ],
    );
  }
}
