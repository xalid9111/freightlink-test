// A load's page and a TIR Bazarı ad's page scrolled by the phone's own browser
// (owner, 27.12.2026, "Beli bawla"): the admins' trial behind the same switch;
// and no small pictures under the ad's big one on the phone (his picture).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/core/localization/locale_controller.dart';
import 'package:freightlink/core/presence/online_users.dart';
import 'package:freightlink/features/auth/domain/app_user.dart';
import 'package:freightlink/features/auth/presentation/providers/auth_providers.dart';
import 'package:freightlink/features/cargo/presentation/browser_loads/browser_load_page.dart';
import 'package:freightlink/features/cargo/presentation/browser_loads/browser_load_state.dart';
import 'package:freightlink/features/cargo/presentation/browser_loads/browser_loads_html.dart' show esc;
import 'package:freightlink/features/cargo/presentation/browser_loads/browser_view_stub.dart';
import 'package:freightlink/features/market/data/market_repository.dart';
import 'package:freightlink/features/market/domain/market_models.dart';
import 'package:freightlink/features/market/presentation/browser_market/browser_ad_page.dart';
import 'package:freightlink/features/market/presentation/market_detail_screen.dart';
import 'package:freightlink/features/market/presentation/market_providers.dart';
import 'package:freightlink/models/cargo_model.dart';
import 'package:freightlink/models/offer_model.dart';
import 'package:freightlink/repositories/offer_repository.dart';
import 'package:freightlink/repositories/profile_repository.dart';
import 'package:freightlink/services/geo_service.dart';
import 'package:latlong2/latlong.dart';

String src(String p) => File(p).readAsStringSync();
AppStrings lang(String l) => AppStrings(Map<String, String>.from(jsonDecode(src('assets/i18n/$l.json')) as Map));

const bad = '<img src=x onerror="window.HACK=1">';

MarketListing ad({Map<String, dynamic> more = const {}}) => MarketListing.fromJson({
      'id': 'a1',
      'listing_no': 7,
      'owner_id': 'o1',
      'status': 'active',
      'category': 'truck',
      'brand': 'DAF',
      'model': 'XF 106',
      'year': 2017,
      'power_hp': 460,
      'mileage_km': 420000,
      'price': 45000,
      'currency': 'EUR',
      'country': 'AZ',
      'city': 'Baku',
      'lat': 40.4,
      'lng': 49.8,
      'photos': ['https://x.az/1.jpg', 'https://x.az/2.jpg'],
      'description': 'Yaxşı maşındır',
      'created_at': DateTime.now().toIso8601String(),
      ...more,
    });

CargoModel cargo({Map<String, dynamic> more = const {}}) => CargoModel.fromJson({
      'id': 'c1',
      'owner_id': 'o1',
      'pickup_country': 'Azerbaijan',
      'pickup_city': 'Baku',
      'destination_country': 'Turkey',
      'destination_city': 'Istanbul',
      'weight_kg': 22000,
      'pickup_date': '2027-01-02',
      'offered_price': 1200,
      'currency': 'USD',
      'status': 'new',
      ...more,
    });

OfferModel offer(String id, String status, {String? message}) => OfferModel.fromJson(
    {'id': id, 'cargo_id': 'c1', 'carrier_id': 'k$id', 'offered_price': 900, 'currency': 'USD', 'status': status, 'message': message});

class _Repo implements MarketRepository {
  final toggled = <String>[];
  @override
  Future<Set<String>> favoriteIds() async => {};
  @override
  Future<void> setFavorite(String id, bool on) async => toggled.add(id);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Geo extends GeoService {
  @override
  Future<LatLng?> geocode(String q) async => null;
  @override
  Future<RouteInfo> route(LatLng a, LatLng b) async => RouteInfo(distanceKm: 2213, durationMin: 1620, points: [a, b], isRoad: true);
}

BrowserPageView view(WidgetTester t) => t.widget<BrowserPageView>(find.byType(BrowserPageView));
String page(WidgetTester t) => view(t).blocks.map((b) => b.html).join('\n');

Future<void> open(WidgetTester t, Widget child, {AppStrings? s, _Repo? repo, List<OfferModel> offers = const [], List<MarketListing> similar = const []}) async {
  t.view.physicalSize = const Size(375, 812);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(ProviderScope(
    overrides: [
      stringsProvider.overrideWithValue(s ?? lang('az')),
      geoServiceProvider.overrideWithValue(_Geo()),
      offersForCargoProvider.overrideWith((ref, id) async => offers),
      marketRepositoryProvider.overrideWithValue(repo ?? _Repo()),
      marketFavoriteIdsProvider.overrideWith((ref) => MarketFavoritesController(ref.watch(marketRepositoryProvider))),
      marketSimilarProvider.overrideWith((ref, id) async => similar),
      marketPromoPlansProvider.overrideWith((ref, k) async => const []),
      publicProfileProvider.overrideWith((ref, id) async => null),
      isUserOnlineProvider.overrideWith((ref, id) => false),
      authStateProvider.overrideWith(
          (ref) => Stream.value(const AppUser(id: 'u2', email: 'a@b.az', fullName: 'A', role: 'admin', isVerified: false))),
    ],
    child: MaterialApp(home: Scaffold(body: child)),
  ));
  for (var i = 0; i < 5; i++) {
    await t.pump();
  }
}

Widget adPage(MarketListing l, {bool own = false, bool signedIn = true, List<String>? log}) => BrowserAdPage(
    l: l, isOwner: own, signedIn: signedIn, place: 'Bakı, Azərbaycan', views: 5, onPhoto: (i) => log?.add('photo $i'), onReport: () => log?.add('report'));

Widget loadPage(CargoModel c, {bool own = false, List<String> pictures = const [], List<(String, String)>? terms, List<String>? log}) => BrowserLoadPage(
        state: BrowserLoadState(
      cargo: c,
      isOwner: own,
      pictures: pictures,
      info: const [('Çəki', '22 t')],
      terms: terms,
      offers: own
          ? BrowserOffers(
              openingChat: false, busy: const {}, error: null, onMessage: (id) => log?.add('chat $id'), onRespond: (o, st) => log?.add('${o.id} $st'))
          : null,
      onPhoto: (i) => log?.add('photo $i'),
      onNavigate: (a, b, c) => log?.add('nav $c'),
      onClearPicture: null,
      onAddPicture: null,
      onReport: own ? null : () => log?.add('report'),
    ));

void main() {
  test('only behind the admin switch on the phone; the classic pages stay', () {
    for (final (path, part, classic) in [
      ('lib/features/cargo/presentation/cargo_detail_screen.dart', 'browser_loads/browser_load_page.dart', '_OffersReceivedSection'),
      ('lib/features/market/presentation/market_detail_screen.dart', 'browser_market/browser_ad_page.dart', '_Specs'),
    ]) {
      final p = src(path);
      expect(p, contains("import '$part' deferred as browser;"));
      expect(p, contains('if (!isDesktopLayout(context) && ref.watch(browserLoadsOnProvider))'));
      expect(p, contains(classic));
    }
  });

  test('the lists read the pages\' parts ahead but never wait for them', () {
    // Handed on by then(), the quiet reading held the whole Yüklər page back.
    for (final (path, warm) in [
      ('lib/features/cargo/presentation/cargo_marketplace_screen.dart', 'warmBrowserLoadPage'),
      ('lib/features/market/presentation/market_home_screen.dart', 'warmBrowserAdPage'),
    ]) {
      expect(src(path), contains('.then((_) {\n          $warm(); // not waited for\n'));
    }
    expect(src('lib/features/cargo/presentation/cargo_marketplace_screen.dart'),
        contains('          warmBrowserLoadPage(); // not waited for\n          warmBrowserChatsPage();\n          warmBrowserProfilePage();\n          warmBrowserListsPage();\n          warmBrowserPages();\n          warmBrowserFleet();\n          warmBrowserJobs();\n        })'));
    expect(src('lib/features/cargo/presentation/browser_loads/browser_part.dart'), contains('unawaited(DeferredPage.preloadWhenIdle('));
  });

  test('no small pictures under the big one on the phone; the computer keeps them', () {
    final p = src('lib/features/market/presentation/market_detail_screen.dart');
    expect(RegExp(r'_thumbs\(').allMatches(p).length, 2, reason: 'its making and the computer');
    expect(p, contains('desktop'));
  });

  testWidgets('an ad says the classic rows in six languages', (t) async {
    for (final l in ['az', 'tr', 'en', 'ru', 'ka', 'zh']) {
      final s = lang(l), a = ad(more: {'barter': true, 'fuel': 'diesel', 'gearbox': 'automatic', 'axle_formula': '4x2'});
      await open(t, adPage(a), s: s);
      final html = page(t);
      final rows = marketDetailSpecs(s, a);
      expect(rows.length, greaterThan(5));
      for (final (_, _, label, value) in rows) {
        expect(html, contains('<span>${esc(label)}</span><p>${esc(value)}</p>'), reason: l);
      }
      for (final key in ['mk_similar']) {
        expect(html, isNot(contains(esc(s.t(key)))), reason: 'nothing similar: no empty heading');
      }
    }
  });

  testWidgets('an ad: pictures, buttons, cards and hearts', (t) async {
    final log = <String>[], repo = _Repo();
    await open(t, adPage(ad(), log: log), repo: repo, similar: [ad(more: {'id': 'b2'})]);
    final html = page(t);
    expect('class="sl tap"'.allMatches(html).length, 2);
    expect(html, contains('<span data-at>1</span>&nbsp;/ 2'));
    expect('data-a="promo"'.allMatches(html).length, MarketPromoKind.values.length);
    expect(html, contains('data-a="map"'));
    view(t).onTap('photo', '1');
    view(t).onTap('report', '');
    expect(log, ['photo 1', 'report']);
    view(t).onTap('like', 'b2');
    await t.pump();
    expect(repo.toggled, ['b2']);
    expect(page(t), isNot(contains('class="dt1 op"')));
    view(t).onTap('desc', '');
    await t.pump();
    expect(page(t), contains('class="dt1 op"'));
  });

  testWidgets('a visitor and a sold ad have no promotion cards; no place = no map button', (t) async {
    await open(t, adPage(ad(), signedIn: false));
    expect(page(t), isNot(contains('data-a="promo"')));
    await open(t, adPage(ad(more: {'status': 'sold', 'lat': null, 'lng': null})));
    expect(page(t), isNot(contains('data-a="promo"')));
    expect(page(t), isNot(contains('data-a="map"')));
  });

  testWidgets('what a user typed is never read as code', (t) async {
    await open(t, adPage(ad(more: {'model': bad, 'description': bad, 'photos': ['javascript:alert(1)']})), similar: [ad(more: {'id': 'b2', 'city': bad})]);
    expect(page(t), isNot(contains('<img src=x')));
    expect(page(t), isNot(contains('javascript:')));
    await open(t, loadPage(cargo(more: {'pickup_city': bad, 'description': bad}), own: true, terms: const [(bad, bad)]), offers: [offer('1', 'pending', message: bad)]);
    expect(page(t), isNot(contains('<img src=x')));
    expect(page(t), contains(esc(bad)));
  });

  testWidgets('a load: route, rows, map of exact points, road and navigation', (t) async {
    final log = <String>[];
    final c = cargo(more: {'pickup_latitude': 40.41, 'pickup_longitude': 49.86, 'destination_latitude': 41.01, 'destination_longitude': 28.97, 'distance_km': 2190});
    await open(t, loadPage(c, log: log, terms: const [('Avans', '300 USD')], pictures: ['https://x.az/1.jpg', 'https://x.az/2.jpg']));
    final html = page(t);
    for (final x in ['1200', 'USD', '2190 km', '22 t', '300 USD', '≈ 2213 km', '<polyline', 'tile.openstreetmap.org']) {
      expect(html, contains(x));
    }
    expect('data-a="nav"'.allMatches(html).length, 2);
    view(t).onTap('nav', 'b');
    view(t).onTap('photo', '1');
    view(t).onTap('report', '');
    expect(log, ['nav Istanbul', 'photo 1', 'report']);
  });

  testWidgets('a load whose towns are not found: said so, the map button is off', (t) async {
    final s = lang('az');
    await open(t, loadPage(cargo()));
    expect(page(t), contains(esc(s.t('map_unavailable'))));
    expect(page(t), isNot(contains('data-a="map"')));
    expect(page(t), isNot(contains('data-a="nav"')));
  });

  testWidgets('my own load: offers are answered from the page, only the waiting ones', (t) async {
    final log = <String>[];
    await open(t, loadPage(cargo(), own: true, log: log), offers: [offer('1', 'pending'), offer('2', 'rejected')]);
    final html = page(t);
    expect('data-a="offer-chat"'.allMatches(html).length, 2);
    expect('data-a="offer-yes"'.allMatches(html).length, 1);
    view(t).onTap('offer-yes', '1');
    view(t).onTap('offer-no', '1');
    view(t).onTap('offer-chat', 'k2');
    expect(log, ['1 accepted', '1 rejected', 'chat k2']);
  });
}
