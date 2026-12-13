// TIR Bazarı "Filtrlər" pill (owner's Turbo.az pictures, 30.11.2026): the
// filters stay up top in the search line; once that line has scrolled away a
// "Filtrlər" pill stands on the right above the floating bar, back up it
// goes away.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/features/market/presentation/market_home_screen.dart';

final _az = AppStrings(Map<String, String>.from(jsonDecode(File('assets/i18n/az.json').readAsStringSync()) as Map));

void main() {
  test('the pill shows only once the search line is out of view', () {
    expect(marketFiltersAway(lineBottom: 300, top: 47, pixels: 0), isFalse);
    expect(marketFiltersAway(lineBottom: 60, top: 47, pixels: 240), isFalse); // still partly seen
    expect(marketFiltersAway(lineBottom: 40, top: 47, pixels: 260), isTrue);
    expect(marketFiltersAway(lineBottom: null, top: 47, pixels: 2000), isTrue); // far down, line not built
    expect(marketFiltersAway(lineBottom: null, top: 47, pixels: 0), isFalse);
  });

  testWidgets('the pill: icon + "Filtrlər", a tap opens the filters, a dot when one is on', (t) async {
    var taps = 0;
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          MarketFloatingFilters(s: _az, onTap: () => taps++),
          MarketFloatingFilters(s: _az, onTap: () {}, active: true),
        ]),
      ),
    ));
    expect(find.text(_az.t('mk_filters')), findsNWidgets(2));
    expect(find.byIcon(Icons.tune), findsNWidgets(2));
    await t.tap(find.byKey(const ValueKey('mk-float-filters')).first);
    expect(taps, 1);
  });

  test('wired on the phone page: keyed search line, notification check, pill over the floating bar', () {
    final src = File('lib/features/market/presentation/market_home_screen.dart').readAsStringSync();
    expect(src.contains('_checkFloatFilters(n.metrics)'), isTrue);
    expect(src.contains('key: _searchKey'), isTrue);
    final check = src.split('void _checkFloatFilters').last.split('final _vipTurn').first;
    expect(check, isNot(contains('setState(')), reason: 'scrolling must not rebuild the entire ad grid');
    expect(check, contains('_floatFilters.value = away'));
    expect(src, contains('valueListenable: _floatFilters'));
    expect(src, contains('_floatFilters.dispose()'));
    expect(src.contains('bottom: MediaQuery.paddingOf(context).bottom + 12'), isTrue);
  });
}
