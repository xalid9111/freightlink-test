import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/perf/feed_scroll_prefs.dart';
import 'package:freightlink/features/admin/presentation/admin_design_page.dart';
import 'package:freightlink/features/cargo/presentation/widgets/wheel_feed.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sürüşmə testi (owner, 07.12.2026): glide speed 1–100 and the 3D look on
/// the admin's own device; 50 + 3D off = exactly as before.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FeedScrollPrefs.speed.value = FeedScrollPrefs.normal;
    FeedScrollPrefs.tilt3d.value = false;
  });

  test('speed 1 / 50 / 100 = a fifth / as now / twice; out of range is clamped', () {
    expect(FeedScrollPrefs.factorOf(1), closeTo(0.2, 1e-9));
    expect(FeedScrollPrefs.factorOf(50), 1.0);
    expect(FeedScrollPrefs.factorOf(100), closeTo(2.0, 1e-9));
    expect(FeedScrollPrefs.factorOf(0), FeedScrollPrefs.factorOf(1));
    expect(FeedScrollPrefs.factorOf(250), FeedScrollPrefs.factorOf(100));
    expect(FeedScrollPrefs.factorOf(25), lessThan(1.0));
    expect(FeedScrollPrefs.factorOf(75), greaterThan(1.0));
  });

  test('at 50 the glide is exactly the parent physics; 1 shorter, 100 longer', () {
    final metrics = FixedScrollMetrics(
        minScrollExtent: 0, maxScrollExtent: 100000, pixels: 5000, viewportDimension: 800, axisDirection: AxisDirection.down, devicePixelRatio: 3);
    const parent = BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
    const feed = FeedScrollPhysics(parent: parent);
    double glide(ScrollPhysics p) {
      final sim = p.createBallisticSimulation(metrics, 2500)!;
      return sim.x(10) - 5000;
    }

    final base = glide(parent);
    expect(glide(feed), base);
    FeedScrollPrefs.speed.value = 1;
    expect(glide(feed), lessThan(base));
    FeedScrollPrefs.speed.value = 100;
    expect(glide(feed), greaterThan(base));
  });

  test('the choice is kept on this device', () async {
    await FeedScrollPrefs.setSpeed(73);
    await FeedScrollPrefs.setTilt(true);
    FeedScrollPrefs.speed.value = 50;
    FeedScrollPrefs.tilt3d.value = false;
    await FeedScrollPrefs.load();
    expect(FeedScrollPrefs.speed.value, 73);
    expect(FeedScrollPrefs.tilt3d.value, isTrue);
  });

  test('3D: flat at the centre, smaller / darker / tilted at the edge, no tilt for less motion', () {
    final c = wheelTilt(0);
    expect((c.scale, c.veil, c.tilt), (1.0, 0.0, 0.0));
    final e = wheelTilt(1);
    expect(e.scale, closeTo(0.93, 1e-9));
    expect(e.veil, closeTo(0.5, 1e-9));
    expect(e.tilt, closeTo(-0.16, 1e-9));
    expect(wheelTilt(1, reduceMotion: true).tilt, 0.0);
  });

  testWidgets('3D off = the card as before (no transform); on = transformed', (t) async {
    Widget feed() => ProviderScope(child: MaterialApp(
          home: Scaffold(
            body: WheelScope(
              child: ListView(children: [
                for (var i = 0; i < 6; i++)
                  WheelItem(index: i, isAd: false, child: SizedBox(height: 200, child: Text('card $i'))),
              ]),
            ),
          ),
        ));
    await t.pumpWidget(feed());
    expect(find.descendant(of: find.byType(WheelItem), matching: find.byType(Transform)), findsNothing);
    FeedScrollPrefs.tilt3d.value = true;
    await t.pump();
    expect(find.descendant(of: find.byType(WheelItem), matching: find.byType(Transform)), findsWidgets);
    await t.drag(find.byType(ListView), const Offset(0, -300));
    await t.pump();
    expect(t.takeException(), isNull);
    FeedScrollPrefs.tilt3d.value = false;
    await t.pump();
    expect(find.descendant(of: find.byType(WheelItem), matching: find.byType(Transform)), findsNothing);
  });

  testWidgets('admin card: slider shows the speed, Normal (50) and the 3D switch work', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: SingleChildScrollView(child: FeedScrollTestCard()))));
    expect(find.byKey(const ValueKey('feed-speed-value')), findsOneWidget);
    expect(find.text('50'), findsWidgets);
    await FeedScrollPrefs.setSpeed(20);
    await t.pump();
    expect(find.text('20'), findsWidgets);
    await t.tap(find.byKey(const ValueKey('feed-speed-normal')));
    await t.pump();
    expect(FeedScrollPrefs.speed.value, 50);
    await t.tap(find.byKey(const ValueKey('feed-3d-switch')));
    await t.pump();
    expect(FeedScrollPrefs.tilt3d.value, isTrue);
  });

  test('wired: both feeds use the test physics; the card stands on the Dizayn page', () {
    final loads = File('lib/features/cargo/presentation/cargo_marketplace_screen.dart').readAsStringSync();
    final market = File('lib/features/market/presentation/market_home_screen.dart').readAsStringSync();
    final design = File('lib/features/admin/presentation/admin_design_page.dart').readAsStringSync();
    expect(loads, contains('FeedScrollPhysics(parent: BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()))'));
    expect(market, contains('FeedScrollPhysics(parent: AlwaysScrollableScrollPhysics())'));
    expect(design, contains('const FeedScrollTestCard()'));
  });
}
