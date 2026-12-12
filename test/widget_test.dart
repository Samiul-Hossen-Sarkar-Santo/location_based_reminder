import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:location_based_reminder/app/app.dart';
import 'package:location_based_reminder/app/app_services.dart';
import 'package:location_based_reminder/core/l10n/strings.dart';
import 'package:location_based_reminder/features/reminders/model/reminder.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppServices> services({List<Reminder> reminders = const []}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final s = AppServices.create(prefs);
  await s.store.upsertAll(reminders);
  return s;
}

void main() {
  setUpAll(() => initializeDateFormatting());

  testWidgets('empty state and the New reminder chooser', (tester) async {
    final app = await services();
    await tester.pumpWidget(ReminderApp(services: app, routeActions: false));
    await tester.pumpAndSettle();

    expect(find.text('Reminders'), findsWidgets);
    expect(find.text('Nothing to remember'), findsOneWidget);

    await tester.tap(find.text('New reminder'));
    await tester.pumpAndSettle();
    expect(find.text('At a time'), findsOneWidget);
    expect(find.text('At a place'), findsOneWidget);
  });

  testWidgets('a due reminder shows Done and Snooze; details has a Delete button', (tester) async {
    final app = await services(reminders: [
      Reminder(
        id: 'r1',
        kind: ReminderKind.time,
        title: 'Call mum',
        createdAt: DateTime(2026, 1, 1),
        dueAt: DateTime.now().subtract(const Duration(minutes: 5)),
      ),
    ]);
    await tester.pumpWidget(ReminderApp(services: app, routeActions: false));
    await tester.pumpAndSettle();

    expect(find.text('Call mum'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Done'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Snooze'), findsOneWidget);

    await tester.tap(find.text('Call mum'));
    await tester.pumpAndSettle();
    expect(find.text('Delete reminder'), findsOneWidget);
  });

  testWidgets('switching to Bangla is remembered', (tester) async {
    final app = await services();
    app.settings.language = AppLanguage.bn;
    await tester.pumpWidget(ReminderApp(services: app, routeActions: false));
    await tester.pumpAndSettle();
    expect(find.text('নতুন রিমাইন্ডার'), findsOneWidget);
    expect(AppServices.create(app.prefs).settings.language.code, 'bn');
  });
}
