// TIR Bazarı on the phone's design (owner's picture, 14.12.2026): no banner
// and no big "Elan yerləşdir"; header, Premium · Sifarişlə · Kredit, the
// search, "Bütün elanlar n" + "Elanlarım ›", the cards on their own ground
// and the orange "+". The quick filters set the feed's filter; Premium and
// Kredit stay grey until SQL 0154 is run. Six languages, narrow phone.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/core/localization/locale_controller.dart';
import 'package:freightlink/features/market/domain/market_models.dart';
import 'package:freightlink/features/market/presentation/market_home_design.dart';

String src(String p) => File(p).readAsStringSync();
AppStrings lang(String l) => AppStrings(Map<String, String>.from(jsonDecode(src('assets/i18n/$l.json')) as Map));

Widget host(AppStrings s, Widget child, {double width = 320, double scale = 1}) => ProviderScope(
      overrides: [stringsProvider.overrideWithValue(s)],
      child: MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: Size(width, 800), textScaler: TextScaler.linear(scale)),
          child: Scaffold(body: Center(child: SizedBox(width: width - 28, child: child))),
        ),
      ),
    );

void main() {
  test('the quick filters go to the server only when on', () {
    const f = MarketFilter();
    expect(f.toParams().containsKey('p_premium_only'), isFalse);
    expect(f.toParams().containsKey('p_credit'), isFalse);
    final on = f.copyWith(premiumOnly: true, credit: true);
    expect(on.toParams()['p_premium_only'], isTrue);
    expect(on.toParams()['p_credit'], isTrue);
    expect(on == f, isFalse);
    expect(on.copyWith(premiumOnly: false, credit: false), f);
  });

  for (final l in ['az', 'tr', 'en', 'ru', 'ka', 'zh']) {
    for (final scale in [1.0, 1.25]) {
      testWidgets('quick filters + Bütün elanlar $l × $scale: no overflow', (t) async {
        final s = lang(l);
        await t.pumpWidget(host(
            s,
            Column(children: [
              MarketQuickFilters(s: s, filter: const MarketFilter(), flagsReady: true, onChanged: (_) {}),
              MarketAllAdsRow(s: s, count: 167540, onMine: () {}),
            ]),
            scale: scale));
        expect(t.takeException(), isNull);
        expect(find.byKey(const ValueKey('mk-my-ads')), findsOneWidget);
      });
    }
  }

  testWidgets('a tap turns each quick filter on and off', (t) async {
    final s = lang('az');
    MarketFilter? got;
    Future<void> pump(MarketFilter f, {bool ready = true}) =>
        t.pumpWidget(host(s, MarketQuickFilters(s: s, filter: f, flagsReady: ready, onChanged: (v) => got = v)));
    await pump(const MarketFilter());
    await t.tap(find.byKey(const ValueKey('mk-quick-premium')));
    expect(got!.premiumOnly, isTrue);
    await t.tap(find.byKey(const ValueKey('mk-quick-order')));
    expect(got!.availability, 'on_order');
    await t.tap(find.byKey(const ValueKey('mk-quick-credit')));
    expect(got!.credit, isTrue);
    await pump(const MarketFilter(availability: 'on_order'));
    await t.tap(find.byKey(const ValueKey('mk-quick-order')));
    expect(got!.availability, isNull);
    // Before SQL 0154: Premium and Kredit do nothing, Sifarişlə works.
    got = null;
    await pump(const MarketFilter(), ready: false);
    await t.tap(find.byKey(const ValueKey('mk-quick-premium')));
    await t.tap(find.byKey(const ValueKey('mk-quick-credit')));
    expect(got, isNull);
    await t.tap(find.byKey(const ValueKey('mk-quick-order')));
    expect(got!.availability, 'on_order');
  });

  test('wired: design only on the phone with the rail, banner and the big button only off it, "+" on it', () {
    final home = src('lib/features/market/presentation/market_home_screen.dart');
    expect(home, contains('final design = RailDesign.of(context) && rail > 0;'));
    expect(home, contains('if (!design) ...['));
    expect(home, contains('MarketAddRound(tooltip: s.t(\'mk_place_ad\'), onTap: () => openNewMarketAd(context, ref, s))'));
    expect(home, contains('PlaceCrossStrip(s: s, place: \'market\')'));
    expect(src('lib/core/router/side_rail_nav.dart'), contains('const Set<int> kRailDesignedTabs = {0, 6};'));
    final repo = src('lib/features/market/data/market_repository.dart');
    expect(repo, contains("rpc('market_search_flags', params: params)"));
    expect(src('supabase/migrations/0154_market_quick_filters.sql'), isNot(contains('drop ')));
  });
}
