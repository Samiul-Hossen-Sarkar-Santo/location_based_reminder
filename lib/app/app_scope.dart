import 'package:flutter/widgets.dart';

import '../core/settings/settings_store.dart';
import 'app_services.dart';

/// Makes [AppServices] available to every screen. Widgets that use it
/// rebuild when settings (language, theme…) change.
class AppScope extends InheritedNotifier<SettingsStore> {
  AppScope({super.key, required this.services, required super.child})
      : super(notifier: services.settings);

  final AppServices services;

  static AppServices of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'No AppScope above this widget');
    return scope!.services;
  }

  /// Read without subscribing to rebuilds (for callbacks).
  static AppServices read(BuildContext context) {
    final element = context.getElementForInheritedWidgetOfExactType<AppScope>();
    return (element!.widget as AppScope).services;
  }
}
