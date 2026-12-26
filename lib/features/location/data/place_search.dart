import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../domain/place_category.dart';

/// A place with coordinates, ready to put on the map.
class PlaceResult {
  const PlaceResult({required this.name, required this.address, required this.latitude, required this.longitude});

  final String name;
  final String address;
  final double latitude;
  final double longitude;
}

/// A search-as-you-type suggestion. It has no coordinates until it is picked
/// (see [PlaceSearch.details]), which keeps typing cheap.
class PlaceSuggestion {
  const PlaceSuggestion({required this.placeId, required this.name, required this.address});

  final String placeId;
  final String name;
  final String address;
}

/// The Maps key plus what Google checks on an Android-restricted key.
class MapsCredentials {
  const MapsCredentials({required this.key, required this.package, required this.cert});

  final String key;
  final String package;
  final String cert;

  bool get isUsable => key.isNotEmpty;
}

/// Google answered but refused the request (key restriction, quota, ...), or
/// the build has no key. Not a connection problem.
class PlaceSearchRejected implements Exception {
  const PlaceSearchRejected(this.message);

  final String message;

  @override
  String toString() => 'PlaceSearchRejected: $message';
}

/// Place search with Google Places API (New).
///
/// Typing asks for suggestions in a session (one session token per search
/// box use); picking one fetches its coordinates with the same token, so
/// Google bills the whole session as one Place Details call. [search] is
/// a one-shot text search, used to find a place shared as a name.
///
/// Needs internet; callers fall back to tapping the map when it fails.
class PlaceSearch {
  PlaceSearch({http.Client? client, Future<MapsCredentials> Function()? credentials})
      : _client = client ?? http.Client(),
        _loadCredentials = credentials ?? _nativeCredentials;

  final http.Client _client;
  final Future<MapsCredentials> Function() _loadCredentials;
  Future<MapsCredentials>? _credentials;

  static const _host = 'places.googleapis.com';
  static const _timeout = Duration(seconds: 10);

  static Future<MapsCredentials> _nativeCredentials() async {
    final m = await const MethodChannel('lbr/native').invokeMapMethod<String, String>('mapsCredentials') ?? const {};
    return MapsCredentials(key: m['key'] ?? '', package: m['package'] ?? '', cert: m['cert'] ?? '');
  }

  Future<Map<String, String>> _headers(String fieldMask) async {
    final c = await (_credentials ??= _loadCredentials());
    if (!c.isUsable) throw const PlaceSearchRejected('No Maps API key (MAPS_API_KEY in android/local.properties)');
    return {
      'Content-Type': 'application/json',
      'X-Goog-Api-Key': c.key,
      'X-Goog-FieldMask': fieldMask,
      if (c.package.isNotEmpty) 'X-Android-Package': c.package,
      if (c.cert.isNotEmpty) 'X-Android-Cert': c.cert,
    };
  }

  static String _lang(String language) => language == 'bn' ? 'bn' : 'en';

  Map<String, dynamic> _decode(http.Response res) {
    if (res.statusCode != 200) {
      throw PlaceSearchRejected('HTTP ${res.statusCode}: ${utf8.decode(res.bodyBytes)}');
    }
    return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  }

  /// Suggestions while typing. Throws on network or key failure.
  Future<List<PlaceSuggestion>> suggest(
    String query, {
    required String sessionToken,
    String language = 'en',
    double? nearLat,
    double? nearLng,
  }) async {
    final q = query.trim();
    if (q.length < 3) return const [];
    final uri = Uri.https(_host, '/v1/places:autocomplete');
    final body = {
      'input': q,
      'sessionToken': sessionToken,
      'languageCode': _lang(language),
      if (nearLat != null && nearLng != null)
        // Prefer places near the user without excluding the rest.
        'locationBias': {
          'circle': {
            'center': {'latitude': nearLat, 'longitude': nearLng},
            'radius': 50000.0,
          },
        },
    };
    final res = await _client
        .post(uri, headers: await _headers('*'), body: jsonEncode(body))
        .timeout(_timeout);
    final list = (_decode(res)['suggestions'] as List<dynamic>?) ?? const [];
    return [
      for (final s in list.cast<Map<String, dynamic>>())
        if (s['placePrediction'] case final Map<String, dynamic> p)
          PlaceSuggestion(
            placeId: p['placeId'] as String,
            name: _text(p['structuredFormat']?['mainText']) ?? _text(p['text']) ?? '',
            address: _text(p['structuredFormat']?['secondaryText']) ?? '',
          ),
    ];
  }

  /// Coordinates for a picked suggestion; ends the session.
  Future<PlaceResult> details(PlaceSuggestion s, {required String sessionToken, String language = 'en'}) async {
    final uri = Uri.https(_host, '/v1/places/${s.placeId}', {
      'sessionToken': sessionToken,
      'languageCode': _lang(language),
    });
    final res = await _client
        .get(uri, headers: await _headers('displayName,formattedAddress,location'))
        .timeout(_timeout);
    return _place(_decode(res), fallbackName: s.name, fallbackAddress: s.address);
  }

  /// One-shot search by text. Throws on network or key failure.
  Future<List<PlaceResult>> search(String query, {String language = 'en', double? nearLat, double? nearLng}) async {
    final q = query.trim();
    if (q.length < 3) return const [];
    final uri = Uri.https(_host, '/v1/places:searchText');
    final body = {
      'textQuery': q,
      'languageCode': _lang(language),
      'pageSize': 5,
      if (nearLat != null && nearLng != null)
        'locationBias': {
          'circle': {
            'center': {'latitude': nearLat, 'longitude': nearLng},
            'radius': 50000.0,
          },
        },
    };
    final res = await _client
        .post(
          uri,
          headers: await _headers('places.displayName,places.formattedAddress,places.location'),
          body: jsonEncode(body),
        )
        .timeout(_timeout);
    final list = (_decode(res)['places'] as List<dynamic>?) ?? const [];
    return [for (final p in list.cast<Map<String, dynamic>>()) _place(p)];
  }

  /// Most results Google returns for one [nearby] call.
  static const nearbyLimit = 20;

  /// Places of the given Google [types] around a position, closest first.
  /// Throws on network or key failure.
  Future<List<NearbyPlace>> nearby(
    List<String> types,
    double lat,
    double lng, {
    required double radius,
    String language = 'en',
  }) async {
    final res = await _client
        .post(
          Uri.https(_host, '/v1/places:searchNearby'),
          headers: await _headers('places.displayName,places.location'),
          body: jsonEncode({
            'includedTypes': types,
            'maxResultCount': nearbyLimit,
            'rankPreference': 'DISTANCE',
            'languageCode': _lang(language),
            'locationRestriction': {
              'circle': {
                'center': {'latitude': lat, 'longitude': lng},
                'radius': radius,
              },
            },
          }),
        )
        .timeout(_timeout);
    final list = (_decode(res)['places'] as List<dynamic>?) ?? const [];
    return [
      for (final p in list.cast<Map<String, dynamic>>())
        if (p['location'] case {'latitude': final num a, 'longitude': final num o})
          NearbyPlace(name: _text(p['displayName']) ?? '', latitude: a.toDouble(), longitude: o.toDouble()),
    ];
  }

  static PlaceResult _place(Map<String, dynamic> p, {String fallbackName = '', String fallbackAddress = ''}) {
    final loc = p['location'] as Map<String, dynamic>;
    final address = p['formattedAddress'] as String? ?? fallbackAddress;
    return PlaceResult(
      name: _text(p['displayName']) ?? (fallbackName.isNotEmpty ? fallbackName : address.split(',').first),
      address: address,
      latitude: (loc['latitude'] as num).toDouble(),
      longitude: (loc['longitude'] as num).toDouble(),
    );
  }

  static String? _text(Object? o) {
    final t = o is Map ? o['text'] as String? : null;
    return (t == null || t.trim().isEmpty) ? null : t;
  }
}
