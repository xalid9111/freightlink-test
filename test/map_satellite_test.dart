// Satellite pictures on the Xəritə maps (owner, 21.12.2026: "TomTom ilə
// davam et").
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/widgets/map_tiles.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    MapSatellite.testKey = null;
    MapSatellite.on.value = false;
  });

  test('TomTom satellite tiles with the build key', () {
    expect(MapSatellite.urlTemplate('k1'), 'https://api.tomtom.com/map/1/tile/sat/main/{z}/{x}/{y}.jpg?key=k1');
  });

  Widget map({required bool allow}) => MaterialApp(
        home: Scaffold(
          body: Stack(children: [
            FlutterMap(
              options: const MapOptions(initialCenter: LatLng(40.4, 49.8), initialZoom: 3),
              children: [AppTileLayer(allowSatellite: allow), AppMapAttribution(allowSatellite: allow)],
            ),
            const Align(alignment: Alignment.bottomRight, child: MapSatelliteButton(satelliteTooltip: 'Peyk', mapTooltip: 'Xəritə')),
          ]),
        ),
      );

  String url(WidgetTester t) => t.widget<TileLayer>(find.byType(TileLayer)).urlTemplate!;

  testWidgets('no key in the build: no button, the street map as before', (t) async {
    await t.pumpWidget(map(allow: true));
    expect(find.byKey(const ValueKey('map-satellite')), findsNothing);
    expect(url(t), isNot(contains('tomtom')));
  });

  testWidgets('with a key: the button switches street ↔ satellite and is remembered', (t) async {
    MapSatellite.testKey = 'k1';
    await t.pumpWidget(map(allow: true));
    await t.pump();
    expect(url(t), isNot(contains('tomtom')));
    await t.tap(find.byKey(const ValueKey('map-satellite')));
    await t.pump();
    expect(url(t), contains('api.tomtom.com/map/1/tile/sat'));
    expect((await SharedPreferences.getInstance()).getBool(MapSatellite.prefKey), isTrue);
    await t.tap(find.byKey(const ValueKey('map-satellite')));
    await t.pump();
    expect(url(t), isNot(contains('tomtom')));
  });

  testWidgets('other maps never show satellite', (t) async {
    MapSatellite.testKey = 'k1';
    MapSatellite.on.value = true;
    await t.pumpWidget(map(allow: false));
    expect(url(t), isNot(contains('tomtom')));
  });

  test('only the three Xəritə maps allow it; the key comes from the build secret', () {
    for (final f in ['lib/features/tirpark/presentation/tir_park_screen.dart', 'lib/features/services/presentation/services_map_screen.dart']) {
      final src = File(f).readAsStringSync();
      expect(src, contains('const AppTileLayer(allowSatellite: true),'), reason: f);
      expect(src, contains("MapSatelliteButton(satelliteTooltip: s.t('map_satellite'), mapTooltip: s.t('map_street')),"), reason: f);
    }
    for (final f in ['lib/features/tirpark/presentation/tir_park_manage.dart', 'lib/features/cargo/presentation/widgets/cargo_route_map.dart']) {
      expect(File(f).readAsStringSync().contains('allowSatellite'), isFalse, reason: f);
    }
    final deploy = File('.github/workflows/deploy.yml').readAsStringSync();
    expect(deploy, contains(r'--dart-define=TOMTOM_KEY=${{ secrets.TOMTOM_KEY }}'));
    expect(deploy, contains('branches: [main]'));
  });
}
