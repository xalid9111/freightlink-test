// Soft scroll edges on Yüklər (owner, 01.12.2026): no shade at the start (the
// logo / title stand clear), the top shade once scrolled, the bottom shade
// only while more is below; taps go through; the page's own colour.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/theme/app_theme.dart';
import 'package:freightlink/core/widgets/scroll_edge_fade.dart';

double _op(WidgetTester t, String k) => t.widget<AnimatedOpacity>(find.byKey(ValueKey(k))).opacity;

void main() {
  tearDown(() => AppColors.use(AppPalette.dark));

  for (final p in [AppPalette.dark, AppPalette.light, AppPalette.neuDark]) {
    testWidgets('edges follow the scroll (${p.isDay ? 'day' : 'night'}${p.neumorph ? ' neu' : ''})', (t) async {
      AppColors.use(p);
      var taps = 0;
      final c = ScrollController();
      await t.pumpWidget(MaterialApp(
        home: Scaffold(
          body: ScrollEdgeFade(
            child: ListView(controller: c, children: [
              ElevatedButton(key: const ValueKey('first'), onPressed: () => taps++, child: const Text('top')),
              for (var i = 0; i < 40; i++) SizedBox(height: 60, child: Text('row $i')),
            ]),
          ),
        ),
      ));
      await t.pumpAndSettle();
      // At the start: the top stays clear, more below → bottom shade.
      expect(_op(t, 'edge-fade-top'), 0);
      expect(_op(t, 'edge-fade-bottom'), 1);
      // The shade never takes a tap (the button sits right under it).
      await t.tap(find.byKey(const ValueKey('first')));
      expect(taps, 1);
      c.jumpTo(300);
      await t.pumpAndSettle();
      expect(_op(t, 'edge-fade-top'), 1);
      c.jumpTo(c.position.maxScrollExtent);
      await t.pumpAndSettle();
      expect(_op(t, 'edge-fade-bottom'), 0);
      final box = t.widget<DecoratedBox>(find.descendant(of: find.byKey(const ValueKey('edge-fade-top')), matching: find.byType(DecoratedBox)));
      final g = (box.decoration as BoxDecoration).gradient! as LinearGradient;
      expect(g.colors.first, AppColors.background);
      expect(g.colors.last.a, 0);
    });
  }

  test('Yüklər uses it; no blur', () {
    final page = File('lib/features/cargo/presentation/cargo_marketplace_screen.dart').readAsStringSync();
    expect(page, contains('child: ScrollEdgeFade('));
    final w = File('lib/core/widgets/scroll_edge_fade.dart').readAsStringSync();
    expect(w.contains('BackdropFilter('), isFalse);
    expect(w.contains('ImageFilter'), isFalse);
  });
}
