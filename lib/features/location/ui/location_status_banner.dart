import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../../app/app_scope.dart';
import '../../../core/l10n/strings.dart';
import '../data/location_monitor.dart';

/// Explains a location problem in one line and fixes it on tap. Hidden
/// when all is well or no place reminder is active.
class LocationStatusBanner extends StatelessWidget {
  const LocationStatusBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = S.of(context);
    final monitor = app.monitor;
    return ListenableBuilder(
      listenable: monitor,
      builder: (context, _) {
        if (!app.store.hasWatchedPlaces) return const SizedBox.shrink();
        final (String? text, IconData icon, Future<void> Function()? fix) = switch (monitor.status) {
          MonitorStatus.idle || MonitorStatus.running => (null, Icons.check, null),
          MonitorStatus.serviceDisabled => (
              s.statusLocationOff,
              Icons.location_disabled,
              () async {
                await Geolocator.openLocationSettings();
              },
            ),
          MonitorStatus.permissionDenied => (s.statusPermission, Icons.location_off, () => monitor.sync()),
          MonitorStatus.permissionDeniedForever => (
              s.statusBlocked,
              Icons.location_off,
              () async {
                await Geolocator.openAppSettings();
              },
            ),
          MonitorStatus.unsupported => (s.statusUnsupported, Icons.phone_android, null),
        };
        if (text == null) return const SizedBox.shrink();
        final scheme = Theme.of(context).colorScheme;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Material(
            color: scheme.errorContainer,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: fix,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Icon(icon, size: 20, color: scheme.onErrorContainer),
                    const SizedBox(width: 12),
                    Expanded(child: Text(text, style: TextStyle(color: scheme.onErrorContainer))),
                    if (fix != null) Icon(Icons.chevron_right, color: scheme.onErrorContainer),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
