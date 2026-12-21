// Switching Parklar / Servislər / Mağazalar keeps the map where it stood
// (owner, 21.12.2026: "peyk görüntüsü açıq vəziyyətdə … keçid etdikdə ekran
// qaralır 3-4 saniyə"): the next map opens at the same place and zoom, so the
// tiles already loaded come from memory.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/widgets/map_camera_memory.dart';
import 'package:latlong2/latlong.dart';

void main() {
  setUp(MapCameraMemory.forget);

  testWidgets('the map remembers where it stood; the next map opens there', (t) async {
    expect(MapCameraMemory.known, isFalse);
    final ctrl = MapController();
    await t.pumpWidget(MaterialApp(
      home: FlutterMap(
        mapController: ctrl,
        options: MapOptions(
          initialCenter: MapCameraMemory.center ?? const LatLng(40.4, 49.8),
          initialZoom: MapCameraMemory.zoom ?? 10,
          onPositionChanged: (camera, _) => MapCameraMemory.keep(camera),
        ),
        children: const [],
      ),
    ));
    ctrl.move(const LatLng(40.37, 49.95), 14);
    await t.pump();
    expect(MapCameraMemory.known, isTrue);
    expect(MapCameraMemory.center!.latitude, closeTo(40.37, 1e-6));
    expect(MapCameraMemory.zoom, 14);

    // The other pill's map.
    final next = MapController();
    await t.pumpWidget(MaterialApp(
      home: FlutterMap(
        key: const ValueKey('next'),
        mapController: next,
        options: MapOptions(
          initialCenter: MapCameraMemory.center ?? const LatLng(40.4, 49.8),
          initialZoom: MapCameraMemory.zoom ?? 11,
        ),
        children: const [],
      ),
    ));
    await t.pump();
    expect(next.camera.center.latitude, closeTo(40.37, 1e-6));
    expect(next.camera.zoom, 14);
  });

  test('both Xəritə maps start from the memory, the same my-place zoom, no jump when opened from the other', () {
    expect(kMyPlaceZoom, 12);
    final park = File('lib/features/tirpark/presentation/tir_park_screen.dart').readAsStringSync();
    final svc = File('lib/features/services/presentation/services_map_screen.dart').readAsStringSync();
    for (final src in [park, svc]) {
      expect(src, contains('final bool _fromMemory = MapCameraMemory.known;'));
      expect(src, contains('MapCameraMemory.keep(camera);'));
      expect(src, contains('if (initial && _fromMemory) return;'));
      expect(src.contains('initialZoom: MapCameraMemory.zoom ??'), isTrue);
    }
    expect(park, contains('LatLng _center = MapCameraMemory.center ?? kDefaultServiceCenter;'));
    expect(park, contains('_move(p, kMyPlaceZoom);'));
    expect(park, contains('if (me != null && !_fromMemory) _move(me, kMyPlaceZoom);'));
    expect(svc, contains('initialCenter: MapCameraMemory.center ?? LatLng(_query.lat, _query.lng),'));
    expect(svc, contains('_moveMap(p, kMyPlaceZoom);'));
    expect(svc, contains('if (p != null && !_fromMemory) _moveMap(p, kMyPlaceZoom);'));
  });
}
