/// A place pulled out of text shared from Google Maps (or anything else).
class SharedPlace {
  const SharedPlace({this.name = '', this.address = '', this.latitude, this.longitude, this.url});

  final String name;
  final String address;
  final double? latitude;
  final double? longitude;

  /// A link that may still need resolving (e.g. maps.app.goo.gl).
  final String? url;

  bool get hasCoordinates => latitude != null && longitude != null;

  SharedPlace withCoordinates(double lat, double lng, {String? name}) => SharedPlace(
        name: this.name.isNotEmpty ? this.name : (name ?? ''),
        address: address,
        latitude: lat,
        longitude: lng,
        url: url,
      );
}

/// Reads place names and coordinates from shared text and Maps URLs.
/// Pure string work, no network (see SharedPlaceResolver for short links).
class SharedPlaceParser {
  const SharedPlaceParser();

  static final _url = RegExp(r'https?://\S+');
  static final _num = r'(-?\d{1,3}\.\d+)';

  // Most precise first: the place pin, then query/geo forms, then the camera.
  static final _patterns = <RegExp>[
    RegExp('!3d$_num!4d$_num'),
    RegExp('[?&](?:q|query|ll|destination|daddr|center)=(?:loc:)?$_num(?:,|%2C)\\s*\\+?$_num'),
    RegExp('geo:$_num,$_num'),
    RegExp('/search/$_num,\\+?$_num'),
    RegExp('@$_num,$_num'),
  ];
  static final _plainPair = RegExp('(?:^|\\s)$_num\\s*,\\s*$_num(?:\\s|\$)');
  static final _placePath = RegExp(r'/maps/place/([^/@?]+)');

  SharedPlace parse(String text) {
    final urls = _url.allMatches(text).map((m) => m[0]!).toList();
    final lines = text
        .split(RegExp(r'[\r\n]+'))
        .map((l) => l.replaceAll(_url, '').trim())
        .where((l) => l.isNotEmpty)
        .toList();

    double? lat, lng;
    for (final source in [...urls, text]) {
      final c = coordinates(source);
      if (c != null) {
        (lat, lng) = c;
        break;
      }
    }
    if (lat == null) {
      final m = _plainPair.firstMatch(text);
      if (m != null && _valid(double.parse(m[1]!), double.parse(m[2]!))) {
        lat = double.parse(m[1]!);
        lng = double.parse(m[2]!);
      }
    }

    var name = lines.isNotEmpty ? lines.first : '';
    if (_plainPair.hasMatch(' $name ')) name = '';
    if (name.isEmpty) {
      for (final u in urls) {
        final n = nameFromUrl(u);
        if (n.isNotEmpty) {
          name = n;
          break;
        }
      }
    }
    return SharedPlace(
      name: name,
      address: lines.length > 1 ? lines.sublist(1).join(', ') : '',
      latitude: lat,
      longitude: lng,
      url: urls.isNotEmpty ? urls.first : null,
    );
  }

  /// Coordinates in a URL or text, most precise form first.
  (double, double)? coordinates(String s) {
    for (final p in _patterns) {
      final m = p.firstMatch(s);
      if (m == null) continue;
      final lat = double.parse(m[1]!), lng = double.parse(m[2]!);
      if (_valid(lat, lng)) return (lat, lng);
    }
    return null;
  }

  /// "…/maps/place/Star+Kabab/@…" → "Star Kabab"
  String nameFromUrl(String url) {
    final m = _placePath.firstMatch(url);
    if (m == null) return '';
    try {
      return Uri.decodeComponent(m[1]!.replaceAll('+', ' ')).trim();
    } catch (_) {
      return m[1]!.replaceAll('+', ' ').trim();
    }
  }

  /// Short links that only reveal coordinates after redirects.
  bool needsResolving(String url) =>
      RegExp(r'^https?://(maps\.app\.goo\.gl|goo\.gl/maps|g\.co/kgs|maps\.google\.[^/]+/\?|www\.google\.[^/]+/maps)')
          .hasMatch(url);

  static bool _valid(double lat, double lng) =>
      lat.abs() <= 90 && lng.abs() <= 180 && !(lat == 0 && lng == 0);
}
