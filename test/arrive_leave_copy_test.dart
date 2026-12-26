import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show GoogleMap;
import 'package:intl/date_symbol_data_local.dart';
import 'package:location_based_reminder/app/app.dart';
import 'package:location_based_reminder/app/app_services.dart';
import 'package:location_based_reminder/features/location/domain/geofence_evaluator.dart';
import 'package:location_based_reminder/features/reminders/domain/reminder_timing.dart';
import 'package:location_based_reminder/features/reminders/model/reminder.dart';
import 'package:location_based_reminder/features/reminders/ui/widgets/reminder_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() => initializeDateFormatting());

  const lat = 23.8, lng = 90.4, away = 23.8045;
  final start = DateTime(2026, 3, 2, 9);
  DateTime at(int minutes) => start.add(Duration(minutes: minutes));

  Reminder office({String id = 'o', bool repeat = false, bool oncePerDay = false, TriggerType trigger = TriggerType.both}) =>
      Reminder(
        id: id,
        kind: ReminderKind.place,
        title: 'Badge $id',
        createdAt: DateTime(2026),
        latitude: lat,
        longitude: lng,
        placeName: 'Office',
        trigger: trigger,
        repeat: repeat,
        oncePerDay: oncePerDay,
      );

  /// One position update; what goes off is marked as fired, like the engine.
  Reminder step(GeofenceEvaluator e, Reminder r, double where, DateTime now) {
    final fired = e.evaluate([r], where, lng, now: now);
    return fired.isEmpty ? r : fired.single.copyWith(firedAt: now, lastTriggeredAt: now);
  }

  group('arrive and leave', () {
    test('one time: goes off on arrival, then on leaving, then is finished', () {
      final e = GeofenceEvaluator();
      var r = step(e, office(), away, at(0));
      expect(r.firedAt, isNull);
      r = step(e, r, lat, at(1));
      expect((r.firedAt, r.firedOn), (at(1), TriggerType.arrive));
      r = r.markDone(at(2));
      expect((r.isCompleted, r.shownTrigger), (false, TriggerType.leave));
      r = step(e, r, lat, at(3));
      expect(r.firedAt, isNull);
      r = step(e, r, away, at(4));
      expect((r.firedAt, r.firedOn), (at(4), TriggerType.leave));
      expect(r.canGoOff, isFalse);
      expect(r.markDone(at(5)).isCompleted, isTrue);
    });

    test('leaving goes off even if the arrival was never marked done', () {
      final e = GeofenceEvaluator();
      var r = step(e, office(), lat, at(0));
      r = step(e, r, away, at(1));
      expect((r.firedAt, r.firedOn), (at(1), TriggerType.leave));
    });

    test('marked done before anything happened: finished', () {
      expect(office().markDone(start).isCompleted, isTrue);
    });

    test('at most once a day counts each side on its own', () {
      final e = GeofenceEvaluator();
      var r = office(repeat: true, oncePerDay: true);
      final log = <(int, TriggerType)>[];
      for (final (i, where) in [away, lat, away, lat, away].indexed) {
        r = step(e, r, where, at(i));
        if (r.firedAt == at(i)) log.add((i, r.firedOn));
      }
      expect(log, [(1, TriggerType.arrive), (2, TriggerType.leave)]);
    });

    test('survives saving', () {
      final r = office().copyWith(lastArrivedAt: at(1), lastLeftAt: at(2));
      final back = Reminder.fromJson(r.toJson());
      expect(back.toJson(), r.toJson());
      expect((back.trigger, back.firedOn), (TriggerType.both, TriggerType.leave));
    });
  });

  Future<AppServices> pump(WidgetTester tester, List<Reminder> reminders, {Size size = const Size(1200, 2700)}) async {
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform_views, (_) async => 0);
    SharedPreferences.setMockInitialValues({});
    final app = AppServices.create(await SharedPreferences.getInstance());
    await app.store.upsertAll(reminders);
    await tester.pumpWidget(ReminderApp(services: app, routeActions: false));
    await tester.pumpAndSettle();
    return app;
  }

  Position here() => Position(
        latitude: away, longitude: lng, timestamp: start, accuracy: 5, altitude: 0,
        altitudeAccuracy: 0, heading: 0, headingAccuracy: 0, speed: 0, speedAccuracy: 0,
      );

  testWidgets('All keeps the map in place while the list scrolls; other tabs have none', (tester) async {
    await pump(tester, [for (var i = 0; i < 15; i++) office(id: 'n$i')]);
    final before = tester.getRect(find.byType(GoogleMap));
    expect(before.bottom, lessThanOrEqualTo(tester.getRect(find.byType(FloatingActionButton)).top));
    await tester.drag(find.byType(ListView).last, const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(GoogleMap)), before);
    expect(find.byTooltip('Show places on a map'), findsOneWidget);
    await tester.tap(find.text('Done').first);
    await tester.pumpAndSettle();
    expect(find.byType(GoogleMap), findsNothing);
  });

  testWidgets('All: only the list scrolls, not the two tiles or the note', (tester) async {
    final app = await pump(tester, [for (var i = 0; i < 15; i++) office(id: 'n$i')]);
    app.monitor.lastPosition = here();
    await app.store.upsert(office(id: 'n0'));
    await tester.pumpAndSettle();
    final note = find.text('Distances are in a straight line, not by road.');
    final fixed = [find.byType(ReminderTile).first, find.byType(ReminderTile).last, note, find.byType(GoogleMap)];
    final before = [for (final f in fixed) tester.getRect(f)];
    final row = find.byType(ReminderCard).first;
    final rowTop = tester.getRect(row).top;
    await tester.drag(find.byType(ListView).last, const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(tester.getRect(row).top, lessThan(rowTop));
    expect([for (final f in fixed) tester.getRect(f)], before);
    expect(before[3].top - before[2].bottom, greaterThanOrEqualTo(16));
  });

  testWidgets('All: large text on a small phone does not overflow', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pump(tester, [for (var i = 0; i < 6; i++) office(id: 'n$i')], size: const Size(1080, 1920));
    expect(tester.takeException(), isNull);
  });

  testWidgets('no room (landscape): the list keeps the whole height', (tester) async {
    await pump(tester, [office()], size: const Size(2400, 1080));
    expect(find.byType(GoogleMap), findsNothing);
  });

  testWidgets('distances come with the straight line note', (tester) async {
    final app = await pump(tester, [office()]);
    const note = 'Distances are in a straight line, not by road.';
    expect(find.text(note), findsNothing);
    app.monitor.lastPosition = here();
    await app.store.upsert(office());
    await tester.pumpAndSettle();
    expect(find.text(note), findsOneWidget);
  });

  testWidgets('a copy is a separate reminder, and both sides can be chosen', (tester) async {
    final original = office(trigger: TriggerType.arrive);
    final app = await pump(tester, [original], size: const Size(1200, 5000));
    await tester.tap(find.text('Badge o').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Make a copy'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('When I leave'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(app.store.all, hasLength(2));
    final copy = app.store.all.firstWhere((r) => r.id != 'o');
    expect((copy.title, copy.placeName, copy.latitude, copy.trigger), ('Badge o', 'Office', lat, TriggerType.both));
    expect(app.store.byId('o')!.toJson(), original.toJson());
    expect(find.textContaining('Arrive or leave: Office'), findsWidgets);
  });
}
