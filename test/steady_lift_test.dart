// The list does not stand still for a frame when the finger lifts (owner,
// 27.12.2026: "titrəmə, donma olmasın"); the glide itself stays Flutter's.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:freightlink/core/widgets/whole_pixel_scroll.dart';

void main() {
  /// One finger swipe: [speed] points a second up, touches 60 a second that
  /// reach the page 4 ms later, lifted at [liftMs]. Returns each frame's step,
  /// the frame of the lift and where the glide ends.
  Future<({List<double> steps, int lift, double end, ScrollController c})> swipe(WidgetTester t,
      {required TargetPlatform platform, required int fps, required int liftMs, double speed = 900, bool steady = true, int items = 400}) async {
    t.view.physicalSize = const Size(780, 1600);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(const SizedBox());
    final c = ScrollController();
    await t.pumpWidget(MaterialApp(
      theme: ThemeData(platform: platform),
      scrollBehavior: steady ? const WholePixelScrollBehavior() : const MaterialScrollBehavior(),
      home: ListView.builder(controller: c, itemCount: items, itemExtent: 100, itemBuilder: (_, i) => Text('$i')),
    ));
    final frame = (1000000 / fps).round();
    const touch = 16667;
    final g = await t.createGesture();
    await g.down(const Offset(200, 700), timeStamp: Duration.zero);
    var y = 700.0, up = false, next = touch, now = 0, prev = 0.0, lift = -1;
    final steps = <double>[];
    for (var f = 1; f <= 30; f++) {
      final end = f * frame;
      while (!up && next + 4000 <= end) {
        if (next >= liftMs * 1000) {
          await g.up(timeStamp: Duration(microseconds: next));
          up = true;
          lift = steps.length;
          break;
        }
        y -= speed * touch / 1e6;
        await g.moveTo(Offset(200, y), timeStamp: Duration(microseconds: next));
        next += touch;
      }
      await t.pump(Duration(microseconds: end - now));
      now = end;
      steps.add(c.offset - prev);
      prev = c.offset;
    }
    for (var i = 0; i < 400 && c.position.isScrollingNotifier.value; i++) {
      await t.pump(Duration(microseconds: frame));
    }
    expect(c.position.outOfRange, isFalse);
    return (steps: steps, lift: lift, end: c.offset, c: c);
  }

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final fps in [30, 60]) {
      testWidgets('$platform, $fps frames: no catch at the lift, the same glide', (t) async {
        for (final liftMs in [170, 180, 190, 200, 210, 225]) {
          final r = await swipe(t, platform: platform, fps: fps, liftMs: liftMs);
          final full = 900 / fps;
          // From the last full finger step on each frame goes on at nearly the
          // step before it (Android's own glide slows by ~11 % of it a frame
          // at 30 frames; a catch is a fall of ~100 %).
          for (var i = r.lift; i < r.lift + 3; i++) {
            expect(r.steps[i], inInclusiveRange(r.steps[i - 1] - full * 0.16, r.steps[i - 1] + full * 0.12),
                reason: 'lift $liftMs ms: ${r.steps}');
          }
          for (var i = r.lift + 1; i < r.steps.length; i++) {
            expect(r.steps[i], lessThanOrEqualTo(r.steps[i - 1] + 0.01), reason: 'only slows down');
          }
          final plain = await swipe(t, platform: platform, fps: fps, liftMs: liftMs, steady: false);
          expect(r.end, closeTo(plain.end, 1.5), reason: 'the same length');
        }
      });
    }

    testWidgets('$platform: Flutter itself stands still for a frame (why this exists)', (t) async {
      final r = await swipe(t, platform: platform, fps: 30, liftMs: 200, steady: false);
      expect(r.steps.sublist(r.lift, r.lift + 2).reduce((a, b) => a < b ? a : b), lessThan(5));
    });

    testWidgets('$platform: slow, short and end-of-list swipes stay as Flutter ends them', (t) async {
      for (final (speed, items) in [(15.0, 400), (120.0, 400), (2500.0, 400), (900.0, 11), (2500.0, 14)]) {
        final a = await swipe(t, platform: platform, fps: 30, liftMs: 200, speed: speed, items: items);
        final b = await swipe(t, platform: platform, fps: 30, liftMs: 200, speed: speed, items: items, steady: false);
        expect(a.end, closeTo(b.end, 1.5), reason: 'speed $speed, $items rows');
      }
    });

    testWidgets('$platform: a finger on the gliding list stops it where it is', (t) async {
      final r = await swipe(t, platform: platform, fps: 60, liftMs: 200, speed: 2000);
      await t.fling(find.byType(ListView), const Offset(0, -200), 2000);
      await t.pump(const Duration(milliseconds: 100));
      await t.pump(const Duration(milliseconds: 16));
      final at = r.c.offset;
      final g = await t.startGesture(const Offset(200, 400));
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      expect(r.c.offset, closeTo(at, 0.01));
      await g.up();
      await t.pumpAndSettle();
    });
  }

  test('the hidden trial page asks no server and is not for search engines', () {
    final page = File('web/sinaq-yukler.html').readAsStringSync();
    expect(page, contains('noindex'));
    expect(page, contains('nümunədir, real deyil'));
    expect(page, isNot(contains('supabase')));
    expect(File('web/sitemap.xml').readAsStringSync(), isNot(contains('sinaq')));
  });

  test('Yüklər uses the steady physics too', () {
    final src = File('lib/features/cargo/presentation/cargo_marketplace_screen.dart').readAsStringSync();
    expect(src, contains('SteadyBouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics())'));
  });
}
