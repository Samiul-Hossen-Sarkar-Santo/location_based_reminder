import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:location_based_reminder/app/app.dart';
import 'package:location_based_reminder/app/app_services.dart';
import 'package:location_based_reminder/features/location/data/nearby_places.dart';
import 'package:location_based_reminder/features/location/data/place_search.dart';
import 'package:location_based_reminder/features/location/domain/geofence_evaluator.dart';
import 'package:location_based_reminder/features/reminders/model/reminder.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() => initializeDateFormatting());

  const lat = 23.8, lng = 90.4;
  final now = DateTime(2026, 3, 2, 9);
  // 0.0045 degrees of latitude is about 500 m.
  const near = NearbyPlace(name: 'Shwapno', latitude: lat, longitude: lng);
  const other = NearbyPlace(name: 'Agora', latitude: lat + 0.009, longitude: lng);

  Reminder milk({TriggerType trigger = TriggerType.arrive}) => Reminder(
        id: 'milk',
        kind: ReminderKind.place,
        title: 'Buy milk',
        createdAt: DateTime(2026),
        category: PlaceCategory.grocery,
        trigger: trigger,
      );

  group('evaluator', () {
    const known = {PlaceCategory.grocery: [near, other]};

    test('fires at whichever place of the kind you reach, and names it', () {
      final e = GeofenceEvaluator();
      expect(e.evaluate([milk()], lat + 0.0045, lng, now: now, nearby: known), isEmpty);
      final fired = e.evaluate([milk()], lat + 0.009, lng, now: now, nearby: known);
      expect(fired.single.matchedPlace, 'Agora');
      expect(e.evaluate([milk()], lat + 0.009, lng, now: now, nearby: known), isEmpty);
    });

    test('leaving fires once outside all of them', () {
      final e = GeofenceEvaluator();
      final r = milk(trigger: TriggerType.leave);
      expect(e.evaluate([r], lat, lng, now: now, nearby: known), isEmpty);
      expect(e.evaluate([r], lat + 0.0045, lng, now: now, nearby: known), hasLength(1));
    });

    test('waits until the kind has been looked up', () {
      final e = GeofenceEvaluator();
      expect(e.evaluate([milk()], lat, lng, now: now), isEmpty);
      expect(e.evaluate([milk()], lat, lng, now: now, nearby: known), hasLength(1));
      expect(GeofenceEvaluator().evaluate([milk()], lat, lng, now: now, nearby: {PlaceCategory.grocery: []}), isEmpty);
    });
  });

  group('lookups', () {
    late List<Map<String, dynamic>> requests;
    late DateTime clock;
    late SharedPreferences prefs;

    http.Response answer(List<NearbyPlace> places) => http.Response(
          jsonEncode({
            'places': [
              for (final p in places)
                {
                  'displayName': {'text': p.name},
                  'location': {'latitude': p.latitude, 'longitude': p.longitude},
                },
            ],
          }),
          200,
        );

    NearbyPlaces build(http.Response Function() respond) => NearbyPlaces(
          prefs: prefs,
          clock: () => clock,
          search: PlaceSearch(
            credentials: () async => const MapsCredentials(key: 'k', package: 'p', cert: 'c'),
            client: MockClient((r) async {
              requests.add(jsonDecode(r.body) as Map<String, dynamic>);
              return respond();
            }),
          ),
        );

    setUp(() async {
      requests = [];
      clock = now;
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
    });

    const grocery = {PlaceCategory.grocery};

    test('asks once per area, again near its edge, and remembers across restarts', () async {
      final n = build(() => answer([near]));
      expect(await n.refresh(grocery, lat, lng), isTrue);
      expect(requests.single['includedTypes'], ['grocery_store', 'supermarket']);
      expect(n.known[PlaceCategory.grocery]!.single.name, 'Shwapno');

      clock = clock.add(const Duration(hours: 1));
      expect(await n.refresh(grocery, lat + 0.009, lng), isFalse); // 1 km on
      final restarted = build(() => answer([near]));
      expect(restarted.known[PlaceCategory.grocery]!.single.name, 'Shwapno');
      expect(await restarted.refresh(grocery, lat, lng), isFalse);
      expect(requests, hasLength(1));

      expect(await restarted.refresh(grocery, lat + 0.018, lng), isTrue); // 2 km on
      expect(requests, hasLength(2));
    });

    test('a full page only covers up to its farthest place', () async {
      final n = build(() => answer([for (var i = 0; i < 20; i++) i == 0 ? other : near])); // farthest 1 km
      await n.refresh(grocery, lat, lng);
      clock = clock.add(const Duration(minutes: 5));
      expect(await n.refresh(grocery, lat + 0.006, lng), isTrue); // over 500 m on
    });

    test('failures are not retried at once, refusals even less', () async {
      final offline = build(() => throw http.ClientException('offline'));
      expect(await offline.refresh(grocery, lat, lng), isFalse);
      await offline.refresh(grocery, lat, lng);
      expect(requests, hasLength(1));
      clock = clock.add(const Duration(minutes: 3));
      await offline.refresh(grocery, lat, lng);
      expect(requests, hasLength(2));

      final refused = build(() => http.Response('{}', 403));
      await refused.refresh(grocery, lat, lng);
      clock = clock.add(const Duration(minutes: 30));
      await refused.refresh(grocery, lat, lng);
      expect(requests, hasLength(3));
    });

    test('stops at the daily limit and starts again the next day', () async {
      final n = build(() => answer([near]));
      for (var i = 0; i < NearbyPlaces.maxPerDay + 10; i++) {
        clock = clock.add(const Duration(minutes: 3));
        await n.refresh(grocery, lat + i, lng);
      }
      expect(requests, hasLength(NearbyPlaces.maxPerDay));
      clock = clock.add(const Duration(days: 1));
      expect(await n.refresh(grocery, lat, lng), isTrue);
    });
  });

  test('a kind of place survives saving and is watched', () async {
    final r = milk().copyWith(matchedPlace: 'Agora');
    final back = Reminder.fromJson(r.toJson());
    expect(back.toJson(), r.toJson());
    expect(back.category, PlaceCategory.grocery);
    SharedPreferences.setMockInitialValues({});
    final app = AppServices.create(await SharedPreferences.getInstance());
    await app.store.upsert(r);
    expect(app.store.hasWatchedPlaces, isTrue);
  });

  testWidgets('a fixed place can be switched to any pharmacy', (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform_views, (_) async => 0);
    SharedPreferences.setMockInitialValues({});
    final app = AppServices.create(await SharedPreferences.getInstance());
    await app.store.upsert(Reminder(
      id: 'p',
      kind: ReminderKind.place,
      title: 'Buy medicine',
      createdAt: DateTime(2026),
      latitude: lat,
      longitude: lng,
      placeName: 'Old shop',
    ));
    await tester.pumpWidget(ReminderApp(services: app, routeActions: false));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buy medicine'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Any of a kind'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pharmacy'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final r = app.store.all.single;
    expect((r.category, r.hasPlace, r.placeName), (PlaceCategory.pharmacy, false, ''));
    expect(find.textContaining('any pharmacy'), findsWidgets);
  });
}
