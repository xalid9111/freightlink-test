// TIR Bazarı ad page (owner, 30.11.2026, Android at text size 5, Russian):
// the place text stood one or two letters a line beside "Показать на
// карте" and the owner's buttons broke inside words. Six languages × five
// text sizes × narrow to normal phones: the place keeps a readable width,
// no overflow, the owner's labels take at most two lines; a normal phone at
// a normal size keeps the old single row.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/features/market/presentation/market_narrow_layout.dart';

AppStrings _lang(String l) =>
    AppStrings(Map<String, String>.from(jsonDecode(File('assets/i18n/$l.json').readAsStringSync()) as Map));

Future<void> _loadFonts() async {
  final arial = FontLoader('Arial'); // the app's font (Liberation Sans)
  for (final f in ['Regular', 'Bold']) {
    arial.addFont(Future.value(ByteData.sublistView(File('assets/fonts/LiberationSans-$f.ttf').readAsBytesSync())));
  }
  await arial.load();
}

final _theme = ThemeData(fontFamily: 'Arial');

Widget _host(double w, double k, Widget child) => MaterialApp(
      key: UniqueKey(),
      theme: _theme,
      home: MediaQuery(
        data: MediaQueryData(size: Size(w, 900), textScaler: TextScaler.linear(k)),
        child: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: child)),
      ),
    );

void main() {
  setUpAll(_loadFonts);
  const scales = [0.9, 1.0, 1.08, 1.15, 1.25]; // Profil → text size 1 … 5
  const widths = [320.0, 360.0, 390.0, 412.0];
  for (final l in ['az', 'tr', 'en', 'ru', 'ka', 'zh']) {
    testWidgets('$l: the place card never squeezes the place text', (t) async {
      final s = _lang(l);
      for (final w in widths) {
        for (final k in scales) {
          await t.binding.setSurfaceSize(Size(w, 900));
          await t.pumpWidget(_host(
            w,
            k,
            MarketLocationCard(
              place: 'Баку, Азербайджан',
              note: s.t('mk_location_city_only'),
              mapLabel: s.t('mk_show_on_map'),
              onMap: () {},
            ),
          ));
          expect(t.takeException(), isNull, reason: '$l $w × $k');
          final col = find.ancestor(of: find.byKey(const ValueKey('mk-place-text')), matching: find.byType(Column)).first;
          expect(t.getSize(col).width, greaterThanOrEqualTo(kMarketPlaceMinWidth), reason: '$l $w × $k');
          expect(find.byKey(const ValueKey('mk-show-map')), findsOneWidget);
        }
      }
      await t.binding.setSurfaceSize(null);
    });

    testWidgets('$l: the owner buttons never break into many lines', (t) async {
      final s = _lang(l);
      for (final w in widths) {
        for (final k in scales) {
          for (final active in [true, false]) {
            await t.binding.setSurfaceSize(Size(w, 900));
            await t.pumpWidget(_host(
              w,
              k,
              MarketOwnerButtons(
                editLabel: s.t('mk_edit'),
                onEdit: () {},
                soldLabel: s.t('mk_mark_sold'),
                onSold: active ? () {} : null,
                deleteTooltip: s.t('mk_delete'),
                onDelete: () {},
              ),
            ));
            expect(t.takeException(), isNull, reason: '$l $w × $k');
            final lineH = 14 * k * 1.45;
            for (final label in [s.t('mk_edit'), if (active) s.t('mk_mark_sold')]) {
              final h = t.getSize(find.text(label)).height;
              expect(h, lessThanOrEqualTo(lineH * 2 + 1), reason: '$l $w × $k "$label": at most two lines (was $h)');
            }
          }
        }
      }
      await t.binding.setSurfaceSize(null);
    });
  }

  test('the map button goes under the place only when the text would be squeezed', () {
    expect(marketLocationStacked(innerWidth: 330, buttonWidth: 150), isFalse);
    expect(marketLocationStacked(innerWidth: 290, buttonWidth: 220), isTrue);
  });

  testWidgets("the owner's phone (ru, text size 5) puts the map button under the place", (t) async {
    final s = _lang('ru');
    await t.binding.setSurfaceSize(const Size(360, 900));
    await t.pumpWidget(_host(
      360,
      1.25,
      MarketLocationCard(place: 'Баку, Азербайджан', note: s.t('mk_location_city_only'), mapLabel: s.t('mk_show_on_map'), onMap: () {}),
    ));
    expect(find.byKey(const ValueKey('mk-location-stacked')), findsOneWidget);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('a wide screen keeps the old rows', (t) async {
    final s = _lang('az');
    await t.binding.setSurfaceSize(const Size(700, 600));
    await t.pumpWidget(MaterialApp(
      theme: _theme,
      home: Scaffold(
        body: Column(children: [
          MarketLocationCard(place: 'Bakı', note: 'x', mapLabel: s.t('mk_show_on_map'), onMap: () {}),
          MarketOwnerButtons(
            editLabel: s.t('mk_edit'),
            onEdit: () {},
            soldLabel: s.t('mk_mark_sold'),
            onSold: () {},
            deleteTooltip: s.t('mk_delete'),
            onDelete: () {},
          ),
        ]),
      ),
    ));
    expect(find.byKey(const ValueKey('mk-location-stacked')), findsNothing);
    expect(find.byKey(const ValueKey('mk-owner-stacked')), findsNothing);
    await t.binding.setSurfaceSize(null);
  });
}
