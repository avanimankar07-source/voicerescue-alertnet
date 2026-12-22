import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:voicerescue/services/alertnet_service.dart';
import 'package:voicerescue/services/geocoder_service.dart';
import 'package:voicerescue/services/haversine.dart';
import 'package:voicerescue/services/place_matcher.dart';

void main() {
  test('haversineDistanceKm returns ~0 for same point', () {
    final km = haversineDistanceKm(
      lat1: 18.5204,
      lng1: 73.8567,
      lat2: 18.5204,
      lng2: 73.8567,
    );
    expect(km, lessThan(0.001));
  });

  test('haversineDistanceKm approximates Pune-Mumbai distance', () {
    final km = haversineDistanceKm(
      lat1: 18.5204,
      lng1: 73.8567,
      lat2: 19.0760,
      lng2: 72.8777,
    );
    expect(km, inInclusiveRange(115, 130));
  });

  test('AlertNet excludes opted-out subscribers even inside 5 km', () {
    final matches = AlertNetService.findMatches(
      centerLat: PlaceMatcher.demoCenterLat,
      centerLng: PlaceMatcher.demoCenterLng,
    );
    final optedOut = matches.firstWhere((m) => m.subscriber.id == 'SUB-104');
    expect(optedOut.withinRadius, isTrue);
    expect(optedOut.subscriber.optedIn, isFalse);
    expect(optedOut.eligibleToReceive, isFalse);
  });

  test('AlertNet excludes subscribers outside 5 km', () {
    final matches = AlertNetService.findMatches(
      centerLat: PlaceMatcher.demoCenterLat,
      centerLng: PlaceMatcher.demoCenterLng,
    );
    final far = matches.firstWhere((m) => m.subscriber.id == 'SUB-108');
    expect(far.distanceKm, greaterThan(5.0));
    expect(far.eligibleToReceive, isFalse);
  });

  test('AlertNet privacy guard flags phone numbers and survivor details', () {
    final warnings = AlertNetService.checkPrivacy(
      'My grandfather is unconscious, call 9876543210.',
    );
    expect(warnings, isNotEmpty);
    expect(warnings.length, greaterThanOrEqualTo(2));

    final clean = AlertNetService.checkPrivacy(
      'Flooding reported near Shivajinagar Bridge. Avoid low-lying roads.',
    );
    expect(clean, isEmpty);
  });

  test('PlaceMatcher warns when GPS and named place disagree', () {
    final res = PlaceMatcher.resolve(
      gpsLat: 18.5913, // Hinjewadi
      gpsLng: 73.7389,
      namedLocationText: 'Pune Railway Station',
    );
    expect(res.locationSource, 'gps');
    expect(res.warning, isNotNull);
    expect(res.warning!.toLowerCase(), contains('mismatch'));
  });

  test('PlaceMatcher prefers specific alias over generic word', () {
    final match = PlaceMatcher.matchPlace('Near Howrah Bridge');
    expect(match, isNotNull);
    expect(match!.name, 'Howrah Bridge, Kolkata');
  });

  test('PlaceMatcher recognises expanded Indian cities in English and Hindi', () {
    expect(PlaceMatcher.matchPlace('Kochi')?.name, 'Kochi');
    expect(PlaceMatcher.matchPlace('चेन्नई')?.name, 'Chennai Central');
    expect(PlaceMatcher.matchPlace('Hadapsar')?.name, 'Hadapsar');
  });

  test('GeocoderService parses Nominatim JSON and fails gracefully offline', () async {
    final okClient = MockClient(
      (_) async => http.Response(
        '[{"lat":"18.5362","lon":"73.8940","display_name":"Koregaon Park, Pune, India"}]',
        200,
      ),
    );
    final okPlace = await GeocoderService(client: okClient).lookupOnline('Koregaon Park');
    expect(okPlace, isNotNull);
    expect(okPlace!.name, 'Koregaon Park');
    expect(okPlace.lat, closeTo(18.5362, 0.0001));
    expect(okPlace.lng, closeTo(73.8940, 0.0001));

    final failClient = MockClient((_) async => throw Exception('No internet'));
    final failPlace = await GeocoderService(client: failClient).lookupOnline('Koregaon Park');
    expect(failPlace, isNull);
  });
}
