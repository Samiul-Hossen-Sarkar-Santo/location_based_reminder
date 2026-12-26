import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:location_based_reminder/app/app.dart';
import 'package:location_based_reminder/app/app_services.dart';
import 'package:location_based_reminder/core/l10n/strings.dart';
import 'package:location_based_reminder/features/backup/backup_file.dart';
import 'package:location_based_reminder/features/reminders/model/reminder.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() => initializeDateFormatting());

  final now = DateTime(2026, 12, 26, 19, 30);
  final bill = Reminder(
    id: 'bill',
    kind: ReminderKind.time,
    title: 'বিল দিতে হবে',
    createdAt: DateTime(2026),
    dueAt: DateTime(2030, 1, 5, 9),
    recurrence: Recurrence.monthly,
    interval: 2,
    preReminders: const [60],
    repeatUntil: DateTime(2031),
  );
  final milk = Reminder(
    id: 'milk',
    kind: ReminderKind.place,
    title: 'Milk',
    createdAt: DateTime(2026),
    category: PlaceCategory.grocery,
    trigger: TriggerType.both,
    repeat: true,
    oncePerDay: true,
    window: const TimeWindow(weekdays: {1, 5}),
  );

  Matcher failsWith(BackupProblem p) =>
      throwsA(isA<BackupException>().having((e) => e.problem, 'problem', p));

  test('everything survives a round trip', () {
    final text = BackupFile(reminders: [bill, milk], settings: const {'theme': 'dark'}).encode(now);
    final back = BackupFile.decode(text);
    expect(back.reminders.map((r) => r.toJson()), [bill.toJson(), milk.toJson()]);
    expect(back.settings, {'theme': 'dark'});
    expect(BackupFile.fileName(now), 'reminders-2026-12-26.json');
  });

  test('other, damaged and newer files are refused', () {
    final good = BackupFile(reminders: [bill], settings: const {}).encode(now);
    expect(() => BackupFile.decode('hello'), failsWith(BackupProblem.notABackup));
    expect(() => BackupFile.decode('{"reminders":[]}'), failsWith(BackupProblem.notABackup));
    expect(() => BackupFile.decode(good.substring(0, good.length - 40)), failsWith(BackupProblem.notABackup));
    expect(() => BackupFile.decode(good.replaceFirst('"version": 1', '"version": 2')), failsWith(BackupProblem.tooNew));
  });

  test('reminders with nothing to wait for are skipped', () {
    final j = jsonDecode(BackupFile(reminders: [bill, milk], settings: const {}).encode(now)) as Map<String, dynamic>;
    (j['reminders'] as List)[0]['dueAt'] = null;
    final back = BackupFile.decode(jsonEncode(j));
    expect((back.reminders.single.id, back.skipped), ('milk', 1));
  });

  test('settings: nonsense keeps the current values', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = AppServices.create(await SharedPreferences.getInstance()).settings;
    final before = settings.toJson();
    settings.applyJson({'theme': 'pink', 'accent': 99, 'language': 'xx', 'snoozeMinutes': -5, 'gpsOnly': 'yes'});
    expect(settings.toJson(), before);
  });

  Future<AppServices> openSettings(WidgetTester tester, Future<Object?> Function(MethodCall) native) async {
    tester.view.physicalSize = const Size(1200, 5000);
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('lbr/native'), native);
    SharedPreferences.setMockInitialValues({});
    final app = AppServices.create(await SharedPreferences.getInstance());
    await app.store.upsertAll([bill]);
    await tester.pumpWidget(ReminderApp(services: app, routeActions: false));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    return app;
  }

  testWidgets('export writes a file that can be read back', (tester) async {
    MethodCall? saved;
    await openSettings(tester, (c) async {
      if (c.method != 'saveFile') return null;
      saved = c;
      return true;
    });
    await tester.tap(find.text('Export to a file'));
    await tester.pumpAndSettle();
    expect(find.text('Exported 1 reminder and your settings'), findsOneWidget);
    expect(BackupFile.decode((saved!.arguments as Map)['text'] as String).reminders.single.title, bill.title);
  });

  testWidgets('import asks once, then applies reminders and settings', (tester) async {
    final edited = bill.copyWith(title: 'From file');
    final text = BackupFile(
      reminders: [edited, milk],
      settings: const {'theme': 'dark', 'language': 'bn', 'snoozeMinutes': 30, 'defaultHeadsUps': [1440, 60]},
    ).encode(now);
    final app = await openSettings(tester, (c) async => c.method == 'openFile' ? {'text': text} : null);

    await tester.tap(find.text('Import from a file'));
    await tester.pumpAndSettle();
    expect(find.text('Import 2 reminders?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(app.store.all.single.title, bill.title);

    await tester.tap(find.text('Import from a file'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Import'));
    await tester.pumpAndSettle();
    expect(app.store.all.map((r) => r.title), unorderedEquals(['From file', 'Milk']));
    expect((app.settings.themeMode, app.settings.language, app.settings.snoozeMinutes), (ThemeMode.dark, AppLanguage.bn, 30));
    expect(app.settings.defaultHeadsUps, [1440, 60]);
    // Kept after a restart too.
    final again = AppServices.create(app.prefs);
    expect((again.store.all.length, again.settings.language), (2, AppLanguage.bn));
  });

  testWidgets('a wrong file changes nothing and says why', (tester) async {
    final app = await openSettings(tester, (c) async => c.method == 'openFile' ? {'text': 'photo'} : null);
    await tester.tap(find.text('Import from a file'));
    await tester.pumpAndSettle();
    expect(find.text('This is not a file exported from this app.'), findsOneWidget);
    expect(app.store.all.single.toJson(), bill.toJson());
  });
}
