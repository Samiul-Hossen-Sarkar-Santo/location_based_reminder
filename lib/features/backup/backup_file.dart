import 'dart:convert';

import '../reminders/model/reminder.dart';

/// Why a chosen file could not be read.
enum BackupProblem { notABackup, tooNew }

class BackupException implements Exception {
  const BackupException(this.problem);
  final BackupProblem problem;

  @override
  String toString() => 'BackupException: ${problem.name}';
}

/// The export file: plain JSON with every reminder and the settings.
class BackupFile {
  const BackupFile({required this.reminders, required this.settings, this.skipped = 0});

  static const _app = 'location_based_reminder';

  /// Raise only when older versions of the app could misread the file.
  static const _version = 1;

  final List<Reminder> reminders;
  final Map<String, dynamic> settings;

  /// Reminders in the file that this version cannot use.
  final int skipped;

  static String fileName(DateTime now) {
    String two(int v) => v.toString().padLeft(2, '0');
    return 'reminders-${now.year}-${two(now.month)}-${two(now.day)}.json';
  }

  String encode(DateTime now) => const JsonEncoder.withIndent(' ').convert({
        'app': _app,
        'version': _version,
        'exportedAt': now.toIso8601String(),
        'settings': settings,
        'reminders': [for (final r in reminders) r.toJson()],
      });

  /// Reads a file completely before anything is applied, so a damaged one
  /// changes nothing. Throws [BackupException].
  static BackupFile decode(String text) {
    try {
      final j = jsonDecode(text) as Map<String, dynamic>;
      if (j['app'] != _app) throw const BackupException(BackupProblem.notABackup);
      if ((j['version'] as num) > _version) throw const BackupException(BackupProblem.tooNew);
      final all = [
        for (final r in j['reminders'] as List) Reminder.fromJson((r as Map).cast<String, dynamic>()),
      ];
      final usable = all.where(_usable).toList();
      return BackupFile(
        reminders: usable,
        settings: (j['settings'] as Map?)?.cast<String, dynamic>() ?? const {},
        skipped: all.length - usable.length,
      );
    } on BackupException {
      rethrow;
    } catch (_) {
      throw const BackupException(BackupProblem.notABackup);
    }
  }

  static bool _usable(Reminder r) {
    if (r.id.isEmpty) return false;
    if (r.isTime) return r.dueAt != null;
    if (!r.isWatchable) return false;
    return !r.hasPlace || (r.latitude!.abs() <= 90 && r.longitude!.abs() <= 180);
  }
}
