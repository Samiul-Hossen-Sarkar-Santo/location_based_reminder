import 'dart:convert';

import 'package:http/http.dart' as http;

/// A search hit from OpenStreetMap.
class PlaceResult {
  const PlaceResult({required this.name, required this.address, required this.latitude, required this.longitude});

  final String name;
  final String address;
  final double latitude;
  final double longitude;
}

/// Place search with OpenStreetMap's free Nominatim service (no API key).
/// Needs internet; callers fall back to tapping the map when offline.
class PlaceSearch {
  PlaceSearch({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _headers = {'User-Agent': 'LocationReminderApp/2.0 (Flutter; personal use)'};

  /// Throws on network failure so the UI can say it is offline.
  Future<List<PlaceResult>> search(String query, {String language = 'en', double? nearLat, double? nearLng}) async {
    final q = query.trim();
    if (q.length < 3) return const [];
    final params = {
      'q': q,
      'format': 'jsonv2',
      'limit': '6',
      'addressdetails': '0',
      'accept-language': language == 'bn' ? 'bn,en' : 'en',
      if (nearLat != null && nearLng != null)
        // Prefer results near the user without excluding the rest.
        'viewbox': '${nearLng - 0.5},${nearLat + 0.5},${nearLng + 0.5},${nearLat - 0.5}',
    };
    final uri = Uri.https('nominatim.openstreetmap.org', '/search', params);
    final res = await _client.get(uri, headers: _headers).timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) throw http.ClientException('HTTP ${res.statusCode}', uri);
    final list = jsonDecode(utf8.decode(res.bodyBytes)) as List<dynamic>;
    return [
      for (final e in list.cast<Map<String, dynamic>>())
        PlaceResult(
          name: (e['name'] as String?)?.trim().isNotEmpty == true
              ? e['name'] as String
              : (e['display_name'] as String).split(',').first,
          address: e['display_name'] as String? ?? '',
          latitude: double.parse(e['lat'] as String),
          longitude: double.parse(e['lon'] as String),
        ),
    ];
  }
}
