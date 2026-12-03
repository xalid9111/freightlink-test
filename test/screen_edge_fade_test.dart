// Soft screen edges on a phone (owner, 03.12.2026: "yüngül buzlu keçid …
// kəskin xətt olmasın"): nothing on open, the top strip once the page's list
// has left its start, the bottom one while more is below; taps go through;
// the computer unchanged; no blur. The start-up clip keeps the Neumorf
// ground for the bars.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/widgets/screen_edge_fade.dart';

double _op(WidgetTester t, String k) => t.widget<AnimatedOpacity>(find.byKey(ValueKey(k))).opacity;

Future<ScrollController> _pump(WidgetTester t, {required double width, VoidCallback? onTap}) async {
  final c = ScrollController();
  t.view.physicalSize = Size(width, 800);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    builder: (_, child) => ScreenEdgeFade(child: child!),
    home: Scaffold(
      body: ListView(controller: c, children: [
        ElevatedButton(key: const ValueKey('first'), onPressed: onTap, child: const Text('top')),
        for (var i = 0; i < 40; i++) SizedBox(height: 60, child: Text('row $i')),
      ]),
    ),
  ));
  await t.pumpAndSettle();
  return c;
}

void main() {
  testWidgets('phone: clear on open, soft edges once scrolled, taps go through', (t) async {
    var taps = 0;
    final c = await _pump(t, width: 390, onTap: () => taps++);
    expect(_op(t, 'screen-fade-top'), 0);
    expect(_op(t, 'screen-fade-bottom'), 0);
    await t.tap(find.byKey(const ValueKey('first')));
    expect(taps, 1);
    c.jumpTo(400);
    await t.pumpAndSettle();
    expect(_op(t, 'screen-fade-top'), 1);
    expect(_op(t, 'screen-fade-bottom'), 1);
    c.jumpTo(c.position.maxScrollExtent);
    await t.pumpAndSettle();
    expect(_op(t, 'screen-fade-bottom'), 0);
    c.jumpTo(0);
    await t.pumpAndSettle();
    expect(_op(t, 'screen-fade-top'), 0);
  });

  testWidgets('computer: nothing added', (t) async {
    await _pump(t, width: 1200);
    expect(find.byKey(const ValueKey('screen-fade-top')), findsNothing);
  });

  test('wired at the app root, no blur; one ground on the whole screen while the clip plays', () {
    expect(File('lib/main.dart').readAsStringSync(), contains('NeuTopBlend(child: ScreenEdgeFade(child: AuthLinkNotice('));
    final w = File('lib/core/widgets/screen_edge_fade.dart').readAsStringSync();
    expect(w.contains('BackdropFilter('), isFalse);
    expect(w.contains('ImageFilter'), isFalse);
    final html = File('web/index.html').readAsStringSync();
    // Owner, 03.12.2026: the clip's ground runs up under the clock and down
    // under the home bar — html, body and theme-color, one colour.
    expect(html, contains('html:has(#app-loading.startup-playing) body { background: #01050B !important; }'));
    expect(html, contains('html:has(#app-loading.startup-pending) body,'));
    expect(html, contains("meta.setAttribute('content', document.documentElement.classList.contains('day') ? '#FFFFFF' : '#01050B');"));
  });
}
