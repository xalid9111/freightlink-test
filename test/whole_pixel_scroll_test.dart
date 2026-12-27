// Lists are drawn on whole screen pixels, so a text never trembles against
// its card while the list glides (owner's screen recording, 27.12.2026).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:freightlink/core/widgets/whole_pixel_scroll.dart';

void main() {
  Future<ScrollController> pump(WidgetTester t, {bool reverse = false, double dpr = 2, int items = 60}) async {
    t.view.physicalSize = Size(390 * dpr, 800 * dpr);
    t.view.devicePixelRatio = dpr;
    addTearDown(t.view.reset);
    final c = ScrollController();
    addTearDown(c.dispose);
    await t.pumpWidget(MaterialApp(
      scrollBehavior: const WholePixelScrollBehavior(),
      home: ListView.builder(
        controller: c,
        reverse: reverse,
        itemCount: items,
        itemBuilder: (_, i) => SizedBox(height: 81.3, child: Text('row $i')),
      ),
    ));
    return c;
  }

  RenderWholePixelPaint snap(WidgetTester t) => t.renderObject(find.byType(WholePixelPaint));

  // The hair (1/32 px) that keeps a text between two pixels on one side.
  const hair = 1 / 32;
  bool whole(double v) => (v - v.roundToDouble()).abs() < 1e-6;

  for (final dpr in [1.0, 2.0, 3.0]) {
    testWidgets('every frame of a glide stands on a whole pixel (×$dpr)', (t) async {
      final c = await pump(t, dpr: dpr);
      await t.fling(find.byType(ListView), const Offset(0, -300), 1500);
      var broken = 0;
      for (var i = 0; i < 60; i++) {
        await t.pump(const Duration(milliseconds: 16));
        if (!whole(c.offset * dpr)) broken++;
        final drawnAt = c.offset - snap(t).shift;
        expect(whole(drawnAt * dpr + hair), isTrue, reason: 'offset ${c.offset}');
        expect(snap(t).shift.abs(), lessThanOrEqualTo((0.5 + hair) / dpr + 1e-9));
        // The list's own layer really is placed there.
        final viewport = t.renderObject(find.byType(Viewport));
        // ignore: invalid_use_of_protected_member
        expect((viewport.debugLayer! as OffsetLayer).offset.dy, closeTo(snap(t).shift, 1e-9));
      }
      expect(broken, greaterThan(20), reason: 'the scroll itself stays exact');
      await t.pumpAndSettle();
    });
  }

  testWidgets('a list that grows upwards (chat) too', (t) async {
    final c = await pump(t, reverse: true);
    c.jumpTo(100.2);
    await t.pump();
    // Its content stands at +offset: 100.2 is drawn at 100.0.
    expect(whole((c.offset + snap(t).shift) * 2 - hair), isTrue);
    expect(snap(t).shift, closeTo(-0.2 + hair / 2, 1e-9));
  });

  testWidgets('taps, the end of the list and a new position work as before', (t) async {
    final c = await pump(t, items: 12);
    c.jumpTo(c.position.maxScrollExtent);
    await t.pump();
    expect(find.text('row 11').hitTestable(), findsOneWidget);
    final other = await pump(t, items: 40);
    other.jumpTo(33.3);
    await t.pump();
    expect(whole((other.offset - snap(t).shift) * 2 + hair), isTrue);
  });

  testWidgets('sideways rows and text fields are left alone', (t) async {
    await t.pumpWidget(MaterialApp(
      scrollBehavior: const WholePixelScrollBehavior(),
      home: Material(
        child: Column(children: [
          const TextField(maxLines: 3),
          SizedBox(height: 50, child: ListView(scrollDirection: Axis.horizontal, children: const [Text('a')])),
        ]),
      ),
    ));
    expect(find.byType(WholePixelPaint), findsNothing);
  });

  test('the app uses it; no pinned header would tremble instead', () {
    expect(File('lib/main.dart').readAsStringSync(), contains('scrollBehavior: const WholePixelScrollBehavior()'));
    final scene = File('lib/features/cargo/presentation/cargo_marketplace_screen.dart').readAsStringSync();
    expect(scene, contains('-wholePixel(nightShift(px)'));
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      expect(f.readAsStringSync().contains(RegExp(r'pinned: true|SliverAppBar|NestedScrollView')), isFalse, reason: f.path);
    }
  });
}
