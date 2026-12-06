// TIR Bazarı (owner, 06.12.2026): "Buraxılış ili" from a turning wheel (the
// filters and the sale form), "Şəhər" from the city list (the filters), ✕ in
// the computer's search, the computer's "TIR axtar" without the chip rows and
// with "Elan sayı".
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/features/market/domain/market_models.dart';
import 'package:freightlink/features/market/presentation/market_home_screen.dart' show MarketFilterSheet;
import 'package:freightlink/features/market/presentation/market_pickers.dart';

const _s = AppStrings({});

Future<void> _host(WidgetTester t, Widget child) async {
  t.view.physicalSize = const Size(420, 2400);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(home: Scaffold(body: child)));
  await t.pump();
}

void main() {
  test('a min year after the max one: the two change places', () {
    expect(marketYearRange(2022, 2015), (2015, 2022));
    expect(marketYearRange(2015, 2022), (2015, 2022));
    expect(marketYearRange(null, 2015), (null, 2015));
    expect(marketYearRange(2015, null), (2015, null));
  });

  testWidgets('the filter: no text field for the years or the city', (t) async {
    await _host(t, const MarketFilterSheet(filter: MarketFilter(), s: _s));
    for (final e in t.widgetList<TextField>(find.byType(TextField))) {
      expect(e.decoration?.labelText, isNot(anyOf('mk_year_from', 'mk_year_to', 'mk_city')));
    }
    expect(find.byKey(const ValueKey('mk-filter-year-from')), findsOneWidget);
    expect(find.byKey(const ValueKey('mk-filter-year-to')), findsOneWidget);
    expect(find.byKey(const ValueKey('mk-filter-city')), findsOneWidget);
  });

  testWidgets('the wheel: "Hamısı" first, a turn picks a year, Hazırdır brings it back', (t) async {
    int? got = -1;
    await _host(
        t,
        StatefulBuilder(
            builder: (context, set) => MarketYearField(
                s: _s,
                label: 'mk_year_from',
                value: got == -1 ? null : got,
                decoration: const InputDecoration(labelText: 'mk_year_from'),
                onChanged: (v) => set(() => got = v))));
    await t.tap(find.byType(MarketYearField));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('mk-year-wheel')), findsOneWidget);
    expect(find.text('svc_all'), findsOneWidget);
    // One step down = the first year (next year).
    await t.drag(find.byKey(const ValueKey('mk-year-wheel')), const Offset(0, -40));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('mk-year-done')));
    await t.pumpAndSettle();
    expect(got, DateTime.now().year + 1);
    expect(find.text('${DateTime.now().year + 1}'), findsOneWidget);
    // Back to "Hamısı" = no year.
    await t.tap(find.byType(MarketYearField));
    await t.pumpAndSettle();
    await t.drag(find.byKey(const ValueKey('mk-year-wheel')), const Offset(0, 400));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('mk-year-done')));
    await t.pumpAndSettle();
    expect(got, isNull);
  });

  testWidgets('the sale form\'s wheel: no "Hamısı", the saved year comes first', (t) async {
    int? got;
    await _host(
        t,
        MarketYearField(
            s: _s,
            label: 'mk_year',
            value: 2018,
            allowAll: false,
            decoration: const InputDecoration(labelText: 'mk_year'),
            onChanged: (v) => got = v));
    await t.tap(find.byType(MarketYearField));
    await t.pumpAndSettle();
    expect(find.text('svc_all'), findsNothing);
    await t.tap(find.byKey(const ValueKey('mk-year-done')));
    await t.pumpAndSettle();
    expect(got, 2018);
  });

  testWidgets('the city: shown with its flag, ✕ takes it off', (t) async {
    String? city = 'Baku';
    await _host(
        t,
        StatefulBuilder(
            builder: (context, set) => MarketCityField(
                s: _s,
                city: city,
                decoration: const InputDecoration(labelText: 'mk_city'),
                onChanged: (v) => set(() => city = v))));
    expect(t.widget<Text>(find.byKey(const ValueKey('mk-city-value'))).data, contains('🇦🇿'));
    await t.tap(find.byKey(const ValueKey('mk-city-clear')));
    await t.pump();
    expect(city, isNull);
    expect(find.byKey(const ValueKey('mk-city-clear')), findsNothing);
  });

  test('wired: the sale form, the computer\'s search panel, ✕, Elan sayı', () {
    final form = File('lib/features/market/presentation/market_edit_screen.dart').readAsStringSync();
    expect(form, contains("key: const ValueKey('mk-form-year')"));
    expect(form, contains('allowAll: false'));
    final desk = File('lib/features/market/presentation/market_home_desktop.dart').readAsStringSync();
    expect(desk, isNot(contains('_BrandChips')));
    expect(desk, contains("key: const ValueKey('desk-mk-city')"));
    expect(desk, contains("key: const ValueKey('desk-mk-year-from')"));
    expect(desk, contains("key: const ValueKey('desk-market-search-clear')"));
    expect(desk, contains('const MarketAdCount()'));
    expect(desk, isNot(contains('keyboardType: TextInputType.number, decoration: deco(\'mk_year')));
    final repo = File('lib/features/market/data/market_repository.dart').readAsStringSync();
    expect(repo, contains(".eq('status', 'active').limit(1).count(CountOption.exact)"));
    for (final lang in ['az', 'tr', 'en', 'ru', 'ka', 'zh']) {
      expect(File('assets/i18n/$lang.json').readAsStringSync(), contains('"mk_ad_count"'), reason: lang);
    }
  });
}
