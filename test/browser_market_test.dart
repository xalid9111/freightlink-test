// TIR Bazarı on a page the phone's own browser scrolls (owner, 27.12.2026,
// "bəli, TIR Bazarı səhifəsinə başla"): an admin's trial behind the same switch.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/core/localization/locale_controller.dart';
import 'package:freightlink/core/widgets/page_hero.dart';
import 'package:freightlink/features/auth/domain/app_user.dart';
import 'package:freightlink/features/auth/presentation/providers/auth_providers.dart';
import 'package:freightlink/features/cargo/presentation/browser_loads/browser_loads_html.dart' show esc;
import 'package:freightlink/features/cargo/presentation/browser_loads/browser_view_stub.dart';
import 'package:freightlink/features/market/data/market_repository.dart';
import 'package:freightlink/features/market/domain/market_models.dart';
import 'package:freightlink/features/market/presentation/browser_market/browser_market_html.dart';
import 'package:freightlink/features/market/presentation/browser_market/browser_market_page.dart';
import 'package:freightlink/features/market/presentation/browser_market/browser_market_state.dart';
import 'package:freightlink/features/market/presentation/market_card.dart';
import 'package:freightlink/features/market/presentation/market_providers.dart';
import 'package:freightlink/features/notices/notices.dart';
import 'package:freightlink/features/promo/promo_cross.dart';

String src(String p) => File(p).readAsStringSync();
AppStrings lang(String l) => AppStrings(Map<String, String>.from(jsonDecode(src('assets/i18n/$l.json')) as Map));

MarketListing ad(String id, {Map<String, dynamic> more = const {}}) => MarketListing.fromJson({
      'id': id,
      'listing_no': 1,
      'owner_id': 'o1',
      'status': 'active',
      'category': 'truck',
      'brand': 'DAF',
      'model': 'XF 106',
      'year': 2017,
      'engine_l': 12.9,
      'mileage_km': 420000,
      'price': 45000,
      'currency': 'EUR',
      'country': 'AZ',
      'city': 'Baku',
      'created_at': DateTime.now().subtract(const Duration(hours: 5)).toIso8601String(),
      ...more,
    });

class _Repo implements MarketRepository {
  final toggled = <(String, bool)>[];
  @override
  Future<Set<String>> favoriteIds() async => {'a2'};
  @override
  Future<void> setFavorite(String id, bool on) async => toggled.add((id, on));
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

BrowserMarketState state(List<MarketListing> l,
        {bool loading = false, bool more = false, Object? error, MarketFilter filter = const MarketFilter(), String label = '', List<String>? log}) =>
    BrowserMarketState(
      feed: MarketFeedState(items: l, loading: loading, hasMore: more, error: error),
      entries: [for (final x in l) (x, false)],
      columns: 2,
      cardHeight: 240,
      filter: filter,
      searchLabel: label,
      onSearch: () => log?.add('search'),
      onFilters: () => log?.add('filters'),
      onClearSearch: () => log?.add('clear'),
      onClearBrand: () => log?.add('brand'),
      onNewAd: () => log?.add('new'),
      onMore: () => log?.add('more'),
      onRefresh: () async => log?.add('refresh'),
      onScrolling: (_) {},
    );

Widget host(Widget child, AppStrings s, {PageHero? hero, String role = 'admin', _Repo? repo}) => ProviderScope(
      overrides: [
        stringsProvider.overrideWithValue(s),
        marketRepositoryProvider.overrideWithValue(repo ?? _Repo()),
        marketFavoriteIdsProvider.overrideWith((ref) => MarketFavoritesController(ref.watch(marketRepositoryProvider))),
        pageHeroProvider.overrideWith((ref, p) async => hero),
        placeCrossProvider.overrideWith((ref, place) async => const []),
        promoCrossProvider.overrideWith((ref, place) async => const []),
        unreadNoticesProvider.overrideWithValue(3),
        authStateProvider.overrideWith((ref) => Stream.value(AppUser(id: 'u2', email: 'a@b.az', fullName: 'A', role: role, isVerified: false))),
      ],
      child: MaterialApp(home: child),
    );

BrowserPageView view(WidgetTester t) => t.widget<BrowserPageView>(find.byType(BrowserPageView));
String page(WidgetTester t) => view(t).blocks.map((b) => b.html).join('\n');

Future<void> open(WidgetTester t, BrowserMarketState st, {AppStrings? s, PageHero? hero, String role = 'admin', _Repo? repo}) async {
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(host(BrowserMarketPage(state: st), s ?? lang('az'), hero: hero, role: role, repo: repo));
  for (var i = 0; i < 4; i++) {
    await t.pump();
  }
}

void main() {
  test('only behind the admin switch, its own part, the classic page stays the fallback', () {
    final p = src('lib/features/market/presentation/market_home_screen.dart');
    expect(p, contains("import 'browser_market/browser_market_page.dart' deferred as browser;"));
    expect(p, contains('if (ref.watch(browserLoadsOnProvider))'));
    expect(p, contains('PerfFlags.browserFeed.value = false;'));
    expect(p, contains('CustomScrollView('));
    // The computer's page is decided first and never touched.
    expect(p.indexOf('return const MarketHomeDesktop();'), lessThan(p.indexOf('if (ref.watch(browserLoadsOnProvider))')));
  });

  testWidgets('a card says exactly what the classic card says, in six languages', (t) async {
    for (final l in ['az', 'tr', 'en', 'ru', 'ka', 'zh']) {
      final s = lang(l);
      for (final a in [
        ad('a1'),
        ad('a3', more: {'availability': 'on_order', 'barter': true, 'credit': true, 'year': null, 'engine_l': null, 'mileage_km': null, 'price': null}),
        ad('a4', more: {'status': 'sold', 'city': null, 'body_volume_m3': 30}),
      ]) {
        await t.pumpWidget(host(Scaffold(body: SizedBox(width: 170, height: 300, child: MarketFeedCard(l: a))), s));
        await t.pump();
        final texts = [
          for (final w in t.widgetList<Text>(find.descendant(of: find.byType(MarketFeedCard), matching: find.byType(Text))))
            if (w.data != null) w.data!
        ];
        expect(texts.length, greaterThan(2));
        await open(t, state([a]), s: s);
        final html = view(t).blocks.firstWhere((b) => b.key.startsWith('ad-')).html;
        for (final x in texts) {
          expect(html, contains('>${esc(x)}<'), reason: '$l: $x');
        }
      }
    }
  });

  testWidgets('marks, badges, the liked heart; a heart goes to the server', (t) async {
    final repo = _Repo();
    final until = DateTime.now().add(const Duration(days: 9)).toIso8601String();
    await open(t, state([ad('a1', more: {'is_vip': true, 'vip_until': until, 'premium_until': until, 'barter': true}), ad('a2')]), repo: repo);
    String card(String id) => view(t).blocks.firstWhere((b) => b.key == 'ad-$id-1').html;
    expect(card('a1'), contains('promo_premium.png'));
    expect(card('a1'), contains('promo_vip.png'));
    expect(card('a1'), contains('class="db"'));
    expect(card('a2'), isNot(contains('promo_')));
    expect(card('a1'), contains('aria-pressed="false"'));
    expect(card('a2'), contains('aria-pressed="true"'));
    expect(view(t).blocks.where((b) => b.cls == 'c1').length, 2);
    view(t).onTap('like', 'a1');
    await t.pump();
    expect(repo.toggled, [('a1', true)]);
    expect(card('a1'), contains('aria-pressed="true"'));
  });

  testWidgets('every place of an ad has its own key, also when a VIP ad comes again', (t) async {
    final a = ad('a1');
    await open(t, state([a, ad('a2'), a]));
    expect([for (final b in view(t).blocks) if (b.cls == 'c1') b.key], ['ad-a1-1', 'ad-a2-1', 'ad-a1-2']);
  });

  testWidgets('what a user typed is never read as code', (t) async {
    const bad = '<img src=x onerror="alert(1)">';
    await open(t, state([ad('a1', more: {'brand': bad, 'photos': ['javascript:alert(1)']})], label: bad, filter: const MarketFilter(brand: bad)));
    expect(page(t), isNot(contains('<img src=x')));
    expect(page(t), isNot(contains('javascript:')));
    expect(photoHtml('https://a.b/c.png"><script>', null), isNot(contains('<script>')));
  });

  testWidgets('loading, error (asked again only on a scroll or a tap), empty, more', (t) async {
    final s = lang('az');
    await open(t, state(const [], loading: true));
    expect(page(t), contains('class="wait big"'));
    await open(t, state(const [], error: 'x'));
    expect(page(t), contains(esc(s.t('home_error_loading'))));
    expect(page(t), contains('data-a="retry"'));
    expect(page(t), isNot(contains('data-more')));
    await open(t, state(const []));
    expect(page(t), contains(esc(s.t('mk_empty'))));
    await open(t, state([ad('a1')], more: true));
    expect(page(t), contains('data-more=""'));
    await open(t, state([ad('a1')], more: true, error: 'x'));
    expect(page(t), contains('data-more="scroll"'));
    await open(t, state([ad('a1')]));
    expect(page(t), isNot(contains('data-more')));
    final v = src('lib/features/cargo/presentation/browser_loads/browser_view_web.dart');
    expect(v, contains("!scrolled && more.getAttribute('data-more') == 'scroll'"));
  });

  testWidgets('banner: words with the picture, only the ground until known, the pencil for admins only', (t) async {
    const url = 'https://x.supabase.co/storage/v1/object/public/market-photos/u/hero_1.png';
    await open(t, state([ad('a1')]), hero: const PageHero(imageUrl: url, title: 'Başlıq <b>', focusX: .5, zoom: 1.2));
    var h = page(t);
    expect(h, contains('class="ban pic"'));
    expect(h, contains('/render/image/public/market-photos/u/hero_1.png?width='));
    expect(h, contains('data-o="$url"'));
    expect(h, contains('object-position:75.00% 50.00%;transform:scale(1.2)'));
    expect(h, contains('Başlıq &lt;b&gt;'));
    expect(h, contains('data-a="hero-edit"'));
    await open(t, state([ad('a1')]), hero: const PageHero(imageUrl: url, showText: false), role: 'driver');
    h = page(t);
    expect(h, isNot(contains('class="wd')));
    expect(h, isNot(contains('hero-edit')));
    expect(marketPageCss, contains('.mkt .pic .gi,.mkt .pic .wd{visibility:hidden}'));
    expect(marketBannerHtml(photo: null, light: null, place: '', zoom: 1, known: false, texts: false, kicker: 'K', title: 'T', accent: 'A', subtitle: 'S', icon: 1, pencil: 2, editLabel: null),
        '<div class="ban"></div>');
  });

  testWidgets('search line, filters, chosen brand and the buttons do what the classic ones do', (t) async {
    final s = lang('az');
    final log = <String>[];
    await open(t, state([ad('a1')], log: log));
    expect(page(t), contains(esc(s.t('mk_search_hint'))));
    expect(page(t), isNot(contains('search-clear')));
    expect(page(t), isNot(contains('brand-clear')));
    expect(view(t).floating, isNot(contains('<u></u>')));
    expect(view(t).floatAfter, 'search');
    await open(t, state([ad('a1')], log: log, label: 'DAF XF 106', filter: const MarketFilter(brand: 'DAF', model: 'XF 106', minPrice: 5)));
    expect(page(t), contains('<span>DAF XF 106</span>'));
    expect(view(t).floating, contains('<u></u>'));
    for (final a in ['search', 'filters', 'search-clear', 'brand-clear', 'new', 'retry']) {
      view(t).onTap(a, '');
    }
    view(t).onNearEnd();
    await view(t).onRefresh!();
    expect(log, ['search', 'filters', 'clear', 'brand', 'new', 'refresh', 'more', 'refresh']);
  });
}
