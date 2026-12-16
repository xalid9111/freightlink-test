// Freezes and slow loading (owner, 15.12.2026: "sayt aşırı yavaşlayıb …
// ilişmələrə, gecikmələrə səbəb olan problemi həll et"). Measured on the live
// site (iPhone-size, CPU ×4):
// 1. Yüklər standing still was redrawn 60 times a second: "CANLI"'s breath
//    ran on the screen's frame clock (repeat) next to the map's 15-a-second
//    lights → now both step together on ONE calm beat (LightsBeat).
// 2. The cards drew their flags before the app's flags font was loaded (it
//    started only after the first screen), so the engine downloaded Google's
//    emoji font (692 KB) + Noto Sans Symbols + Noto Sans as well → the flags
//    font now starts loading at the start of main().
// 3. Filled / outlined button labels had no font list: ə, ş … pulled a
//    194 KB Noto Sans from Google on TIR Bazarı → AppFonts.buttonFallback.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/theme/app_theme.dart';
import 'package:freightlink/core/theme/flag_font.dart';
import 'package:freightlink/features/cargo/presentation/widgets/live_map.dart';
import 'package:freightlink/features/cargo/presentation/widgets/wheel_feed.dart';

void main() {
  tearDown(() {
    WheelSignals.scrolling.value = false;
    WheelSignals.offset = 0;
  });

  test('the breath is the same 1.1 s in / 1.1 s out as before, starting lit', () {
    expect(breathAt(0), 1);
    expect(breathAt(0.55), closeTo(0.5, 1e-9));
    expect(breathAt(1.1), closeTo(0, 1e-9));
    expect(breathAt(1.65), closeTo(0.5, 1e-9));
    expect(breathAt(2.2), closeTo(1, 1e-9));
    for (var t = 0.0; t < 10; t += 0.07) {
      expect(breathAt(t), inInclusiveRange(0, 1));
    }
  });

  test('one beat for everybody: joined twice = one timer, gone with the last', () {
    var a = 0, b = 0;
    void sa() => a++;
    void sb() => b++;
    LightsBeat.join(sa);
    LightsBeat.join(sb);
    LightsBeat.join(sa);
    expect(LightsBeat.running, isTrue);
    LightsBeat.leave(sa);
    expect(LightsBeat.running, isTrue);
    LightsBeat.leave(sb);
    expect(LightsBeat.running, isFalse);
  });

  testWidgets('"CANLI" standing still asks for about 4 frames a second, not 60', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Center(child: LiveCapsule(label: 'CANLI'))));
    // One second of a 60 Hz screen: count the frames in which the light
    // changed (the old frame-clock breath changed in every one of them).
    final fade = find.descendant(of: find.byType(LiveCapsule), matching: find.byType(FadeTransition));
    double light() => tester.widget<FadeTransition>(fade).opacity.value;
    var frames = 0;
    var last = light();
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(microseconds: 16667));
      final now = light();
      if (now != last) frames++;
      last = now;
    }
    expect(frames, inInclusiveRange(3, 5), reason: 'about 1000 / 250 ms (owner, 15.12.2026: 3–4 a second)');
    await tester.pumpWidget(const SizedBox());
    expect(LightsBeat.running, isFalse);
  });

  test('wired: the map lights and "CANLI" share the beat, no frame-clock repeat', () {
    final src = File('lib/features/cargo/presentation/widgets/live_map.dart').readAsStringSync();
    expect(src, contains('LightsBeat.join(_lightsStep)'));
    expect(src, contains('LightsBeat.join(_breathe)'));
    final capsule = src.substring(src.indexOf('class _LiveCapsuleState'));
    expect(capsule, isNot(contains('.repeat(')));
  });

  test('the flags font starts loading at the start of main(), before runApp', () {
    final main = File('lib/main.dart').readAsStringSync();
    final load = main.indexOf('unawaited(loadFlagFont())');
    expect(load, greaterThan(0));
    expect(load, lessThan(main.indexOf('  runApp(\n')));
    expect('loadFlagFont()'.allMatches(main).length, 1, reason: 'loaded once, not again after the first frame');
    expect(kFlagFontFamily, AppFonts.fallback.first);
  });

  test('button labels carry the app font list (no Noto Sans from Google)', () {
    expect(AppFonts.buttonFallback.first, AppFonts.family);
    expect(AppFonts.buttonFallback, containsAll(AppFonts.fallback));
    final theme = File('lib/core/theme/app_theme.dart').readAsStringSync();
    expect('fontFamilyFallback: AppFonts.buttonFallback'.allMatches(theme).length, 3, reason: 'filled, outlined, chips');
    final t = AppTheme.current;
    expect(t.filledButtonTheme.style!.textStyle!.resolve({})!.fontFamilyFallback, AppFonts.buttonFallback);
    expect(t.outlinedButtonTheme.style!.textStyle!.resolve({})!.fontFamilyFallback, AppFonts.buttonFallback);
  });
}
