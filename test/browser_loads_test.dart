// Yüklər on a page the phone's own browser scrolls (owner, 27.12.2026,
// "Bəli, 1-ci mərhələyə başla"): stage 1, an admin's trial behind his switch.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/core/localization/locale_controller.dart';
import 'package:freightlink/core/perf/scroll_perf.dart';
import 'package:freightlink/features/auth/domain/app_user.dart';
import 'package:freightlink/features/auth/presentation/providers/auth_providers.dart';
import 'package:freightlink/features/cargo/data/cargo_media_repository.dart';
import 'package:freightlink/features/cargo/domain/cargo_categories.dart';
import 'package:freightlink/features/cargo/domain/vip_rows.dart';
import 'package:freightlink/features/cargo/presentation/browser_loads/browser_loads_html.dart';
import 'package:freightlink/features/cargo/presentation/browser_loads/browser_loads_page.dart';
import 'package:freightlink/features/cargo/presentation/browser_loads/browser_loads_state.dart';
import 'package:freightlink/features/cargo/presentation/browser_loads/browser_loads_switch.dart';
import 'package:freightlink/features/cargo/presentation/browser_loads/browser_view_stub.dart';
import 'package:freightlink/features/cargo/presentation/providers/cargo_media_providers.dart';
import 'package:freightlink/features/cargo/presentation/providers/cargo_providers.dart';
import 'package:freightlink/features/cargo/presentation/providers/category_providers.dart';
import 'package:freightlink/features/cargo/presentation/widgets/cargo_card.dart';
import 'package:freightlink/features/empty_trucks/data/empty_truck_repository.dart';
import 'package:freightlink/features/empty_trucks/domain/empty_truck.dart';
import 'package:freightlink/features/empty_trucks/presentation/empty_truck_widgets.dart';
import 'package:freightlink/features/favorites/favorites.dart';
import 'package:freightlink/features/notices/notices.dart';
import 'package:freightlink/features/promo/promo_cross.dart';
import 'package:freightlink/models/cargo_model.dart';
import 'package:freightlink/repositories/profile_repository.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

String src(String p) => File(p).readAsStringSync();
AppStrings lang(String l) => AppStrings(Map<String, String>.from(jsonDecode(src('assets/i18n/$l.json')) as Map));

CargoModel load(String id, {String city = 'Baku', String? type = 'ref', bool vip = false, double kg = 22000}) => CargoModel.fromJson({
      'id': id,
      'owner_id': 'o1',
      'pickup_country': 'Azerbaijan',
      'pickup_city': city,
      'destination_country': 'Russia',
      'destination_city': 'Saint Petersburg',
      'weight_kg': kg,
      'pickup_date': '2026-11-30',
      'offered_price': 5100,
      'currency': 'USD',
      'truck_type': type,
      'created_at': '2026-11-16T10:00:00Z',
      if (vip) 'is_featured': true,
      if (vip) 'featured_until': '2099-01-01T00:00:00Z',
    });

class _Media implements CargoMediaRepository {
  @override
  Future<Set<String>> favoriteIds() async => const {'c1'};
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

EmptyTruck truck(String id, {String owner = 'o1', String city = 'Baku', String type = 'ref', String? phone = '+994501112233', DateTime? from}) =>
    EmptyTruck(
      id: id,
      ownerId: owner,
      fromCity: city,
      fromCountry: 'Azerbaijan',
      fromCode: 'AZ',
      toCity: 'Istanbul',
      toCountry: 'Turkey',
      toCode: 'TR',
      truckType: type,
      freeTons: 20,
      phone: phone,
      availableFrom: from,
      createdAt: DateTime(2026, 12, 1),
    );

Widget host(Widget child, AppStrings s,
        {String poster = 'Aysel Muradova',
        List<EmptyTruck>? trucks = const [],
        List<EmptyTruck> mine = const [],
        List<PlaceCrossItem> places = const [],
        bool verified = false}) =>
    ProviderScope(
      overrides: [
        stringsProvider.overrideWithValue(s),
        allCargoTemplatesProvider.overrideWith((ref) async => const []),
        cargoFavoriteIdsProvider.overrideWith((ref) => CargoFavoritesController(_Media())),
        publicProfileProvider.overrideWith((ref, id) async => PublicProfile(id: id, fullName: poster, isVerified: verified)),
        emptyTrucksProvider.overrideWith((ref) async => trucks ?? (throw 'offline')),
        myEmptyTrucksProvider.overrideWith((ref) async => mine),
        placeCrossProvider.overrideWith((ref, place) async => place == 'loads' ? places : const []),
        userFavoritesProvider.overrideWith((ref) async => const [(FavKind.user, 'o2')]),
        registeredUsersCountProvider.overrideWith((ref) async => 11280),
        truckAdsCountProvider.overrideWith((ref) async => 7),
        unreadNoticesProvider.overrideWithValue(3),
        authStateProvider.overrideWith(
            (ref) => Stream.value(const AppUser(id: 'u2', email: 'a@b.az', fullName: 'A', role: 'admin', isVerified: false))),
      ],
      child: MaterialApp(home: child),
    );

BrowserLoadsState state(List<CargoModel> l,
        {BrowserLoadsPhase phase = BrowserLoadsPhase.list, bool more = false, VoidCallback? onMore, VoidCallback? onReset}) =>
    BrowserLoadsState(
      phase: phase,
      loads: l,
      rows: buildLoadRows(l, columns: 1, now: DateTime(2026, 11, 17), rotation: 0),
      more: more,
      onMore: onMore,
      onReset: onReset ?? () {},
      onRefresh: () async {},
      openLoads: '65',
      results: '65 nəticə',
      anyFilter: false,
    );

BrowserPageView view(WidgetTester t) => t.widget<BrowserPageView>(find.byType(BrowserPageView));
String page(WidgetTester t) => view(t).blocks.map((b) => b.html).join('\n');
List<String> cards(WidgetTester t) => [for (final b in view(t).blocks) if (b.key.startsWith('load-')) b.key.substring(5)];

Future<void> open(WidgetTester t, BrowserLoadsState st, {AppStrings? s, String poster = 'Aysel Muradova'}) async {
  await t.pumpWidget(host(BrowserLoadsPage(state: st), s ?? lang('az'), poster: poster));
  for (var i = 0; i < 4; i++) {
    await t.pump();
  }
}

void main() {
  setUpAll(() => initializeDateFormatting());

  test('everybody has the classic page: the switch is off by default and kept on the device', () async {
    SharedPreferences.setMockInitialValues({});
    await PerfFlags.load();
    expect(PerfFlags.browserFeed.value, isFalse);
    await PerfFlags.set('feed', true);
    PerfFlags.browserFeed.value = false;
    await PerfFlags.load();
    expect(PerfFlags.browserFeed.value, isTrue);
    // Never outside the browser (the store app), whatever the switch says.
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(browserLoadsOnProvider), isFalse);
    expect(PerfFlags.summary, 'browser_feed'); // the report says which page it was
    await PerfFlags.set('feed', false);
  });

  test('admins only; the part is downloaded only with the switch on; the classic page is the fallback', () {
    final sw = src('lib/features/cargo/presentation/browser_loads/browser_loads_switch.dart');
    expect(sw, contains('if (!kIsWeb || !PerfFlags.browserFeed.value) return false;'));
    expect(sw, contains('return me.role == AppConstants.roleAdmin;'));
    final p = src('lib/features/cargo/presentation/cargo_marketplace_screen.dart');
    expect(p, contains("import 'browser_loads/browser_loads_page.dart' deferred as browser;"));
    expect(p, contains('if (ref.watch(browserLoadsOnProvider))'));
    expect(p, contains('PerfFlags.browserFeed.value = false;'));
    expect(p, contains('CustomScrollView('), reason: 'the classic list stays');
  });

  testWidgets('a card says exactly what the classic row says, in six languages', (t) async {
    for (final l in ['az', 'tr', 'en', 'ru', 'ka', 'zh']) {
      for (final c in [load('c1'), load('c2', type: null, kg: 800), load('c3', type: 'Açıq platforma', kg: 21500)]) {
        final s = lang(l);
        await t.pumpWidget(host(Scaffold(body: CargoListRow(cargo: c, strings: s, onTap: () {})), s));
        await t.pump();
        await t.pump();
        final texts = [
          for (final w in t.widgetList<Text>(find.descendant(of: find.byType(CargoListRow), matching: find.byType(Text))))
            if (w.data != null) w.data!
        ];
        expect(texts.length, greaterThan(4));
        await t.pumpWidget(const SizedBox());
        await open(t, state([c]), s: s);
        final html = view(t).blocks.firstWhere((b) => b.key == 'load-${c.id}').html;
        for (final x in texts) {
          expect(html, contains('>${esc(x)}<'), reason: '$l: $x');
        }
        await t.pumpWidget(const SizedBox());
      }
    }
  });

  testWidgets('what a user typed is never read as code', (t) async {
    const bad = '<img src=x onerror="alert(1)">';
    await open(t, state([load('c1', city: bad)]), poster: '<b>"x');
    expect(page(t), isNot(contains('<img src=x')));
    expect(page(t), contains('&lt;img src=x onerror=&quot;alert(1)&quot;'));
    expect(safeImageUrl('javascript:alert(1)'), isNull);
    expect(safeImageUrl('data:text/html,x'), isNull);
    expect(safeImageUrl('https://a.b/c.png?v=1'), 'https://a.b/c.png?v=1');
    final a = avatarHtml(url: 'https://a.b/c.png?x="><script>', lightUrl: null, initials: '<', radius: 10);
    expect(a, isNot(contains('<script>')));
  });

  test('the phone never darkens the day look by itself (Safari 27.3, owner 27.12.2026)', () {
    expect(browserPageCss(asset: (a) => a), contains('.blp.day{color-scheme:only light}'));
    final v = src('lib/features/cargo/presentation/browser_loads/browser_view_web.dart');
    expect(v, contains("setProperty('color-scheme', 'only light')"));
    expect(v, contains('_keepLight(widget.day);'));
    // The whole site by day (start-up screen, Safari's bars); never at night.
    final html = src('web/index.html');
    expect(html, contains('html.day { color-scheme: only light; }'));
    expect('color-scheme: only light;'.allMatches(html).length, 1);
  });

  testWidgets('the same order, counters, tiles; the liked heart; notices', (t) async {
    final l = [load('n0'), load('c1'), load('v0', vip: true)];
    await open(t, state(l));
    expect(cards(t), [for (final r in buildLoadRows(l, columns: 1, now: DateTime(2026, 11, 17), rotation: 0)) l[r.single.index].id]);
    final h = page(t);
    for (final x in ['65', '11,280', '7', '3', '65 nəticə']) {
      expect(h, contains('>$x<'));
    }
    for (final c in kCategoryChoices) {
      expect(h, contains('data-a="type" data-v="$c"'));
    }
    String card(String id) => view(t).blocks.firstWhere((b) => b.key == 'load-$id').html;
    expect(card('c1'), contains('aria-pressed="true"'));
    expect(card('n0'), contains('aria-pressed="false"'));
    expect(card('v0'), contains('promo_vip.png'));
    expect(card('n0'), isNot(contains('promo_vip.png')));
  });

  testWidgets('a load type tapped: chosen, tapped again: off (as the classic tiles)', (t) async {
    await open(t, state([load('c1')]));
    final c = ProviderScope.containerOf(t.element(find.byType(BrowserLoadsPage)));
    view(t).onTap('type', 'ref');
    await t.pump();
    expect(c.read(cargoCategoryFilterProvider).truckType, 'ref');
    expect(page(t), contains('class="tap on" data-a="type" data-v="ref"'));
    view(t).onTap('type', 'ref');
    await t.pump();
    expect(c.read(cargoCategoryFilterProvider).isActive, isFalse);
    view(t).onTap('section-carriers', '');
    expect(c.read(loadsSectionProvider), LoadsSection.carriers);
  });

  testWidgets('40 cards at once, the rest near the end; then the next page is asked for', (t) async {
    var asked = 0;
    await open(t, state([for (var i = 0; i < 60; i++) load('n$i')], more: true, onMore: () => asked++));
    expect(cards(t).length, 40);
    expect(page(t), contains('data-more'));
    view(t).onNearEnd();
    await t.pump();
    expect(cards(t).length, 60);
    expect(asked, 0);
    view(t).onNearEnd();
    expect(asked, 1);
  });

  testWidgets('loading, no result, empty, error', (t) async {
    final s = lang('az');
    for (final (phase, text) in [
      (BrowserLoadsPhase.loading, 'class="wait"'),
      (BrowserLoadsPhase.noResults, esc(s.t('route_no_results'))),
      (BrowserLoadsPhase.empty, esc(s.t('home_empty_title'))),
      (BrowserLoadsPhase.error, esc(s.t('home_error_loading'))),
    ]) {
      await open(t, state(const [], phase: phase));
      expect(page(t), contains(text));
      expect(page(t), isNot(contains('data-more')));
    }
  });

  Future<void> openCarriers(WidgetTester t, AppStrings s, {List<EmptyTruck>? trucks = const [], List<EmptyTruck> mine = const [], bool verified = false}) async {
    await t.pumpWidget(host(BrowserLoadsPage(state: state([load('c1')])), s, trucks: trucks, mine: mine, verified: verified));
    await t.pump();
    view(t).onTap('section-carriers', '');
    for (var i = 0; i < 4; i++) {
      await t.pump();
    }
  }

  testWidgets('Daşıyıcılar: a card says exactly what the classic card says, in six languages', (t) async {
    t.view.physicalSize = const Size(1200, 2400);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    for (final l in ['az', 'tr', 'en', 'ru', 'ka', 'zh']) {
      final s = lang(l);
      for (final e in [
        truck('t1'),
        truck('t2', phone: null, from: DateTime(2030, 11, 25)),
        truck('t3', owner: 'u2'), // one's own ad
      ]) {
        await t.pumpWidget(host(Scaffold(body: EmptyTruckCarrierCard(truck: e, strings: s, onTap: () {})), s, verified: true));
        for (var i = 0; i < 4; i++) {
          await t.pump();
        }
        final texts = [for (final w in t.widgetList<Text>(find.byType(Text))) if (w.data != null) w.data!];
        expect(texts.length, greaterThan(5));
        await t.pumpWidget(const SizedBox());
        await openCarriers(t, s, trucks: [e], verified: true);
        final html = view(t).blocks.firstWhere((b) => b.key == 'truck-${e.id}').html;
        for (final x in texts) {
          expect(html, contains('>${esc(x)}<'), reason: '$l: $x');
        }
        expect(html.contains('data-a="call"'), e.id == 't1');
        expect(html.contains('data-a="like-user"'), e.ownerId != 'u2');
        expect(html.contains('data-a="truck-edit"'), e.ownerId == 'u2');
        expect(html, isNot(contains('501112233')), reason: 'the number never stands in the page');
        expect(html, contains('class="ver"'));
        await t.pumpWidget(const SizedBox());
      }
    }
  });

  testWidgets('Daşıyıcılar: title, count, own ads, the orange +, the way back to Yüklər', (t) async {
    final s = lang('az');
    await openCarriers(t, s, trucks: [truck('t1'), truck('t2', owner: 'o2', city: '<b>x')], mine: [truck('m1')]);
    expect(page(t), contains('<h1>${esc(s.t('et_list_title'))}</h1>'));
    expect(page(t), contains('>${esc(s.t('home_results', {'count': '2'}))}<'));
    expect(page(t), contains(esc(s.t('et_mine_count', {'n': '1'}))));
    expect(view(t).blocks.first.html, contains(esc(s.t('et_add_button'))));
    expect(page(t), isNot(contains('<b>x')));
    expect(cards(t), isEmpty);
    expect(view(t).blocks.firstWhere((b) => b.key == 'truck-t2').html, contains('aria-pressed="true"'));
    expect(view(t).blocks.firstWhere((b) => b.key == 'truck-t1').html, contains('aria-pressed="false"'));
    view(t).onTap('section-loads', '');
    await t.pump();
    expect(cards(t), ['c1']);
    expect(view(t).blocks.first.html, contains(esc(s.t('home_add_load'))));
  });

  testWidgets('Daşıyıcılar: none, not loaded, more than 40', (t) async {
    final s = lang('az');
    await openCarriers(t, s);
    expect(page(t), contains(esc(s.t('et_empty'))));
    await t.pumpWidget(const SizedBox());
    await openCarriers(t, s, trucks: null);
    expect(page(t), contains('data-a="trucks-retry"'));
    await t.pumpWidget(const SizedBox());
    await openCarriers(t, s, trucks: [for (var i = 0; i < 50; i++) truck('t$i')]);
    int n() => view(t).blocks.where((b) => b.key.startsWith('truck-')).length;
    expect(n(), 40);
    view(t).onNearEnd();
    await t.pump();
    expect(n(), 50);
    expect(page(t), isNot(contains('data-more')));
  });

  testWidgets('the Premium places card stands above the loads only when there is one', (t) async {
    final s = lang('az');
    await open(t, state([load('c1')]));
    expect(page(t), isNot(contains('class="ads"')));
    await t.pumpWidget(const SizedBox());
    const places = [
      PlaceCrossItem(kind: 'service', id: 's1', name: 'Usta <i>', city: 'Bakı'),
      PlaceCrossItem(kind: 'tirpark', id: 'p1', name: 'Park', city: 'Gəncə'),
    ];
    await t.pumpWidget(host(BrowserLoadsPage(state: state([load('c1')])), s, places: places));
    for (var i = 0; i < 4; i++) {
      await t.pump();
    }
    final keys = [for (final b in view(t).blocks) b.key];
    expect(keys.indexOf('ads'), keys.indexOf('load-c1') - 1);
    final h = view(t).blocks.firstWhere((b) => b.key == 'ads').html;
    for (final x in ['data-v="/service/s1"', 'data-v="/tirpark/p/p1"', 'Usta &lt;i&gt;', '>Gəncə<', '>${esc(s.t('pp_ad').toUpperCase())}<', 'class="dots"']) {
      expect(h, contains(x));
    }
  });

  test('pull to refresh: from the top only, never sideways, never under a sheet, asks everything the classic page asks', () {
    final v = src('lib/features/cargo/presentation/browser_loads/browser_view_web.dart');
    expect(v, contains('_covered || _refreshing || _scr!.scrollTop > 0'));
    expect(v, contains('dx > dy && dx > 8'));
    final p = src('lib/features/cargo/presentation/cargo_marketplace_screen.dart');
    expect('onRefresh: refresh,'.allMatches(p).length, 2);
  });
}
