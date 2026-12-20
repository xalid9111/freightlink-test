// "Konum üçün icazə ver" on the Xəritə section and a correct place (owner,
// 20.12.2026, Android: the place button said "Mövqeyinizi təyin etmək
// olmadı" at once, and the dot stood at the city's centre).
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/core/localization/locale_controller.dart';
import 'package:freightlink/features/services/presentation/gps_logic.dart';
import 'package:freightlink/features/services/presentation/location_ask.dart';
import 'package:freightlink/features/services/presentation/services_providers.dart';
import 'package:geolocator/geolocator.dart';

Position _pos(double lat, double lng, double accuracy) => Position(
      latitude: lat,
      longitude: lng,
      timestamp: DateTime(2026, 12, 20),
      accuracy: accuracy,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );

class _FakeGps extends GeolocatorPlatform {
  LocationPermission permission = LocationPermission.whileInUse;
  int asks = 0;
  Completer<Position>? pending;
  final watch = StreamController<Position>.broadcast();

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async => permission;

  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) {
    asks++;
    pending = Completer<Position>();
    return pending!.future;
  }

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) => watch.stream;
}

void main() {
  late _FakeGps gps;
  setUp(() {
    gps = _FakeGps();
    GeolocatorPlatform.instance = gps;
    resetMapLocationAsk();
    mapPermissionCheck = () async => gps.permission;
  });

  test('web: no time limit for the browser (geolocator_web sends it in µs), a recent fix is taken', () {
    final precise = gpsSettings(precise: true, web: true);
    expect(precise, isA<WebSettings>());
    expect(precise.timeLimit, isNull);
    expect(precise.accuracy, LocationAccuracy.high);
    expect((precise as WebSettings).maximumAge, const Duration(seconds: 30));
    final coarse = gpsSettings(precise: false, web: true) as WebSettings;
    expect(coarse.timeLimit, isNull);
    expect(coarse.maximumAge, const Duration(minutes: 5));
    expect((gpsSettings(precise: true, watch: true, web: true) as WebSettings).maximumAge, Duration.zero);
    expect(gpsSettings(precise: true, web: false).timeLimit, const Duration(seconds: 15));
  });

  test('a second tap while the GPS still searches waits for the same answer', () async {
    final c = UserLocationController();
    final first = c.locate(allowApprox: false);
    final second = c.locate(allowApprox: false);
    await Future<void>.delayed(Duration.zero);
    expect(gps.asks, 1);
    gps.pending!.complete(_pos(40.5, 49.9, 20));
    expect(await first, isNotNull);
    expect(await second, isNotNull);
    expect(c.state.state, GpsState.ok);
    expect(c.state.point!.latitude, 40.5);
    c.dispose();
  });

  test('a coarse first answer is refined by the real GPS fix', () async {
    final c = UserLocationController();
    final f = c.locate(allowApprox: false);
    await Future<void>.delayed(Duration.zero);
    gps.pending!.complete(_pos(40.40, 49.86, 1500));
    await f;
    expect(c.state.point!.latitude, 40.40);
    gps.watch.add(_pos(40.37, 49.95, 900));
    await Future<void>.delayed(Duration.zero);
    expect(c.state.point!.latitude, 40.37);
    gps.watch.add(_pos(40.30, 49.00, 1200)); // worse — ignored
    await Future<void>.delayed(Duration.zero);
    expect(c.state.point!.latitude, 40.37);
    gps.watch.add(_pos(40.371, 49.951, 12));
    await Future<void>.delayed(Duration.zero);
    expect(c.state.point!.latitude, 40.371);
    expect(c.state.state, GpsState.ok);
    c.dispose();
  });

  Future<WidgetRef> pump(WidgetTester t) async {
    late WidgetRef ref;
    await t.pumpWidget(ProviderScope(
      overrides: [
        stringsProvider.overrideWithValue(const AppStrings({
          'map_loc_title': 'Konum üçün icazə ver',
          'map_loc_body': 'body',
          'map_loc_blocked': 'blocked',
          'map_loc_allow': 'İcazə ver',
          'map_loc_later': 'Sonra',
          'svc_gps_retry': 'Yenidən',
        })),
      ],
      child: MaterialApp(home: Scaffold(body: Consumer(builder: (c, r, _) {
        ref = r;
        return const SizedBox();
      }))),
    ));
    return ref;
  }

  testWidgets('entering without permission: the window first; Sonra asks nothing, once a visit', (t) async {
    gps.permission = LocationPermission.denied; // the browser's "prompt"
    final ref = await pump(t);
    final ctx = t.element(find.byType(Scaffold));
    final f = mapLocate(ctx, ref, entering: true);
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('map-loc-ask')), findsOneWidget);
    expect(find.text('Konum üçün icazə ver'), findsOneWidget);
    expect(find.text('body'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('map-loc-later')));
    await t.pumpAndSettle();
    expect(await f, isNull);
    expect(gps.asks, 0);
    // Servislər / Mağazalar opened in the same visit: not asked again.
    unawaited(mapLocate(ctx, ref, entering: true));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('map-loc-ask')), findsNothing);
    // The place button asks again.
    unawaited(mapLocate(ctx, ref, entering: false));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('map-loc-ask')), findsOneWidget);
  });

  testWidgets('İcazə ver asks the phone for the real place', (t) async {
    gps.permission = LocationPermission.denied;
    final ref = await pump(t);
    final ctx = t.element(find.byType(Scaffold));
    final f = mapLocate(ctx, ref, entering: true);
    await t.pumpAndSettle();
    gps.permission = LocationPermission.whileInUse; // the browser's own prompt: Allow
    await t.tap(find.byKey(const ValueKey('map-loc-allow')));
    await t.pump();
    await t.pump();
    expect(gps.asks, 1);
    gps.pending!.complete(_pos(40.37, 49.95, 10));
    await t.pumpAndSettle();
    final p = await f;
    expect(p!.latitude, 40.37);
    expect(ref.read(userLocationProvider).state, GpsState.ok);
  });

  testWidgets('already allowed: no window, straight to the place', (t) async {
    final ref = await pump(t);
    final ctx = t.element(find.byType(Scaffold));
    unawaited(mapLocate(ctx, ref, entering: true));
    await t.pump();
    await t.pump();
    expect(find.byKey(const ValueKey('map-loc-ask')), findsNothing);
    expect(gps.asks, 1);
    gps.pending!.complete(_pos(40.37, 49.95, 10));
    await t.pumpAndSettle();
  });

  testWidgets('blocked in the browser: says where to open it, button Yenidən', (t) async {
    gps.permission = LocationPermission.deniedForever;
    final ref = await pump(t);
    final ctx = t.element(find.byType(Scaffold));
    unawaited(mapLocate(ctx, ref, entering: true));
    await t.pumpAndSettle();
    expect(find.text('blocked'), findsOneWidget);
    expect(find.text('Yenidən'), findsOneWidget);
  });

  test('both maps use the window and draw only a real place', () {
    for (final f in ['lib/features/tirpark/presentation/tir_park_screen.dart', 'lib/features/services/presentation/services_map_screen.dart']) {
      final src = File(f).readAsStringSync();
      expect(src, contains('await mapLocate(context, ref, entering: initial);'), reason: f);
      expect(src, contains('loc.state == GpsState.approximate ? null : loc.point'), reason: f);
      expect(src.contains('.locate();'), isFalse, reason: f);
    }
  });
}
