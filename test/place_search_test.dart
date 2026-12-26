import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:location_based_reminder/features/location/data/place_search.dart';

PlaceSearch _search(MockClientHandler handler) => PlaceSearch(
      client: MockClient(handler),
      credentials: () async => const MapsCredentials(key: 'k', package: 'p', cert: 'c'),
    );

void main() {
  test('a refused key is reported as rejected, not as offline', () {
    final search = _search((_) async => http.Response('{"error":{"code":403}}', 403));
    expect(search.suggest('BAUET', sessionToken: 's'), throwsA(isA<PlaceSearchRejected>()));
  });

  test('a lost connection is not reported as rejected', () {
    final search = _search((_) async => throw http.ClientException('Failed host lookup'));
    expect(search.suggest('BAUET', sessionToken: 's'), throwsA(isA<http.ClientException>()));
  });
}
