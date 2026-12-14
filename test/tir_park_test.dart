// TIRPark (owner, 31.10.2026, migration 0077): parks on the map, nearby
// list, add with the duplicate check, admin approval, the tab in place of
// Servislər (which opens from TIRPark).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/core/localization/locale_controller.dart';
import 'package:freightlink/features/tirpark/data/tir_park_repository.dart';
import 'package:freightlink/features/tirpark/domain/tir_park.dart';
import 'package:freightlink/features/tirpark/presentation/tir_park_add_sheet.dart';
import 'package:freightlink/features/tirpark/presentation/tir_park_screen.dart';
import 'package:freightlink/features/tirpark/presentation/tir_park_widgets.dart';
import 'package:freightlink/services/geo_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

String src(String p) => File(p).readAsStringSync();
final _az = AppStrings(Map<String, String>.from(jsonDecode(src('assets/i18n/az.json')) as Map));

const _utep = TirPark(
    id: 'p1', name: 'Utep TIR Parkı', lat: 40.4560, lng: 49.7300, city: 'Xırdalan', amenities: ['secure', '24_7', 'food', 'wc'], status: 'approved');
const _mine = TirPark(id: 'p2', name: 'Yeni park', lat: 40.50, lng: 49.90, status: 'pending');
const _far = TirPark(id: 'p3', name: 'Gəncə Park', lat: 40.68, lng: 46.36, city: 'Gəncə', status: 'approved', amenities: ['fuel']);

class _FakeRepo extends TirParkRepository {
  List<NearbyPark> nearby = const [];
  final added = <String>[];
  @override
  Future<List<NearbyPark>> near(double lat, double lng, {int radiusM = 500}) async => nearby;
  @override
  Future<String> add({required String name, required double lat, required double lng, String? city, List<String> amenities = const [], String? note}) async {
    added.add('$name|${amenities.join(",")}');
    return 'new';
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('distance, nearby list (100 km, nearest first), search and amenities filter', () {
    expect(distanceKm(40.4093, 49.8671, 40.4560, 49.7300), closeTo(12.5, 0.6));
    final near = nearbyParks([_far, _utep, _mine], 40.4093, 49.8671);
    expect([for (final e in near) e.$1.id], ['p2', 'p1'], reason: 'nearest first; Gəncə (~300 km) is out');
    expect(nearbyParks([_far, _utep], 40.4, 49.8, query: 'gəncə').single.$1.id, 'p3', reason: 'search finds far parks too');
    expect(nearbyParks([_utep, _mine], 40.4, 49.8, needs: {'food'}).single.$1.id, 'p1');
    expect(distanceLabel(0.85), '850 m');
    expect(distanceLabel(2.54), '2.5 km');
    final p = TirPark.fromJson({'id': 'x', 'name': 'A', 'lat': '40.1', 'lng': 49, 'amenities': ['wc'], 'status': 'approved', 'rating_avg': 4.7, 'rating_count': 12});
    expect([p.lat, p.isApproved, p.ratingCount], [40.1, true, 12]);
    expect(kTirParkAmenities, containsAll(['secure', '24_7', 'food']));
  });

  testWidgets('the card: name, place · distance, amenities; pending shown; no stars before anybody rated', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          TirParkCard(park: _utep, km: 2.5, s: _az, onTap: () {}),
          TirParkCard(park: _mine, km: 8, s: _az, onTap: () {}),
        ]),
      ),
    ));
    for (final t in ['Utep TIR Parkı', 'Xırdalan · 2.5 km', 'Təhlükəsiz', '24/7', 'Yemək', '+1', 'Təsdiq gözləyir']) {
      expect(find.text(t), findsWidgets, reason: t);
    }
    expect(find.byIcon(Icons.star_rounded), findsNothing, reason: 'no fake rating');
  });

  testWidgets('the page: Xəritə header (no banner), search, Parklar | Servislər, add button, nearby list', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        stringsProvider.overrideWithValue(_az),
        tirParksProvider.overrideWith((ref) async => const [_utep, _mine, _far]),
      ],
      child: const MaterialApp(home: TirParkScreen()),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    for (final t in ['Xəritə', 'Parklar', 'Servislər', 'Yaxınlıqdakı TIR parkları', '2 park · 100 km']) {
      expect(find.text(t), findsWidgets, reason: t);
    }
    // The banner is gone (owner, 20.11.2026: "tam çıxsın").
    expect(find.text('Yolda özünə uyğun'), findsNothing);
    expect(find.byKey(const ValueKey('map-page-header')), findsOneWidget);
    expect(find.byKey(const ValueKey('notice-bell')), findsOneWidget);
    expect(find.byKey(const ValueKey('map-favorites')), findsOneWidget);
    expect(find.byKey(const ValueKey('tp-pin-p1')), findsOneWidget);
    // The list rests closed at the bottom (owner, 20.11.2026); a tap on its title opens it.
    expect(find.byKey(const ValueKey('tp-card-p2')), findsNothing, reason: 'closed: only the title and the count');
    await tester.tap(find.byKey(const ValueKey('tp-list-head')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tp-card-p2')), findsOneWidget, reason: 'the nearest park first');
    expect(find.byKey(const ValueKey('tp-add')), findsOneWidget, reason: '"TIR parkı əlavə et +" on the map (users add parks, 20.11.2026)');
    expect(find.byKey(const ValueKey('tp-add-here')), findsNothing);
  });

  testWidgets('a park opens first, then the way there: route row and "Marşrut" with the map apps (owner, 01.11.2026)', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        stringsProvider.overrideWithValue(_az),
        tirParksProvider.overrideWith((ref) async => const [_utep, _mine, _far]),
      ],
      child: const MaterialApp(home: TirParkScreen()),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('tp-route')), findsNothing, reason: 'nothing before a park is chosen');
    // The pin opens the park: its card first in the list, with the way.
    await tester.tap(find.byKey(const ValueKey('tp-pin-p1')));
    await tester.pump(const Duration(milliseconds: 400));
    // The list opens (an animation) to show the chosen park's card.
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('tp-route')), findsOneWidget);
    expect(find.text('Marşrut və vaxt üçün GPS-i aktiv edin'), findsOneWidget, reason: 'no GPS here');
    final cards = tester.widgetList<TirParkCard>(find.byType(TirParkCard)).map((c) => c.park.id).toList();
    expect(cards.first, 'p1', reason: 'the chosen park stands first');
    await tester.ensureVisible(find.byKey(const ValueKey('tp-navigate')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tp-navigate')));
    await tester.pumpAndSettle();
    expect(find.text('Naviqasiyanı başlat'), findsOneWidget);
    expect(find.text('Google Xəritələr'), findsOneWidget);
  });

  testWidgets('route row: road distance and time', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TirParkRouteRow(
          s: _az,
          route: const RouteInfo(distanceKm: 12.4, durationMin: 75, points: [], isRoad: true),
          hasGps: true,
          onNavigate: () {},
        ),
      ),
    ));
    expect(find.text('Yolla 12.4 km · təxminən ~1 saat 15 dəq'), findsOneWidget);
    expect(find.text('Marşrut'), findsOneWidget);
  });

  testWidgets('the switch: the chosen side is orange and does nothing; the other one goes there', (tester) async {
    var went = '';
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          ParksServicesSwitch(parks: true, s: _az, onParks: () => went = 'p', onServices: () => went = 's'),
          MapAddButton(buttonKey: 'x-add', label: 'Servis əlavə et', onTap: () => went = 'add'),
        ]),
      ),
    ));
    await tester.tap(find.byKey(const ValueKey('tp-tab-parks')));
    expect(went, '', reason: 'already on parks');
    await tester.tap(find.byKey(const ValueKey('tp-tab-services')));
    expect(went, 's');
    await tester.tap(find.byKey(const ValueKey('x-add')));
    expect(went, 'add');
  });

  testWidgets('adding: nearby parks are shown first; closer than 60 m cannot be sent', (tester) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _FakeRepo()..nearby = const [NearbyPark(id: 'p1', name: 'Utep TIR Parkı', status: 'approved', distanceM: 40)];
    await tester.pumpWidget(ProviderScope(
      overrides: [tirParkRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp(home: Scaffold(body: TirParkAddSheet(lat: 40.456, lng: 49.73, s: _az))),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tp-nearby')), findsOneWidget);
    expect(find.text('• Utep TIR Parkı — 40 m'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('tp-save'))).onPressed, isNull, reason: 'duplicate');

    final repo2 = _FakeRepo()..nearby = const [NearbyPark(id: 'p1', name: 'Utep TIR Parkı', status: 'approved', distanceM: 300)];
    await tester.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [tirParkRepositoryProvider.overrideWithValue(repo2)],
      child: MaterialApp(home: Scaffold(body: TirParkAddSheet(lat: 40.46, lng: 49.74, s: _az))),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Yenə də əlavə et'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('tp-save')));
    await tester.pumpAndSettle();
    expect(find.text('Parkın adını yazın'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('tp-name')), 'Sumqayıt Park');
    await tester.tap(find.byKey(const ValueKey('tp-am-wc')));
    await tester.tap(find.byKey(const ValueKey('tp-am-secure')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('tp-save')));
    await tester.pumpAndSettle();
    expect(repo2.added, ['Sumqayıt Park|secure,wc'], reason: 'amenities in the fixed order');
  });

  testWidgets('every sheet can be closed without doing anything: X, swipe down, back (owner, 01.11.2026)', (tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _FakeRepo();
    await tester.pumpWidget(ProviderScope(
      overrides: [tirParkRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                key: const ValueKey('open'),
                onPressed: () => showModalBottomSheet<bool>(
                  context: context,
                  isScrollControlled: true,
                  showDragHandle: true,
                  builder: (_) => TirParkAddSheet(lat: 40.4, lng: 49.8, s: _az),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ));
    // The X closes the add form, nothing is sent.
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();
    expect(find.byType(TirParkAddSheet), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('tp-add-close')));
    await tester.pumpAndSettle();
    expect(find.byType(TirParkAddSheet), findsNothing);
    expect(repo.added, isEmpty);
    // A swipe down on the handle closes it too.
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();
    final top = tester.getTopLeft(find.byType(TirParkAddSheet)).dy;
    await tester.flingFrom(Offset(195, top - 20), const Offset(0, 500), 1500);
    await tester.pumpAndSettle();
    expect(find.byType(TirParkAddSheet), findsNothing);
    expect(repo.added, isEmpty);
  });

  test('wired: all TIRPark / Servislər sheets have a handle and an X; choosing a place leaves with "back"; park page swipes back', () {
    final tp = src('lib/features/tirpark/presentation/tir_park_screen.dart');
    final det = src('lib/features/tirpark/presentation/tir_park_detail_screen.dart');
    final svc = src('lib/features/services/presentation/services_map_screen.dart');
    expect('showModalBottomSheet'.allMatches(tp).length, 'showDragHandle: true,'.allMatches(tp).length);
    expect('showModalBottomSheet'.allMatches(det).length, 'showDragHandle: true,'.allMatches(det).length);
    expect(svc, contains('showDragHandle: true,'));
    expect(tp, contains("closeKey: 'tp-filter-close'"));
    expect(det, contains("closeKey: 'tp-review-close'"));
    expect(svc, contains("closeKey: 'svc-filter-close'"));
    expect(src('lib/features/tirpark/presentation/tir_park_add_sheet.dart'), contains("closeKey: 'tp-add-close'"));
    expect(det, contains('return EdgeSwipeBack('));
  });

  test('wired: sheets open over the bottom bar; the filter scrolls; parks and services can be rated from the map (owner, 01.11.2026)', () {
    final tp = src('lib/features/tirpark/presentation/tir_park_screen.dart');
    final det = src('lib/features/tirpark/presentation/tir_park_detail_screen.dart');
    final svc = src('lib/features/services/presentation/services_map_screen.dart');
    expect('showModalBottomSheet'.allMatches(tp).length, 'useRootNavigator: true,'.allMatches(tp).length);
    expect('showModalBottomSheet'.allMatches(det).length, 'useRootNavigator: true,'.allMatches(det).length);
    expect(svc, contains('useRootNavigator: true,'));
    expect(tp, contains("      child: SingleChildScrollView(\n        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),\n        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [\n          SheetTitle(title: s.t('tp_filter')"));
    expect(svc, contains('ServiceReviewRow(p: p, s: s),'));
    expect(src('lib/features/services/presentation/service_widgets.dart'), contains("context.pushOnce('/service/\${p.id}?write=1')"));
    expect(src('lib/core/router/app_router.dart'), contains("ServiceDetailScreen(id: state.pathParameters['id']!, write: state.uri.queryParameters['write'] == '1')"));
    expect(src('lib/features/services/presentation/service_detail_screen.dart'), contains('if (widget.autoWrite && !_opened && !isOwner && async.hasValue) {'));
  });

  testWidgets('the TIRPark filter: all choices and both buttons reachable on a short phone', (tester) async {
    tester.view.physicalSize = const Size(375, 560);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        stringsProvider.overrideWithValue(_az),
        tirParksProvider.overrideWith((ref) async => const [_utep]),
      ],
      child: const MaterialApp(home: TirParkScreen()),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('tp-filter')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'no overflow');
    await tester.ensureVisible(find.byKey(const ValueKey('tp-f-food')));
    await tester.tap(find.byKey(const ValueKey('tp-f-food')));
    await tester.pump();
    final reset = find.text('Sıfırla');
    await tester.ensureVisible(reset);
    expect(reset.hitTestable(), findsOneWidget);
  });

  test('wired: TIRPark tab in place of Servislər (kept, opened from TIRPark), admin approval, safe SQL', () {
    final shell = src('lib/core/router/main_shell.dart');
    // The tab reads "Xəritə" (owner, 20.11.2026); same place, same route.
    expect(shell, contains("_NavItem(5, Icons.place_outlined, Icons.place, strings.t('nav_map'), badge: fresh[NewItemsSection.tirpark] ?? 0),"));
    expect(shell.contains("strings.t('nav_services'))"), isFalse);
    expect(shell, contains("5: '/tirpark'"));
    final router = src('lib/core/router/app_router.dart');
    expect(router, contains("path: '/tirpark',"));
    expect(router, contains('builder: (context, state) => const NavRoom(child: TirParkScreen()),'));
    expect(router, contains("GoRoute(path: '/services', builder: (context, state) => NavRoom(child: ServicesMapScreen(shops: state.uri.queryParameters['shops'] == '1'))),"),
        reason: 'Servislər kept (+ Mağazalar, 05.11.2026)');
    expect(src('lib/features/tirpark/presentation/tir_park_screen.dart'), contains("onServices: () => context.go('/services')"));
    // The same switch on Servislər, back to the parks, and "Servis əlavə et" there (owner, 31.10.2026).
    final svc = src('lib/features/services/presentation/services_map_screen.dart');
    expect(svc, contains('ParksServicesSwitch(\n        parks: false,'));
    expect(svc, contains("onParks: () => context.go('/tirpark'),"));
    expect(svc, contains("onShops: () => context.go('/services?shops=1')"), reason: 'Mağazalar (05.11.2026)');
    expect(svc, contains("buttonKey: 'svc-add',"));
    // Natural map colours on both pages (no night dimming), and "Servis
    // əlavə et" at the bottom of the map like "TIR parkı əlavə et"
    // (owner, 31.10.2026).
    final tp = src('lib/features/tirpark/presentation/tir_park_screen.dart');
    for (final page in [svc, tp]) {
      expect(page, contains('const AppTileLayer(),'));
      expect(page.contains('ColorFilter.matrix'), isFalse);
    }
    // Measured in the map area (not the screen), so the buttons sit right
    // above the list on any phone (owner, 20.11.2026: on the right, the place
    // button above the round +, both riding on top of the list).
    for (final page in [svc, tp]) {
      expect(page, contains('bottom: box.maxHeight * e + 10,'));
      expect(page, contains('MapAddRoundButton('));
      expect(page.indexOf('my_location'), lessThan(page.indexOf('MapAddRoundButton(')), reason: 'the place button above the +');
    }
    expect(svc.contains('MediaQuery.sizeOf(context).height * 0.28'), isFalse);
    expect(tp.contains('MediaQuery.sizeOf(context).height * 0.26'), isFalse);
    // One form for both pages: the same header, sheet and button places;
    // only the names change (owner, 31.10.2026). No banner, the panel stays
    // where the finger leaves it (owner, 20.11.2026).
    // Parklar rests closed at the bottom (its peek in points, owner 20.11.2026);
    // on the phone's design it starts open under the left rail (owner's
    // picture, 14.12.2026), the lowest place is still the peek.
    expect(tp, contains('initialChildSize: design ? math.max(peek, tirParkDesignSheetStart(context, box.maxHeight)) : peek,'));
    expect(svc, contains('final start = design ? math.max(peek, tirParkDesignSheetStart(context, box.maxHeight)) : peek;'));
    expect(svc, contains('initialChildSize: start,'));
    for (final page in [svc, tp]) {
      expect(page, contains('minChildSize: peek,'));
      expect(page, contains('snap: false,'));
      expect(page, contains('MapPageHeader(s: s)'));
      expect(page.contains('MapPageBanner('), isFalse);
    }
    expect(kTirParkSheetPeek, lessThanOrEqualTo(64), reason: 'the closed list is one thin strip ("xəritəni çox bağlamaq olmaz")');
    // Each map its own "+" (owner, 06.11.2026): Servislər → registration,
    // Mağazalar → the shop form, Parklar → the TIR Parkı page.
    expect(svc, contains('onTap: () => context.pushOnce(widget.shops ? kShopAddRoute : kServiceAddRoute),'));
    expect(router, contains("shop: state.uri.queryParameters['shop'] == '1'"));
    expect(src('lib/features/admin/presentation/admin_shell.dart'), contains("AdminSection('tirpark', 'TIRPark (parklar)', Icons.local_parking)"));
    final sql = src('supabase/migrations/0077_tir_parks.sql').toLowerCase();
    for (final bad in ['drop table', 'truncate', 'delete from', 'alter table public.users', 'drop column']) {
      expect(sql.contains(bad), isFalse, reason: bad);
    }
    expect(sql, contains("using (status = 'approved' or created_by = auth.uid() or public.is_admin())"));
    expect(sql, contains("raise exception 'duplicate_nearby'"));
    expect(sql, contains('perform public._require_admin();'));
    for (final lang in ['az', 'tr', 'en', 'ru', 'ka', 'zh']) {
      final m = jsonDecode(src('assets/i18n/$lang.json')) as Map;
      for (final k in ['nav_map', 'tp_add', 'tp_nearby', 'tp_pending', 'tp_err_duplicate', for (final a in kTirParkAmenities) 'tp_am_$a']) {
        expect(m[k], isNotNull, reason: '$lang $k');
      }
    }
  });

  testWidgets('a park pin carries its name on the right; the pin stays on its point (owner\'s picture, 20.11.2026)', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Center(child: SizedBox(width: kParkLabelMarkerWidth, height: 54, child: TirParkNamedPin(name: 'Utep TIR Parkı', approved: true))),
      ),
    ));
    expect(find.text('Utep TIR Parkı'), findsOneWidget);
    final box = tester.getRect(find.byType(TirParkNamedPin));
    final pin = tester.getRect(find.byType(TirParkPin));
    final name = tester.getRect(find.byKey(const ValueKey('tp-pin-name')));
    expect(pin.center.dx, closeTo(box.center.dx, 0.5), reason: 'the pin in the middle = on its point');
    expect(name.left, greaterThan(pin.right), reason: 'the name to the right of the pin');
    expect(tester.takeException(), isNull);
  });

  test('the list panel stays where it is left; only a pin lifts it; park management off', () {
    final tp = src('lib/features/tirpark/presentation/tir_park_screen.dart');
    final svc = src('lib/features/services/presentation/services_map_screen.dart');
    for (final page in [tp, svc]) {
      expect(page.contains('if (fromPin && _sheet.isAttached && _sheet.size < kTirParkSheetStart)') || page.contains('if (fromPin && _sheet.isAttached && _sheet.size < kTirParkSheetOpen - 0.05)'), isTrue,
          reason: 'a short swipe on a card is no tap that lifts the panel back up');
      expect(page.contains('snapSizes'), isFalse);
    }
    expect(tp, contains('onTap: () => _select(p, fromPin: true),'));
    expect(tp, contains('onTap: () => _select(p),'), reason: 'a card selects without lifting');
    expect(kTirParkSheetMin, greaterThan(0.12), reason: 'the title stays above the floating bottom bar');
    expect(kParkManagementOn, isFalse);
    expect(tp, contains('booking: kParkManagementOn && p.isManaged ? TirParkCardBooking(park: p, s: s) : null,'));
    expect(tp, contains('kTirParkRadiusKm'), reason: 'the nearby list stays at 100 km');
    expect(kTirParkRadiusKm, 100);
  });
}
