import 'dart:async';

import 'package:flutter/material.dart';

import '../core/l10n/strings.dart';
import '../core/platform/native_bridge.dart';
import '../features/editor/editor_screen.dart';
import '../features/location/domain/shared_place.dart';
import '../features/reminders/model/reminder.dart';
import '../features/reminders/ui/widgets/new_reminder_sheet.dart';
import '../features/reminders/ui/widgets/reminder_sheet.dart';
import '../features/voice/ui/voice_sheet.dart';
import 'app_services.dart';

/// Opens the right screen when the app is launched from a notification, the
/// home-screen widget, or the share menu (e.g. a place shared from Maps).
class ActionRouter {
  ActionRouter(this.services, this.navigatorKey);

  final AppServices services;
  final GlobalKey<NavigatorState> navigatorKey;
  StreamSubscription<void>? _sub;
  bool _busy = false;

  void start() {
    _sub = services.bridge.actionsAvailable.listen((_) => _drain());
    WidgetsBinding.instance.addPostFrameCallback((_) => _drain());
  }

  void dispose() => _sub?.cancel();

  Future<void> _drain() async {
    if (_busy) return;
    _busy = true;
    try {
      final action = await services.bridge.takePendingAction();
      if (action != null) await _handle(action);
    } finally {
      _busy = false;
    }
  }

  BuildContext? get _context => navigatorKey.currentContext;

  Future<void> _handle(LaunchAction a) async {
    final nav = navigatorKey.currentState;
    final context = _context;
    if (nav == null || context == null || !context.mounted) return;
    nav.popUntil((r) => r.isFirst);
    await services.engine.sync();
    if (!context.mounted) return;
    switch (a.type) {
      case 'open':
        if (a.reminderId != null && services.store.byId(a.reminderId!) != null) {
          await showReminderSheet(context, a.reminderId!);
        }
      case 'new':
        await showNewReminderSheet(context);
      case 'voice':
        await startVoiceReminder(context);
      case 'share':
        await _share(context, a.text ?? '');
      default: // 'home' — nothing more to do
        break;
    }
  }

  Future<void> _share(BuildContext context, String text) async {
    final s = S.of(context);
    final messenger = ScaffoldMessenger.of(context);
    var place = const SharedPlaceParser().parse(text);
    if (!place.hasCoordinates) {
      messenger.showSnackBar(SnackBar(content: Text(s.findingSharedPlace), duration: const Duration(seconds: 20)));
      place = await services.sharedPlaces.resolve(text, language: services.settings.language.code);
      messenger.hideCurrentSnackBar();
    }
    if (!context.mounted) return;
    if (!place.hasCoordinates) {
      messenger.showSnackBar(SnackBar(content: Text(s.sharedPlaceNotFound)));
    }
    await EditorScreen.open(context, kind: ReminderKind.place, sharedPlace: place);
  }
}
