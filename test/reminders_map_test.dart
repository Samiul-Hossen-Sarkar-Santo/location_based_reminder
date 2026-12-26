import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:latlong2/latlong.dart';
import 'package:location_based_reminder/app/app.dart';
import 'package:location_based_reminder/app/app_services.dart';
import 'package:location_based_reminder/features/map/domain/map_places.dart';
import 'package:location_based_reminder/features/reminders/model/reminder.dart';
import 'package:shared_preferences/shared_preferences.dart';

Reminder place(String id, double lat, double lng) => Reminder(
      id: id,
      kind: ReminderKind.place,
      title: id,
      createdAt: DateTime(2026, 1, 1),
      latitude: lat,
      longitude: lng,
    );

void main() {
  setUpAll(() => initializeDateFormatting());

  final bank = place('Bank', 23.80, 90.40);
  final office = place('Office', 23.90, 90.30);
  final time = Reminder(id: 't', kind: ReminderKind.time, title: 'Call', createdAt: DateTime(2026), dueAt: DateTime(2030));

  test('only unfinished place reminders are on the map, nearest first', () {
    final done = place('Done', 1, 1).copyWith(completedAt: DateTime(2026, 2));
    expect(mapReminders([office, time, done, bank]), [bank, office]);
    expect(mapReminders([bank, office], here: const LatLng(23.9, 90.3)), [office, bank]);
  });

  test('bounds cover every place', () {
    final b = boundsOf(const [LatLng(23.8, 90.4), LatLng(23.9, 90.3), LatLng(-5, 100)]);
    expect(b.southWest, const LatLng(-5, 90.3));
    expect(b.northEast, const LatLng(23.9, 100));
  });

  test('directions link between two reminders, or from the phone', () {
    final both = directionsUrl(from: const LatLng(1.5, 2.5), to: const LatLng(3, 4), mode: TravelMode.walking);
    expect(both.toString(), startsWith('https://www.google.com/maps/dir/?'));
    expect(both.queryParameters, {'api': '1', 'origin': '1.5,2.5', 'destination': '3.0,4.0', 'travelmode': 'walking'});
    expect(directionsUrl(to: const LatLng(3, 4)).queryParameters.containsKey('origin'), isFalse);
  });

  Future<List<MethodCall>> openMap(WidgetTester tester, List<Reminder> reminders) async {
    final calls = <MethodCall>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (_) async => 0);
    messenger.setMockMethodCallHandler(const MethodChannel('lbr/native'), (c) async {
      calls.add(c);
      return c.method == 'openMapsUrl' ? true : null;
    });
    SharedPreferences.setMockInitialValues({});
    final app = AppServices.create(await SharedPreferences.getInstance());
    await app.store.upsertAll(reminders);
    await tester.pumpWidget(ReminderApp(services: app, routeActions: false));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Show places on a map'));
    await tester.pumpAndSettle();
    return calls;
  }

  testWidgets('empty map says so', (tester) async {
    await openMap(tester, [time]);
    expect(find.text('Reminders for a place show up here on a map.'), findsOneWidget);
  });

  testWidgets('directions from one reminder to another open Google Maps', (tester) async {
    final calls = await openMap(tester, [bank, office]);
    await tester.tap(find.byTooltip('Directions to Office'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My location'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bank').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Swap start and end'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open in Google Maps'));
    await tester.pumpAndSettle();
    final url = Uri.parse(calls.singleWhere((c) => c.method == 'openMapsUrl').arguments as String);
    expect(url.queryParameters['origin'], '23.9,90.3');
    expect(url.queryParameters['destination'], '23.8,90.4');
  });
}
