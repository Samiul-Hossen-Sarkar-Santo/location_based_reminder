import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../core/l10n/strings.dart';
import '../model/reminder.dart';

/// User actions with their feedback (snackbars, Undo), shared by the list,
/// the details sheet and the editor so they behave the same everywhere.
class ReminderActions {
  const ReminderActions._();

  static Future<void> done(BuildContext context, Reminder r) async {
    final app = AppScope.read(context);
    final s = S.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await app.engine.markDone(r);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(s.markedDone(r.title)),
        action: SnackBarAction(label: s.undo, onPressed: () => app.engine.save(r)),
      ));
  }

  static Future<void> snooze(BuildContext context, Reminder r) async {
    final app = AppScope.read(context);
    final s = S.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await app.engine.snooze(r);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(s.snoozedFor(app.settings.snoozeMinutes))));
  }

  static Future<void> delete(BuildContext context, Reminder r) async {
    final app = AppScope.read(context);
    final s = S.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await app.engine.delete(r);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(s.deleted(r.title)),
        duration: const Duration(seconds: 6),
        action: SnackBarAction(label: s.undo, onPressed: () => app.engine.save(r)),
      ));
  }

  static Future<void> restore(BuildContext context, Reminder r) =>
      AppScope.read(context).engine.restore(r);
}
