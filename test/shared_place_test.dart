import 'package:flutter_test/flutter_test.dart';
import 'package:location_based_reminder/features/location/domain/shared_place.dart';

void main() {
  const parser = SharedPlaceParser();

  test('full Google Maps place link with !3d!4d', () {
    final p = parser.parse(
      'https://www.google.com/maps/place/Dhaka+University/@23.7340,90.3900,17z/data=!3m1!4b1!4m6!3m5!1s0x0:0x0!8m2!3d23.7344!4d90.3928',
    );
    expect(p.latitude, closeTo(23.7344, 1e-6));
    expect(p.longitude, closeTo(90.3928, 1e-6));
    expect(p.name, 'Dhaka University');
  });

  test('query link', () {
    final p = parser.parse('https://maps.google.com/?q=23.8103,90.4125');
    expect(p.hasCoordinates, isTrue);
    expect(p.latitude, closeTo(23.8103, 1e-6));
  });

  test('geo: URI', () {
    final p = parser.parse('geo:51.5007,-0.1246?z=17');
    expect(p.latitude, closeTo(51.5007, 1e-6));
    expect(p.longitude, closeTo(-0.1246, 1e-6));
  });

  test('name on the first line, short link below (needs resolving)', () {
    final p = parser.parse('Star Kabab & Restaurant\nhttps://maps.app.goo.gl/AbCdEf123');
    expect(p.name, 'Star Kabab & Restaurant');
    expect(p.hasCoordinates, isFalse);
    expect(p.url, 'https://maps.app.goo.gl/AbCdEf123');
  });

  test('plain coordinates', () {
    final p = parser.parse('Meet here: 23.7806, 90.2794 ');
    expect(p.latitude, closeTo(23.7806, 1e-6));
  });

  test('nonsense gives nothing', () {
    final p = parser.parse('hello world');
    expect(p.hasCoordinates, isFalse);
  });
}
