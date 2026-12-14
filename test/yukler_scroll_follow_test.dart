import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/features/cargo/presentation/cargo_marketplace_screen.dart';

// Owner, 14.12.2026: "kartları yuxarı kaydırmaq çətin olur, anidən çıxır,
// orta panel yuxarı çox sürətli qalxır" — the top folded away in 240 ms at
// the first move and the ads ran up twice as fast as the finger. Now the
// top goes WITH the finger, the pinned part stays, the ads never pass under
// it, and a pull down brings the top back above it.
void main() {
  Widget page() => MaterialApp(
        home: Scaffold(
          body: YuklerCollapsingTop(
            hideable: [Container(key: const ValueKey('hide'), height: 400, color: Colors.blueGrey)],
            pinned: [Container(key: const ValueKey('pin'), height: 100, color: Colors.orange)],
            list: CustomScrollView(primary: true, slivers: [
              SliverList.builder(
                  itemCount: 60,
                  itemBuilder: (_, i) => SizedBox(key: ValueKey('card$i'), height: 90, child: Text('card $i'))),
            ]),
          ),
        ),
      );

  double y(WidgetTester t, String k) => t.getTopLeft(find.byKey(ValueKey(k))).dy;

  testWidgets('the top and the ads move 1 : 1 with the finger', (t) async {
    await t.pumpWidget(page());
    final pin0 = y(t, 'pin');
    final card0 = y(t, 'card0');
    expect(pin0, 400);
    final g = await t.startGesture(const Offset(300, 560));
    await g.moveBy(const Offset(0, -20)); // past the drag slop
    await t.pump();
    final pinA = y(t, 'pin');
    final cardA = y(t, 'card0');
    await g.moveBy(const Offset(0, -100));
    await t.pump();
    expect(pinA - y(t, 'pin'), closeTo(100, 0.5), reason: 'the top goes with the finger');
    expect(cardA - y(t, 'card0'), closeTo(100, 0.5), reason: 'the ads go with the finger, never faster');
    expect(y(t, 'card0') - y(t, 'pin'), card0 - pin0, reason: 'the ads stay right under the pinned part');
    await g.up();
    await t.pumpAndSettle();
  });

  testWidgets('scrolled far: the pinned part stays on top, the ads below it; a pull down brings the top back', (t) async {
    await t.pumpWidget(page());
    await t.drag(find.byKey(const ValueKey('card0')), const Offset(0, -1500));
    await t.pumpAndSettle();
    expect(y(t, 'pin'), 0);
    expect(find.byKey(const ValueKey('hide')), findsNothing);
    // Every card that shows starts below the pinned part.
    for (var i = 0; i < 60; i++) {
      final f = find.byKey(ValueKey('card$i'));
      if (f.evaluate().isEmpty) continue;
      final r = t.getRect(f);
      if (r.bottom <= 100) continue; // clipped away above
      expect(t.getRect(find.byKey(const ValueKey('pin'))).bottom <= r.bottom, isTrue);
    }
    await t.drag(find.byKey(const ValueKey('pin')), const Offset(0, 200));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('hide')), findsOneWidget);
    expect(y(t, 'pin'), greaterThan(0), reason: 'the top came back above the pinned part, never over it');
  });
}
