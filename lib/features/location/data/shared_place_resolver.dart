import 'dart:io';

import 'package:flutter/foundation.dart';

import '../domain/shared_place.dart';
import 'place_search.dart';

/// Turns text shared from Google Maps into a place with coordinates.
///
/// Order: coordinates already in the text → follow the short link's
/// redirects (needs internet) → search the place name with Google Places.
/// Returns what it found; coordinates may still be missing when offline.
class SharedPlaceResolver {
  SharedPlaceResolver({PlaceSearch? search, this.parser = const SharedPlaceParser()})
      : _search = search ?? PlaceSearch();

  final SharedPlaceParser parser;
  final PlaceSearch _search;

  Future<SharedPlace> resolve(String text, {String language = 'en'}) async {
    var place = parser.parse(text);
    if (place.hasCoordinates) return place;

    final url = place.url;
    if (url != null && !kIsWeb) {
      final finalUrl = await _followRedirects(url);
      if (finalUrl != null) {
        final c = parser.coordinates(finalUrl);
        final name = parser.nameFromUrl(finalUrl);
        if (c != null) return place.withCoordinates(c.$1, c.$2, name: name);
        if (place.name.isEmpty && name.isNotEmpty) {
          place = SharedPlace(name: name, address: place.address, url: url);
        }
      }
    }

    final query = [place.name, place.address].where((s) => s.isNotEmpty).join(', ');
    if (query.isNotEmpty) {
      try {
        var hits = await _search.search(query, language: language);
        if (hits.isEmpty && place.name.isNotEmpty) {
          hits = await _search.search(place.name, language: language);
        }
        if (hits.isNotEmpty) return place.withCoordinates(hits.first.latitude, hits.first.longitude);
      } catch (e) {
        debugPrint('Place search failed: $e');
      }
    }
    return place;
  }

  /// Follows up to 8 redirects by hand and returns the last URL.
  Future<String?> _followRedirects(String start) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      var uri = Uri.parse(start);
      for (var i = 0; i < 8; i++) {
        final req = await client.getUrl(uri);
        req.followRedirects = false;
        req.headers.set(HttpHeaders.userAgentHeader, 'Mozilla/5.0 (Linux; Android) LocationReminderApp/2.0');
        final res = await req.close().timeout(const Duration(seconds: 10));
        await res.drain<void>();
        final location = res.headers.value(HttpHeaders.locationHeader);
        if (!res.isRedirect || location == null) return uri.toString();
        uri = uri.resolve(location);
        if (parser.coordinates(uri.toString()) != null) return uri.toString();
      }
      return uri.toString();
    } catch (e) {
      debugPrint('Could not resolve shared link: $e');
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
