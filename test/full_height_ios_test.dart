// The classic night keeps the iPhone's solid black status bar (owner,
// 03.12.2026, after the see-through try: "əvvəlki resimdə bütün idi … o
// xətti sil … yuxarı və aşağı heç bir şey əlavə etmə"): the page starts under
// the bar and ends at the screen's bottom like before Neumorf — no room added
// on top, no height given back at the bottom, no body resizing, no switch.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/router/floating_nav.dart';

void main() {
  final html = File('web/index.html').readAsStringSync();

  test('the status bar stays the solid one: nothing see-through, nothing added', () {
    expect(html, contains('<meta name="apple-mobile-web-app-status-bar-style" content="black">'));
    for (final gone in [
      "setAttribute('content', 'black-translucent')",
      'flStatusBarRoom',
      'flBottomRoom',
      'fl-full',
      "Object.defineProperty(document.documentElement, 'clientHeight'",
      'perf_translucent_bar',
    ]) {
      expect(html.contains(gone), isFalse, reason: gone);
    }
    expect(File('web/pwa_guard.js').readAsStringSync().contains('flBottomRoom'), isFalse);
  });

  test('the app root adds no room on top or bottom', () {
    final main = File('lib/main.dart').readAsStringSync();
    expect(main.contains('StatusRoom'), isFalse);
    expect(main.contains('ScreenEdgeFade'), isFalse);
    expect(main, contains('child: AuthLinkNotice('));
    expect(File('lib/core/widgets/status_room.dart').existsSync(), isFalse);
    expect(File('lib/core/perf/status_bar_web.dart').existsSync(), isFalse);
    expect(File('lib/core/widgets/screen_edge_fade.dart').existsSync(), isFalse);
  });

  test('no "Saat zolağı şəffaf" switch any more', () {
    expect(File('lib/core/perf/scroll_perf.dart').readAsStringSync().contains('translucentBar'), isFalse);
    expect(File('lib/features/auth/presentation/settings_screen.dart').readAsStringSync().contains('Saat zolağı şəffaf'), isFalse);
  });

  test('start-up: one ground on the whole screen while the clip plays', () {
    expect(html, contains('html:has(#app-loading.startup-playing) body { background: #01050B !important; }'));
    expect(html, contains('html:has(#app-loading.startup-pending) body,'));
  });

  test('the floating bar sits ~19 pt from the edge', () {
    expect(FloatingNav.bottomGap(0), 19);
    expect(FloatingNav.bottomGap(34), 19);
    expect(FloatingNav.bottomGap(47), 22);
  });

  test('no Neumorf left', () {
    expect(html.contains('ui_neumorph'), isFalse);
    expect(html.contains('html.neu'), isFalse);
    expect(File('lib/core/widgets/neu_surface.dart').existsSync(), isFalse);
  });
}
