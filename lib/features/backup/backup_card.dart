import 'package:flutter/material.dart';

import '../../app/app_scope.dart';
import '../../core/l10n/strings.dart';
import '../../core/widgets/section_card.dart';
import 'backup_file.dart';

/// Settings: save everything to a file, or bring it back from one. Works
/// offline and without an account.
class BackupCard extends StatelessWidget {
  const BackupCard({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return RowGroup(
      title: s.backup,
      rows: [
        SettingsRow(label: s.exportFile, hint: s.exportFileHint, onTap: () => _export(context)),
        SettingsRow(label: s.importFile, hint: s.importFileHint, onTap: () => _import(context)),
      ],
    );
  }

  static void _say(ScaffoldMessengerState messenger, String text) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  static Future<void> _export(BuildContext context) async {
    final app = AppScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    final now = app.engine.now;
    final file = BackupFile(reminders: app.store.all, settings: app.settings.toJson());
    final saved = await app.bridge.saveFile(BackupFile.fileName(now), file.encode(now));
    if (saved == false) return; // cancelled
    final s = app.strings;
    _say(messenger, saved == null ? s.exportFailed : s.exported(file.reminders.length));
  }

  static Future<void> _import(BuildContext context) async {
    final app = AppScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    final picked = await app.bridge.openFile();
    if (picked.cancelled) return;

    final BackupFile file;
    try {
      file = BackupFile.decode(picked.text ?? '');
    } on BackupException catch (e) {
      final s = app.strings;
      _say(
        messenger,
        picked.text == null
            ? s.importFailed
            : switch (e.problem) {
                BackupProblem.notABackup => s.importNotABackup,
                BackupProblem.tooNew => s.importTooNew,
              },
      );
      return;
    }

    if (!context.mounted) return;
    final replaced = file.reminders.where((r) => app.store.byId(r.id) != null).length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) {
        final s = S.of(dialog);
        return AlertDialog(
          title: Text(s.importConfirmTitle(file.reminders.length)),
          content: Text([
            s.importConfirmBody,
            if (replaced > 0) s.importReplaces(replaced),
            if (file.skipped > 0) s.importSkips(file.skipped),
          ].join('\n\n')),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialog).pop(false), child: Text(s.cancel)),
            FilledButton(onPressed: () => Navigator.of(dialog).pop(true), child: Text(s.importAction)),
          ],
        );
      },
    );
    if (ok != true) return;

    app.settings.applyJson(file.settings);
    // New ones are put on top one by one, so go backwards to keep the order.
    await app.store.upsertAll(file.reminders.reversed);
    _say(messenger, app.strings.imported(file.reminders.length)); // in the imported language
    if (file.reminders.isNotEmpty) await app.bridge.requestNotificationPermission();
  }
}
