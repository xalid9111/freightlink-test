import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

/// "My place" zoom on the Xəritə maps — Parklar, Servislər and Mağazalar
/// alike (owner, 21.12.2026; Parklar used 11, Servislər / Mağazalar 12).
const kMyPlaceZoom = 12.0;

/// Where the Xəritə map stood last in this visit (owner, 21.12.2026: "peyk
/// görüntüsü açıq vəziyyətdə Parklar, Servislər, Mağazalar arasında keçid
/// etdikdə ekran qaralır"). Each pill is its own page with its own map; the
/// next one opens exactly here, so the tiles already loaded (satellite too)
/// come from memory instead of a second download at another place / zoom.
class MapCameraMemory {
  MapCameraMemory._();

  static LatLng? center;
  static double? zoom;

  /// How far the map is turned (degrees; owner, 22.12.2026: two fingers).
  static double? rotation;

  static bool get known => center != null && zoom != null;

  static void keep(MapCamera camera) {
    center = camera.center;
    zoom = camera.zoom;
    rotation = camera.rotation;
  }

  /// Tests only.
  static void forget() {
    center = null;
    zoom = null;
    rotation = null;
  }
}
