// GPS result → what the Services map says. Pure logic (no Flutter widgets),
// unit-tested in test/gps_logic_test.dart.
import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:geolocator/geolocator.dart';

/// [approximate] = no GPS fix (computers): city-level position from the
/// internet connection, so the map still opens where the user is.
enum GpsState { idle, locating, ok, approximate, denied, unavailable, systemOff }

/// State after asking for the position failed with [error].
/// [permissionNow] = the browser / app permission read right after the
/// failure (null if it could not be read).
///
/// "Permission denied" while the permission itself is granted means the
/// device's own location service is off (e.g. Windows → Privacy →
/// Location): the user DID allow it, so we must not say "not allowed".
GpsState gpsStateForError(Object error, LocationPermission? permissionNow) {
  final granted = permissionNow == LocationPermission.whileInUse || permissionNow == LocationPermission.always;
  if (error is PermissionDeniedException) return granted ? GpsState.systemOff : GpsState.denied;
  if (error is PositionUpdateException || error is LocationServiceDisabledException) {
    return granted ? GpsState.systemOff : GpsState.unavailable;
  }
  if (error is TimeoutException) return GpsState.unavailable; // slow / indoors
  final s = error.toString().toLowerCase();
  if (s.contains('denied') || s.contains('permission')) return granted ? GpsState.systemOff : GpsState.denied;
  return GpsState.unavailable;
}

/// A fix this close (metres) counts as the real place; a coarser first
/// answer is refined for [kGpsRefineFor] (owner, 20.12.2026: "konum düzgün
/// göstərsin").
const kGpsGoodMetres = 60.0;
const kGpsRefineFor = Duration(seconds: 30);

/// What the browser / phone is asked. On the web NO timeLimit is passed:
/// geolocator_web 4.1.4 hands it to the browser in MICROseconds (15 s →
/// 15 000 000 ms ≈ 4 h), so the browser never gave up and the app's own
/// timeout did; the caller's `.timeout` is the limit. A position up to 30 s
/// old (precise) / 5 min (coarse) is taken at once instead of a new search.
LocationSettings gpsSettings({required bool precise, bool watch = false, bool web = kIsWeb}) {
  final accuracy = precise ? LocationAccuracy.high : LocationAccuracy.low;
  if (web) {
    return WebSettings(
      accuracy: accuracy,
      maximumAge: watch ? Duration.zero : (precise ? const Duration(seconds: 30) : const Duration(minutes: 5)),
    );
  }
  if (watch) return LocationSettings(accuracy: accuracy);
  return LocationSettings(accuracy: accuracy, timeLimit: Duration(seconds: precise ? 15 : 10));
}

/// Text shown in the banner for a GPS problem (null = no banner).
String? gpsMessageKey(GpsState s) => switch (s) {
      GpsState.denied => 'svc_gps_denied',
      GpsState.unavailable => 'svc_gps_unavailable',
      GpsState.systemOff => 'svc_gps_system_off',
      GpsState.approximate => 'svc_gps_approx',
      _ => null,
    };

/// Free, key-less "where is this internet connection" services, asked only
/// on the web after the browser could not give a position (computers
/// without GPS / Wi-Fi). City level; nothing is stored.
const ipGeoUrls = ['https://get.geojs.io/v1/ip/geo.json', 'https://ipwho.is/'];

/// (lat, lng) from an IP-geo reply, or null when it has none / is invalid.
(double, double)? parseIpGeo(Object? json) {
  if (json is! Map) return null;
  if (json['success'] == false) return null;
  double? d(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
  final lat = d(json['latitude']);
  final lng = d(json['longitude']);
  if (lat == null || lng == null) return null;
  if (lat.abs() > 90 || lng.abs() > 180 || (lat == 0 && lng == 0)) return null;
  return (lat, lng);
}
