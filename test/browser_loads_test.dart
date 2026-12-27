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
import 'package:freightlink/features/notices/notices.dart';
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

Widget host(Widget child, AppStrings s, {String poster = 'Aysel Muradova'}) => ProviderScope(
      overrides: [
        stringsProvider.overrideWithValue(s),
        allCargoTemplatesProvider.overrideWith((ref) async => const []),
        cargoFavoriteIdsProvider.overrideWith((ref) => CargoFavoritesController(_Media())),
        publicProfileProvider.overrideWith((ref, id) async => PublicProfile(id: id, fullName: poster)),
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
      onCarriers: () {},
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
    expect(p, contains('if (!carriers && ref.watch(browserLoadsOnProvider))'));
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
}
