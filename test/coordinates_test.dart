// A coordinate pasted from Google Maps into a map search goes to that exact
// point (owner, 21.12.2026: "konum başqa yeri seçir").
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/utils/coordinates.dart';
import 'package:freightlink/features/services/presentation/service_search_logic.dart';
import 'package:freightlink/features/services/presentation/services_providers.dart';

void main() {
  void near((double, double)? p, double lat, double lng) {
    expect(p, isNotNull);
    expect(p!.$1, closeTo(lat, 1e-5));
    expect(p.$2, closeTo(lng, 1e-5));
  }

  test('Google Maps decimal forms', () {
    near(parseCoordinates('40.4293, 49.7681'), 40.4293, 49.7681);
    near(parseCoordinates('  40.429301,49.768123 '), 40.429301, 49.768123);
    near(parseCoordinates('40.4293 49.7681'), 40.4293, 49.7681);
    near(parseCoordinates('40.4293; 49.7681'), 40.4293, 49.7681);
    near(parseCoordinates('(40.4293, 49.7681)'), 40.4293, 49.7681);
    near(parseCoordinates('-33.8688, 151.2093'), -33.8688, 151.2093);
    near(parseCoordinates('40,4293 49,7681'), 40.4293, 49.7681);
    near(parseCoordinates('40,4293, 49,7681'), 40.4293, 49.7681);
    near(parseCoordinates('40,4293;49,7681'), 40.4293, 49.7681);
  });

  test('degrees, minutes, seconds', () {
    near(parseCoordinates('40°25\'45.5"N 49°46\'05.2"E'), 40 + 25 / 60 + 45.5 / 3600, 49 + 46 / 60 + 5.2 / 3600);
    near(parseCoordinates('40°25′45.5″N, 49°46′05.2″E'), 40 + 25 / 60 + 45.5 / 3600, 49 + 46 / 60 + 5.2 / 3600);
    near(parseCoordinates('33°52\'S 151°12\'E'), -(33 + 52 / 60), 151 + 12 / 60);
    near(parseCoordinates('49°46\'05.2"E 40°25\'45.5"N'), 40 + 25 / 60 + 45.5 / 3600, 49 + 46 / 60 + 5.2 / 3600);
  });

  test('full Google Maps links', () {
    near(parseCoordinates('https://www.google.com/maps/place/Xırdalan/@40.448,49.75,15z/data=!3m1!4b1!4m6!3m5!1s0x0:0x0!8m2!3d40.4293!4d49.7681'), 40.4293, 49.7681);
    near(parseCoordinates('https://maps.google.com/?q=40.4293,49.7681'), 40.4293, 49.7681);
    near(parseCoordinates('https://www.google.com/maps/search/?api=1&query=40.4293%2C49.7681'), 40.4293, 49.7681);
    near(parseCoordinates('https://www.google.com/maps/@40.4293,49.7681,17z'), 40.4293, 49.7681);
  });

  test('not a coordinate: names, addresses, wrong numbers', () {
    for (final t in ['Bakı', 'Xırdalan', '28 May 12', 'M1 yolu 25', 'https://maps.app.goo.gl/AbCdEf123', '95.1, 49.7', '40.4, 190.2', '0.0, 0.0', '40.4293', '']) {
      expect(parseCoordinates(t), isNull, reason: t);
    }
    expect(looksLikeCoordinates('95.1, 49.7'), isTrue);
    expect(looksLikeCoordinates('40.4293, 49.7681'), isTrue);
    expect(looksLikeCoordinates('Bakı'), isFalse);
    expect(looksLikeCoordinates('28 May 12'), isFalse);
  });

  test('a coordinate suggestion opens at street level', () {
    final s = coordinateSuggestion('40.429301, 49.768123')!;
    expect(s.lat, closeTo(40.429301, 1e-9));
    expect(s.lng, closeTo(49.768123, 1e-9));
    expect(s.title, '40.429301, 49.768123');
    expect(placeZoom(s.osmClass, s.osmType), kCoordinateZoom);
    expect(coordinateSuggestion('Bakı'), isNull);
  });

  test('both map searches check the coordinate before the address service', () {
    final park = File('lib/features/tirpark/presentation/tir_park_screen.dart').readAsStringSync();
    final i = park.indexOf('final c = parseCoordinates(q);');
    expect(i, greaterThan(0));
    expect(i, lessThan(park.indexOf('ref.read(geoServiceProvider).geocode(q)')));
    expect(park, contains('_move(p, kCoordinateZoom);'));
    final svc = File('lib/features/services/presentation/services_map_screen.dart').readAsStringSync();
    expect(svc, contains('final c = coordinateSuggestion(key.q);'));
    final prov = File('lib/features/services/presentation/services_providers.dart').readAsStringSync();
    final j = prov.indexOf('final c = coordinateSuggestion(q);');
    expect(j, greaterThan(0));
    expect(j, lessThan(prov.indexOf('ref.read(geoServiceProvider).searchPlaces(q, lang: key.lang)')));
  });
}
