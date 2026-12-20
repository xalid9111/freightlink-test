// The phone app runs to the very bottom (owner, 03.12.2026: "o əlavələri
// götür … ekranın ən altına qədər uzat … arxa fon tək rəng"): the soft edge
// strips are gone; in the iPhone's Home Screen app with the see-through bar
// the height iOS reports short by the status bar's height is given back
// (only when the gap equals the bar), and that room stays the bottom safe
// area so fields / buttons do not move. The start-up clip's ground covers
// the whole screen while it plays.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/router/floating_nav.dart';

void main() {
  final html = File('web/index.html').readAsStringSync();

  test('no edge strips: ScreenEdgeFade is gone from the app root', () {
    final main = File('lib/main.dart').readAsStringSync();
    expect(main.contains('ScreenEdgeFade'), isFalse);
    expect(main, contains('child: StatusRoom(child: AuthLinkNotice('));
    expect(File('lib/core/widgets/screen_edge_fade.dart').existsSync(), isFalse);
  });

  // Owner, 08.12.2026 ("A təsdiq"): the see-through bar test switch moved
  // the whole page ~44 pt down on the iPhone (gap on top, the floating bar
  // on the bottom edge) — it is gone; the solid black bar is the only one.
  test('no see-through bar left: no switch, no height tricks, old saved key ignored', () {
    expect(html.contains("content', 'black-translucent'"), isFalse);
    expect(html.contains('perf_translucent_bar_v2'), isTrue, reason: 'only named in the comment');
    expect(html.contains("localStorage.getItem('flutter.perf_translucent_bar_v2')"), isFalse);
    expect(html.contains('window.flStatusBarRoom'), isFalse);
    // The whole height is given back again (owner, 17.12.2026: "Sadəcə
    // aşağını düzəltmək lazımdır"), but only with the see-through bar of the
    // Home Screen app, read from the meta itself (no switch).
    final full = html.indexOf('window.flBottomRoom = check;');
    expect(full, greaterThan(0));
    // Day mode too (20.12.2026): the live tag value ("default" by day) is not
    // read; the window / safe-area checks decide.
    final guard = html.lastIndexOf("if (!navigator.standalone || !bar) return;", full);
    expect(guard, greaterThan(0), reason: 'only the Home Screen app');
    expect(html.contains("bar.getAttribute('content') !== 'black-translucent') return;"), isFalse);
    expect(html, contains('html.fl-full,html.fl-full body{bottom:auto!important;height:var(--fl-full-h)!important;}'));
    // Only when the window really is the whole screen (iOS 27.2); iOS 27.3
    // gives the page 768 under a solid bar — nothing is stretched there.
    expect(html, contains('var wholeScreen = Math.abs(window.innerHeight - full) <= 2;'));
    // …or when the page starts behind the clock (safe-area top > 0, iOS 27.3
    // fresh icon, 19.12.2026); the solid bar (top 0) is still left alone.
    expect(html, contains('gap = portrait && fromTop && g >= 18 && g <= 64 ? g : 0;'));
    expect(html, contains('if (portrait && fromTop) {'));
    // visualViewport stays the browser's own (owner, 17.12.2026: the
    // floating bar was cut — Flutter took the larger, 44 pt too tall).
    expect(html.contains("Object.defineProperty(vv, 'height'"), isFalse);
    // The replaceState test did not confirm the cause: taken out (owner,
    // 18.12.2026) — index.html never changes the history itself.
    expect(html.contains('history.replaceState(history.state'), isFalse);
    expect(html.contains('flAfterFirstFrame'), isFalse);
    // The transparent theme-color test did not confirm the cause either
    // (owner, 18.12.2026): taken out again.
    expect(html.contains('fl-clear-bar'), isFalse);
    expect(html.contains('flStatusBarRoom'), isFalse, reason: 'the top is Flutter 3.50\'s own env() room');
    // Since Flutter 3.50 (owner, 17.12.2026): the see-through bar in the
    // meta itself, no JS switch / height tricks (navigation_pwa_test).
    expect(html, contains('<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">'));
    final settings = File('lib/features/auth/presentation/settings_screen.dart').readAsStringSync();
    expect(settings.contains('Saat zolağı şəffaf'), isFalse);
    final perf = File('lib/core/perf/scroll_perf.dart').readAsStringSync();
    expect(perf.contains('translucentBar'), isFalse);
    expect(perf.contains('perf_translucent_bar'), isFalse);
  });

  test('the room given back is the bottom safe area (fields stay where they were)', () {
    final w = File('lib/core/widgets/status_room.dart').readAsStringSync();
    expect(w, contains('final bottom = status_bar.bottomRoom();'));
    expect(w, contains('viewPadding: mq.viewPadding.copyWith(bottom: bottom)'));
    expect(File('lib/core/perf/status_bar_stub.dart').readAsStringSync(), contains('double bottomRoom() => 0;'));
    expect(File('lib/core/perf/status_bar_web.dart').readAsStringSync(), contains("@JS('flBottomRoom')"));
  });

  test('start-up: one ground on the whole screen while the clip plays', () {
    expect(html, contains('html:has(#app-loading.startup-playing) body { background: #01050B !important; }'));
    expect(html, contains('html:has(#app-loading.startup-pending) body,'));
    expect(html, contains("meta.setAttribute('content', document.documentElement.classList.contains('day') ? '#FFFFFF' : '#01050B');"));
  });

  test('the floating bar sits ~19 pt from the edge with the 44 pt room', () {
    expect(FloatingNav.bottomGap(0), 19);
    expect(FloatingNav.bottomGap(44), 19);
    expect(FloatingNav.bottomGap(47), 22);
  });

  test('the classic night: no Neumorf left; StatusRoom stays harmless without the bar', () {
    // Not tied to a look any more: only day keeps the light default bar and
    // the admin's switch turned off keeps the solid bar on a device.
    // Owner, 04.12.2026 (option A): the solid black bar for everybody; the
    // see-through one only by the admin's switch on his device.
    expect(html.contains("perf_translucent_bar') !== 'false'"), isFalse);
    expect(html.contains('ui_neumorph'), isFalse);
    expect(html.contains('html.neu'), isFalse);
    expect(File('lib/core/widgets/neu_surface.dart').existsSync(), isFalse);
    final room = File('lib/core/widgets/status_room.dart').readAsStringSync();
    expect(room, contains('if (AppColors.isDay || MediaQuery.sizeOf(context).width >= 900) return child;'));
    expect(room, contains('color: AppColors.background,'));
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final src = f.readAsStringSync();
      expect(RegExp(r'AppColors\.neumorph|NeuSurface|neuRaised|neuInset|NeuInsetFrame').hasMatch(src), isFalse, reason: f.path);
    }
  });

  // Test step 2 (owner, 18.12.2026) did not help (Diag: no theme-color,
  // still window 768 under a solid bar) — taken out again.
  test('the base theme-color stays for every page', () {
    expect(html, contains('<meta name="theme-color" content="#02050C">'));
    expect(html.contains('if (window.navigator.standalone === true) {'), isFalse);
    expect(html.contains('flTc'), isFalse);
  });

  // Test B and test step 1 taken back (owner, 19.12.2026: "Belə qalmasın.
  // Öncəkinə dönək" — Sınaq B + status teqi): the Safari tab's page does not
  // scroll (Safari's bars stay), the black-translucent tag is back.
  test('test B is gone: no page scroll in the Safari tab', () {
    expect(html.contains('fl-safari-bars'), isFalse);
    expect(html.contains('fl-sbar'), isFalse);
    expect(html.contains('100lvh + 160px'), isFalse);
  });

  // iOS 27.3 with a fresh icon (owner, 19.12.2026): the page starts behind the
  // clock (safe-area top > 0) but the window is 768 — stretched to the screen;
  // the solid-bar case (top 0) is left alone.
  test('bottom: stretched also when the page starts behind the clock', () {
    expect(html, contains("height:env(safe-area-inset-top);visibility:hidden;pointer-events:none"));
    expect(html, contains('var fromTop = wholeScreen || topRoom >= 18;'));
    expect(html, contains('gap = portrait && fromTop && g >= 18 && g <= 64 ? g : 0;'));
  });
}
