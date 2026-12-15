// Smooth scrolling on Yüklər and TIR Bazarı (owner, 06.12.2026: "sürüşməni
// rahatlat, yumşaq və donmadan"): measured on the live site, the Loads page
// kept redrawing 17–28 times a second while standing, because "CANLI" kept
// breathing while scrolling and out of view.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/feedback/wheel_feedback.dart';
import 'package:freightlink/features/cargo/domain/vip_rows.dart';
import 'package:freightlink/features/cargo/presentation/widgets/live_map.dart';
import 'package:freightlink/features/cargo/presentation/widgets/wheel_feed.dart';

void main() {
  tearDown(() {
    WheelSignals.scrolling.value = false;
    WheelSignals.offset = 0;
  });

  test('"CANLI" breathes only at the top of a standing feed', () {
    expect(liveCapsuleBreathes(still: false, scrolling: false, offset: 0), isTrue);
    expect(liveCapsuleBreathes(still: false, scrolling: true, offset: 0), isFalse);
    expect(liveCapsuleBreathes(still: false, scrolling: false, offset: LiveMap.kRestBelow), isFalse);
    expect(liveCapsuleBreathes(still: true, scrolling: false, offset: 0), isFalse);
  });

  testWidgets('"CANLI" breathes on the calm beat only while the feed stands at the top', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Center(child: LiveCapsule(label: 'CANLI'))));
    await tester.pump(const Duration(milliseconds: 100));
    expect(LightsBeat.running, isTrue);
    WheelSignals.scrolling.value = true;
    await tester.pump();
    await tester.pump();
    expect(LightsBeat.running, isFalse);
    expect(tester.binding.hasScheduledFrame, isFalse);
    WheelSignals.scrolling.value = false;
    await tester.pump();
    expect(LightsBeat.running, isTrue);
    WheelSignals.offset = LiveMap.kRestBelow + 1;
    WheelSignals.scrolling.value = true;
    WheelSignals.scrolling.value = false;
    await tester.pump();
    await tester.pump();
    expect(LightsBeat.running, isFalse);
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  test('the VIP order never moves while a list scrolls', () {
    final hold = VipTurnHold();
    final t0 = DateTime(2026, 12, 6, 10, 0);
    final t1 = t0.add(const Duration(minutes: kVipRotateMinutes));
    final a = hold.value(scrolling: false, now: t0);
    expect(hold.value(scrolling: true, now: t1), a);
    expect(hold.value(scrolling: false, now: t1), a + 1);
    expect(VipTurnHold().value(scrolling: true, now: t1), a + 1);
  });

  test('no detent work when the haptic is off', () {
    expect(wheelDetentFelt(const WheelSettings(haptic: false)), isFalse);
  });

  test('wired: cards built ahead on both lists, detent check, CANLI rule', () {
    final loads = File('lib/features/cargo/presentation/cargo_marketplace_screen.dart').readAsStringSync();
    expect(loads, contains('cacheExtent: kFeedCacheExtent'));
    expect(loads, contains('rotation: _vipTurn()'));
    final market = File('lib/features/market/presentation/market_home_screen.dart').readAsStringSync();
    expect(market, contains('cacheExtent: kMarketCacheExtent'));
    expect(market, contains('_vipTurn.value(scrolling: _scrolling)'));
    expect(File('lib/features/cargo/presentation/widgets/wheel_feed.dart').readAsStringSync(),
        contains('wheelDetentFelt('));
  });
}
