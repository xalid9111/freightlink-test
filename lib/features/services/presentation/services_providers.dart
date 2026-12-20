import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../../../core/config/supabase_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/coordinates.dart';
import '../../../models/service_models.dart';
import '../../../services/geo_service.dart';
import '../../auth/presentation/providers/auth_providers.dart';
import '../data/services_repository.dart';
import 'gps_logic.dart';
import 'service_search_logic.dart';

export 'gps_logic.dart' show GpsState, gpsMessageKey;

/// Default centre when GPS is not available (Baku).
const kDefaultServiceCenter = LatLng(40.4093, 49.8671);

final serviceCategoriesProvider = FutureProvider<List<ServiceCategory>>((ref) {
  return ref.watch(servicesRepositoryProvider).categories();
});

final allServiceCategoriesProvider = FutureProvider<List<ServiceCategory>>((ref) {
  return ref.watch(servicesRepositoryProvider).categories(includeInactive: true);
});

/// The signed-in user's own service profile (null = none yet).
final myServiceProvider = FutureProvider<ServiceProvider?>((ref) async {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return null;
  return ref.watch(servicesRepositoryProvider).mine(uid);
});

final serviceByIdProvider = FutureProvider.family<ServiceProvider?, String>((ref, id) {
  return ref.watch(servicesRepositoryProvider).byId(id);
});

final serviceReviewsProvider = FutureProvider.family<List<ServiceReview>, String>((ref, id) {
  return ref.watch(servicesRepositoryProvider).reviews(id);
});

final serviceNearbyProvider = FutureProvider.autoDispose.family<List<ServiceProvider>, ServiceQuery>((ref, q) {
  return ref.watch(servicesRepositoryProvider).nearby(q);
});

typedef ServiceSearchKey = ({String q, String lang});

/// Universal search, services part: active + approved services anywhere
/// (not only inside the map radius), best match first, then nearest.
/// `distanceKm` = real distance from the user's GPS position, or null when
/// it is not known (no GPS / approximate position / service without a pin).
final serviceTextSearchProvider = FutureProvider.autoDispose.family<List<ServiceProvider>, ServiceSearchKey>((ref, key) async {
  final q = key.q.trim();
  if (searchTokens(q).isEmpty || q.length < 2) return const [];
  final me = ref.watch(userLocationProvider.select((l) => l.state == GpsState.ok ? l.point : null));
  // Typing debounce: a newer keystroke disposes this query → no request.
  var gone = false;
  ref.onDispose(() => gone = true);
  await Future<void>.delayed(const Duration(milliseconds: 300));
  if (gone) return const [];
  final cats = await ref.watch(serviceCategoriesProvider.future).catchError((_) => const <ServiceCategory>[]);
  final catIds = [for (final c in cats) if (categoryMatches(q, c.names.values)) c.id];
  final rows = await ref.read(servicesRepositoryProvider).search(pattern: dbPattern(q), categoryIds: catIds);
  final hits = <RankedHit<ServiceProvider>>[];
  for (final p in rows) {
    final names = [for (final c in cats) if (p.categories.contains(c.id)) ...c.names.values.whereType<String>()];
    final rank = serviceMatchRank(
      query: q,
      name: p.name,
      city: p.city,
      address: p.address,
      country: p.country,
      specialty: p.specialty,
      categoryNames: names,
    );
    if (rank == null) continue;
    final km = userDistanceKm(userLat: me?.latitude, userLng: me?.longitude, lat: p.lat, lng: p.lng);
    hits.add(RankedHit(p.copyWith(distanceKm: () => km), rank, km, p.name));
  }
  return sortHits(hits).take(30).toList();
});

/// A pasted coordinate as a search suggestion (street-level zoom), or null.
PlaceSuggestion? coordinateSuggestion(String text) {
  final c = parseCoordinates(text);
  if (c == null) return null;
  String f(double v) => v.toStringAsFixed(6).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  return PlaceSuggestion(title: '${f(c.$1)}, ${f(c.$2)}', subtitle: '', lat: c.$1, lng: c.$2, osmClass: 'coordinate', osmType: 'coordinate');
}

/// Universal search, places part: cities, districts, streets, addresses
/// in any country (OpenStreetMap), in the app language.
final placeSuggestionsProvider = FutureProvider.autoDispose.family<List<PlaceSuggestion>, ServiceSearchKey>((ref, key) async {
  final q = key.q.trim();
  if (q.length < 3) return const [];
  // A pasted coordinate: the point itself, no address service (it answered
  // with a nearby object — owner, 21.12.2026).
  final c = coordinateSuggestion(q);
  if (c != null) return [c];
  if (looksLikeCoordinates(q)) return const [];
  // Light use of the free map server: only after typing pauses.
  var gone = false;
  ref.onDispose(() => gone = true);
  await Future<void>.delayed(const Duration(milliseconds: 600));
  if (gone) return const [];
  return ref.read(geoServiceProvider).searchPlaces(q, lang: key.lang);
});

/// Service kind chosen at registration ("Usta / Servis" → individual /
/// center), kept in the auth metadata until a profile is created.
String? pendingServiceKind() {
  final meta = SupabaseConfig.client.auth.currentUser?.userMetadata;
  final k = meta?['service_kind'];
  return (k == 'individual' || k == 'center') ? k as String : null;
}

// ---- GPS -----------------------------------------------------------------

class UserLocation {
  final GpsState state;
  final LatLng? point;
  const UserLocation(this.state, this.point);
}

/// The device position, asked only when the Services tab needs it (the
/// browser shows its own permission prompt). Never stored on the server.
class UserLocationController extends StateNotifier<UserLocation> {
  UserLocationController() : super(const UserLocation(GpsState.idle, null));

  /// The search that is running now: a second call (the map's button pressed
  /// while the first search still waits for the GPS — owner's Android,
  /// 20.12.2026: "Mövqeyinizi təyin etmək olmadı" at once) waits for it
  /// instead of failing.
  Future<LatLng?>? _running;
  StreamSubscription<Position>? _refine;
  Timer? _refineStop;

  /// [allowApprox] false = only a real GPS / browser position (e.g. when
  /// the position is saved as the service's address pin).
  Future<LatLng?> locate({bool allowApprox = true}) {
    final running = _running;
    if (running != null) return running;
    final next = _locate(allowApprox: allowApprox);
    _running = next;
    next.whenComplete(() {
      if (identical(_running, next)) _running = null;
    });
    return next;
  }

  Future<LatLng?> _locate({required bool allowApprox}) async {
    _stopRefine();
    state = UserLocation(GpsState.locating, state.point);
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.deniedForever) {
        state = UserLocation(GpsState.denied, state.point);
        return null;
      }
      // Web: asking for the position shows the browser's own prompt.
      // Geolocator.requestPermission() on web reports EVERY failure (also
      // "position not found", e.g. location off in Windows) as "denied",
      // so the user saw "not allowed" right after allowing it.
      if (!kIsWeb && perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
        if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
          state = UserLocation(GpsState.denied, state.point);
          return null;
        }
      }
      Position pos;
      try {
        pos = await Geolocator.getCurrentPosition(locationSettings: gpsSettings(precise: true)).timeout(const Duration(seconds: 25));
      } on PermissionDeniedException {
        rethrow;
      } catch (_) {
        // Computers without GPS: one more try with the network position.
        pos = await Geolocator.getCurrentPosition(locationSettings: gpsSettings(precise: false)).timeout(const Duration(seconds: 15));
      }
      final p = LatLng(pos.latitude, pos.longitude);
      state = UserLocation(GpsState.ok, p);
      // A phone's first answer is often the coarse network one (hundreds of
      // metres off): keep listening a little for the real GPS fix.
      if (pos.accuracy > kGpsGoodMetres) _startRefine(pos.accuracy);
      return p;
    } catch (e) {
      LocationPermission? now;
      try {
        now = await Geolocator.checkPermission();
      } catch (_) {}
      final failed = gpsStateForError(e, now);
      // Computers often have no GPS / Wi-Fi position: open the map at the
      // city of the internet connection instead (not after a real "Block").
      if (allowApprox && kIsWeb && failed != GpsState.denied) {
        final approx = await _approxByIp();
        if (approx != null) {
          state = UserLocation(GpsState.approximate, approx);
          return approx;
        }
      }
      state = UserLocation(failed, state.point);
    }
    return null;
  }

  void _startRefine(double accuracy) {
    var best = accuracy;
    try {
      _refine = Geolocator.getPositionStream(locationSettings: gpsSettings(precise: true, watch: true)).listen(
        (pos) {
          if (pos.accuracy >= best) return;
          best = pos.accuracy;
          state = UserLocation(GpsState.ok, LatLng(pos.latitude, pos.longitude));
          if (best <= kGpsGoodMetres) _stopRefine();
        },
        onError: (_) => _stopRefine(),
        cancelOnError: true,
      );
      _refineStop = Timer(kGpsRefineFor, _stopRefine);
    } catch (_) {
      _stopRefine();
    }
  }

  void _stopRefine() {
    _refineStop?.cancel();
    _refineStop = null;
    _refine?.cancel();
    _refine = null;
  }

  @override
  void dispose() {
    _stopRefine();
    super.dispose();
  }

  static Future<LatLng?> _approxByIp() async {
    for (final url in ipGeoUrls) {
      try {
        final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 6));
        if (r.statusCode != 200) continue;
        final p = parseIpGeo(jsonDecode(r.body));
        if (p != null) return LatLng(p.$1, p.$2);
      } catch (_) {}
    }
    return null;
  }
}

final userLocationProvider = StateNotifierProvider<UserLocationController, UserLocation>((ref) => UserLocationController());

// ---- look & labels -----------------------------------------------------------

Color serviceMarkerColor(ServiceMarkerType t) => switch (t) {
      ServiceMarkerType.mobile => AppColors.accent,
      ServiceMarkerType.center => AppColors.blue,
      ServiceMarkerType.tow => const Color(0xFFFACC15),
    };

IconData serviceMarkerIcon(ServiceMarkerType t) => switch (t) {
      ServiceMarkerType.mobile => Icons.handyman,
      ServiceMarkerType.center => Icons.car_repair,
      ServiceMarkerType.tow => Icons.car_crash,
    };

String serviceMarkerLabelKey(ServiceMarkerType t) => switch (t) {
      ServiceMarkerType.mobile => 'svc_type_mobile',
      ServiceMarkerType.center => 'svc_type_center',
      ServiceMarkerType.tow => 'svc_type_tow',
    };

IconData serviceCategoryIcon(String icon) => switch (icon) {
      'truck' => Icons.local_shipping,
      'engine' => Icons.settings,
      'electrical' => Icons.electrical_services,
      'tyre' => Icons.tire_repair,
      'battery' => Icons.battery_charging_full,
      'tow' => Icons.car_crash,
      'reefer' => Icons.ac_unit,
      'roadside' => Icons.support,
      'ads' => Icons.campaign,
      'tarp' => Icons.roofing,
      'parts' => Icons.inventory_2,
      _ => Icons.build,
    };

String fmtKm(double km) => km < 1 ? '${(km * 1000).round()} m' : (km >= 100 ? '${km.toStringAsFixed(0)} km' : '${km.toStringAsFixed(1)} km');
