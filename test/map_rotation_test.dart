// The Xəritə maps turn with two fingers (owner, 22.12.2026, "kompas düyməsi
// ilə birlikdə"): only Parklar, Servislər and Mağazalar; pins stay upright;
// a pinch zooms unless the fingers clearly turn first; the compass shows
// only while the map is turned and turns it back to north.
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/widgets/map_camera_memory.dart';
import 'package:freightlink/core/widgets/map_rotation.dart';
import 'package:latlong2/latlong.dart';

void main() {
  test('turned or not', () {
    expect(mapIsTurned(0), isFalse);
    expect(mapIsTurned(0.3), isFalse);
    expect(mapIsTurned(-0.3), isFalse);
    expect(mapIsTurned(360), isFalse);
    expect(mapIsTurned(15), isTrue);
    expect(mapIsTurned(-90), isTrue);
  });

  test('pinch and turn race, turn needs 20°', () {
    expect(kTurnableMapInteraction.flags & InteractiveFlag.rotate, InteractiveFlag.rotate);
    expect(kTurnableMapInteraction.enableMultiFingerGestureRace, isTrue);
    expect(kTurnableMapInteraction.rotationThreshold, 20);
  });

  test('only the Xəritə maps turn; their pins stay upright', () {
    for (final f in ['lib/features/tirpark/presentation/tir_park_screen.dart', 'lib/features/services/presentation/services_map_screen.dart']) {
      final src = File(f).readAsStringSync();
      expect(src, contains('interactionOptions: kTurnableMapInteraction'), reason: f);
      expect(src, contains('initialRotation: MapCameraMemory.rotation ?? 0'), reason: f);
      expect(src, contains("child: MapCompassButton(controller: _map, tooltip: s.t('map_north'))"), reason: f);
      expect(src, isNot(contains('MarkerLayer(markers')), reason: '$f: every pin layer keeps pins upright');
    }
    for (final f in [
      'lib/features/cargo/presentation/widgets/cargo_route_map.dart',
      'lib/features/services/presentation/service_edit_screen.dart',
      'lib/features/market/presentation/market_edit_screen.dart',
      'lib/features/tirpark/presentation/tir_park_manage.dart',
      'lib/features/admin/presentation/admin_services_page.dart',
    ]) {
      expect(File(f).readAsStringSync(), contains('~InteractiveFlag.rotate'), reason: '$f stays unturned');
    }
  });

  test('the camera memory keeps the turn', () {
    MapCameraMemory.forget();
    expect(MapCameraMemory.rotation, isNull);
    final cam = MapCamera.initialCamera(const MapOptions(initialCenter: LatLng(40.4, 49.8), initialZoom: 12, initialRotation: 30));
    MapCameraMemory.keep(cam);
    expect(MapCameraMemory.rotation, 30);
    MapCameraMemory.forget();
    expect(MapCameraMemory.rotation, isNull);
  });

  testWidgets('compass: always shown, turns with the map, a tap turns back', (t) async {
    final ctrl = MapController();
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Stack(children: [
          FlutterMap(mapController: ctrl, options: const MapOptions(initialCenter: LatLng(40.4, 49.8), initialZoom: 10), children: const []),
          Align(alignment: Alignment.topRight, child: MapCompassButton(controller: ctrl, tooltip: 'north')),
        ]),
      ),
    ));
    await t.pump();
    CompassPainter painter() => t.widget<CustomPaint>(find.descendant(of: find.byKey(const ValueKey('map-compass')), matching: find.byType(CustomPaint))).painter! as CompassPainter;
    expect(find.byKey(const ValueKey('map-compass')), findsOneWidget);
    expect(painter().rotation, 0);
    expect(t.getSize(find.byKey(const ValueKey('map-compass'))), const Size(46, 46));
    ctrl.rotate(45);
    await t.pump();
    expect(painter().rotation, 45);
    await t.tap(find.byKey(const ValueKey('map-compass')));
    await t.pump();
    expect(ctrl.camera.rotation, 0);
    expect(find.byKey(const ValueKey('map-compass')), findsOneWidget);
    expect(painter().rotation, 0);
  });

  test('compass under the filter on every Xəritə map, not in the bottom buttons', () {
    for (final f in ['lib/features/tirpark/presentation/tir_park_screen.dart', 'lib/features/services/presentation/services_map_screen.dart']) {
      final src = File(f).readAsStringSync();
      final compass = src.indexOf('MapCompassButton(');
      expect(compass, greaterThan(src.indexOf('ParksServicesSwitch(')), reason: f);
      expect(compass, lessThan(src.indexOf('MapSatelliteButton(')), reason: f);
      expect('MapCompassButton('.allMatches(src).length, 1, reason: f);
    }
  });

  Future<MapController> mapWith(WidgetTester t) async {
    final ctrl = MapController();
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: FlutterMap(
          mapController: ctrl,
          options: const MapOptions(initialCenter: LatLng(40.4, 49.8), initialZoom: 10, interactionOptions: kTurnableMapInteraction),
          children: const [],
        ),
      ),
    ));
    await t.pump();
    return ctrl;
  }

  Future<void> twoFingers(WidgetTester t, Offset Function(int i, int finger) at) async {
    final a = await t.startGesture(at(0, 0), pointer: 1);
    final b = await t.startGesture(at(0, 1), pointer: 2);
    for (var i = 1; i <= 20; i++) {
      await a.moveTo(at(i, 0));
      await b.moveTo(at(i, 1));
      await t.pump(const Duration(milliseconds: 16));
    }
    await a.up();
    await b.up();
    await t.pumpAndSettle();
  }

  testWidgets('two fingers turning: the map turns', (t) async {
    final ctrl = await mapWith(t);
    const c = Offset(400, 300);
    await twoFingers(t, (i, f) {
      final ang = (70 * math.pi / 180) * i / 20 + (f == 0 ? 0 : math.pi);
      return c + Offset(math.cos(ang), math.sin(ang)) * 100;
    });
    expect(mapIsTurned(ctrl.camera.rotation), isTrue);
  });

  testWidgets('two fingers spreading: zooms, never turns', (t) async {
    final ctrl = await mapWith(t);
    const c = Offset(400, 300);
    await twoFingers(t, (i, f) => c + Offset((f == 0 ? -1 : 1) * (60 + i * 6.0), 0));
    expect(ctrl.camera.zoom, greaterThan(10));
    expect(ctrl.camera.rotation, 0);
  });
}
