/// Kinds of place a reminder can wait for ("any pharmacy"). [types] are the
/// Google Places types that count as that kind.
enum PlaceCategory {
  grocery(['grocery_store', 'supermarket']),
  pharmacy(['pharmacy', 'drugstore']),
  school(['school', 'primary_school', 'secondary_school']),
  busStop(['bus_stop', 'bus_station']),
  atm(['atm']),
  bank(['bank']),
  hospital(['hospital']),
  fuel(['gas_station']),
  restaurant(['restaurant']),
  cafe(['cafe']),
  mosque(['mosque']),
  postOffice(['post_office']),
  park(['park']);

  const PlaceCategory(this.types);
  final List<String> types;
}

/// One place of some kind, found near the user.
class NearbyPlace {
  const NearbyPlace({required this.name, required this.latitude, required this.longitude});

  final String name;
  final double latitude;
  final double longitude;

  Map<String, Object> toJson() => {'n': name, 'a': latitude, 'o': longitude};

  factory NearbyPlace.fromJson(Map<String, dynamic> j) => NearbyPlace(
        name: j['n'] as String? ?? '',
        latitude: (j['a'] as num).toDouble(),
        longitude: (j['o'] as num).toDouble(),
      );
}
