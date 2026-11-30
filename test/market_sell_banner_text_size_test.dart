// TIR Bazarı "Elan yerləşdir" (owner's picture, 30.11.2026: one big orange
// button across the page replaces the "Al və sat | Satış elanı yerləşdir"
// card; the type pills are gone from the classic page). All six languages,
// all five text sizes, narrow to normal phones: one line, never broken
// inside a word, never overflowing.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/features/market/presentation/market_home_screen.dart';

AppStrings _lang(String l) =>
    AppStrings(Map<String, String>.from(jsonDecode(File('assets/i18n/$l.json').readAsStringSync()) as Map));

void main() {
  const scales = [0.9, 1.0, 1.08, 1.15, 1.25]; // Profil → text size 1 … 5
  const widths = [320.0, 360.0, 390.0];
  for (final l in ['az', 'tr', 'en', 'ru', 'ka', 'zh']) {
    testWidgets('$l: every text size and phone width', (t) async {
      final s = _lang(l);
      for (final w in widths) {
        for (final k in scales) {
          await t.binding.setSurfaceSize(Size(w, 800));
          await t.pumpWidget(MaterialApp(
            key: UniqueKey(),
            home: MediaQuery(
              data: MediaQueryData(size: Size(w, 800), textScaler: TextScaler.linear(k)),
              child: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Align(alignment: Alignment.topCenter, child: MarketNewAdButton(s: s, onTap: () {})),
                ),
              ),
            ),
          ));
          expect(t.takeException(), isNull, reason: '$l $w × $k');
          expect(find.byKey(const ValueKey('mk-new-ad')), findsOneWidget);
          // The whole width of the page (minus its padding), one line.
          expect(t.getSize(find.byKey(const ValueKey('mk-new-ad'))).width, w - 32, reason: '$l $w × $k');
          final label = find.text(s.t('mk_place_ad'));
          expect(t.getSize(label).height, lessThan(19 * k * 1.6 + 1), reason: '$l $w × $k: one line');
        }
      }
      await t.binding.setSurfaceSize(null);
    });
  }

  test('the classic page has no type pills and no "Al və sat" card any more', () {
    final src = File('lib/features/market/presentation/market_home_screen.dart').readAsStringSync();
    expect(src.contains('class MarketSellBanner'), isFalse);
    expect(src.contains('MarketNewAdButton(s: s, onTap: () => openNewMarketAd(context, ref, s))'), isTrue);
    expect(src.contains('if (AppColors.neumorph) ...[\n                    SizedBox('), isTrue);
  });
}
