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

  test('the height is given back only in the standalone app, portrait, gap = the status bar', () {
    final i = html.indexOf('window.flStatusBarRoom = function');
    final j = html.indexOf('window.flBottomRoom = function');
    expect(i, greaterThan(0));
    expect(j, greaterThan(i), reason: 'inside the see-through bar branch only');
    expect(html, contains('if (!navigator.standalone || window.innerWidth > window.innerHeight) return 0;'));
    expect(html, contains('if (gap >= 18 && gap <= 64) gapCache = gap;'));
    expect(html.contains('Math.abs(gap - room) <= 2'), isFalse, reason: 'the inset can still be 0 at the first read');
    expect(html, contains("Object.defineProperty(document.documentElement, 'clientHeight'"));
    expect(html, contains('get: function () { checkGap(); return nativeVV.get.call(this) + gapCache; }'));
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

  test('a first read that came too early is put right: Flutter measures again', () {
    expect(html, contains('if (gapCache !== before) remeasure();'));
    expect(html, contains("window.dispatchEvent(new Event('resize'))"));
    expect(html, contains('[300, 1000, 2500].forEach(function (ms) { setTimeout(checkGap, ms); });'));
    expect(html, contains('return probe.getBoundingClientRect().height || gapCache || 0;'));
  });

  test('the body takes the full height while the gap is given back', () {
    final html = File('web/index.html').readAsStringSync();
    expect(html, contains('html.fl-full body{bottom:auto!important;height:var(--fl-full-h)!important;}'));
    expect(html, contains("de.style.setProperty('--fl-full-h', (native + gapCache) + 'px')"));
    expect(html, contains('fullBody(native);'));
  });

  test('the floating bar sits ~19 pt from the edge with the 44 pt room', () {
    expect(FloatingNav.bottomGap(0), 19);
    expect(FloatingNav.bottomGap(44), 19);
    expect(FloatingNav.bottomGap(47), 22);
  });

  test('the classic night: the see-through bar with its own ground, no Neumorf left', () {
    // Not tied to a look any more: only day keeps the light default bar and
    // the admin's switch turned off keeps the solid bar on a device.
    // Owner, 04.12.2026 (option A): the solid black bar for everybody; the
    // see-through one only by the admin's switch on his device.
    expect(html, contains("if (!isDay && localStorage.getItem('flutter.perf_translucent_bar_v2') === 'true') {"));
    expect(html.contains("perf_translucent_bar') !== 'false'"), isFalse);
    final perf = File('lib/core/perf/scroll_perf.dart').readAsStringSync();
    expect(perf, contains('static final translucentBar = ValueNotifier<bool>(false);'));
    expect(perf, contains("'bar': 'perf_translucent_bar_v2'"));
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
}
