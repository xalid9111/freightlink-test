// Owner, 04.12.2026 (iPhone, Home Screen app, day and night): "aşağıdakı
// ikona basıram, yuxarıdakını seçir" — after the keyboard / an app switch
// iOS 26 can leave the visual viewport or Flutter's own host shifted while
// window.scrollY is 0, so the old guard saw nothing. And "geri sürüşdürəndə
// eyni səhifəyə sanki iki dəfə qayıdır": the leaving page faded out after
// Safari's own swipe animation. Nothing is added to the top or bottom of the
// page (owner: "səhifənin altına və üstünə heç nə əlavə olunmasın").
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/theme/app_theme.dart';

String _read(String p) => File(p).readAsStringSync();

void main() {
  group('tap shift (pwa_guard.js)', () {
    final js = _read('web/pwa_guard.js');

    test('the visual viewport and Flutter host are checked, not only scrollY', () {
      expect(js, contains('vvTop: vv ? Math.round(vv.offsetTop || 0) : 0'));
      expect(js, contains('vvPage: vv ? Math.round(vv.pageTop || 0) : 0'));
      expect(js, contains("document.querySelectorAll('flutter-view, flt-glass-pane')"));
      expect(js, contains('el.scrollTop = 0; el.scrollLeft = 0;'));
    });

    test('checked on resume, viewport scroll and a finger going down', () {
      expect(js, contains("document.addEventListener('visibilitychange'"));
      expect(js, contains("window.visualViewport.addEventListener('scroll'"));
      expect(js, contains("window.addEventListener('touchstart', function () { unshift('touch'); }, { capture: true, passive: true });"));
    });

    test('never while typing, never prevents a touch, keeps user storage', () {
      expect(js, contains('if (typing()) return;'));
      final touch = js.substring(js.indexOf("window.addEventListener('touchstart'"));
      expect(touch.substring(0, touch.indexOf(';')), isNot(contains('preventDefault')));
      expect(js.contains('localStorage.'), isFalse);
    });

    test('nothing is drawn: no element is created and no size changes', () {
      final part = js.substring(js.indexOf('// 5b)'), js.indexOf('// 6) The iPhone home bar'));
      expect(part.contains('createElement'), isFalse);
      expect(part.contains('.style'), isFalse);
      expect(part.contains('classList'), isFalse);
    });

    test('what was found goes to Admin → AutoFix', () {
      expect(js, contains('window.flTakeViewportDrift = function () {'));
      expect(_read('lib/core/autofix/autofix_platform_web.dart'), contains("@JS('flTakeViewportDrift')"));
      expect(_read('lib/core/autofix/autofix_platform_stub.dart'), contains("String takeViewportDrift() => '';"));
      final af = _read('lib/core/autofix/autofix.dart');
      expect(af, contains('_reportViewportDrift();'));
      expect(af, contains("source: 'viewport'"));
      expect(af, contains("RetryLimiter(max: 1, window: const Duration(minutes: 10))"));
    });

    test('top / bottom of the page untouched (index.html, StatusRoom)', () {
      final guard = js.substring(js.indexOf('// 6) The iPhone home bar'));
      expect(guard, contains('var HOME_STRIP = 28;'));
      expect(guard, contains('return y >= window.innerHeight + room - HOME_STRIP;'));
    });
  });

  group('back swipe: one transition', () {
    final theme = _read('lib/core/theme/app_theme.dart');

    test('decided when the pop starts, not only when the page was opened', () {
      expect(theme, contains('recentBrowserNavigation()'));
      expect(theme, contains('if (status == AnimationStatus.reverse) {'));
      expect(theme, contains('widget.animation.addStatusListener(_onStatus);'));
      expect(theme, contains('widget.animation.removeStatusListener(_onStatus);'));
    });

    test('the page keeps its state (one fixed tree)', () {
      expect(theme, contains('maintainState: true,'));
    });

    testWidgets('a pop inside the app still fades and the page below shows', (tester) async {
      final nav = GlobalKey<NavigatorState>();
      await tester.pumpWidget(MaterialApp(
        navigatorKey: nav,
        theme: AppTheme.current,
        home: const Scaffold(body: Text('A')),
      ));
      nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('B'))));
      await tester.pumpAndSettle();
      expect(find.text('B'), findsOneWidget);

      nav.currentState!.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      // Mid-way: the leaving page is still there (fading), the one below too.
      expect(find.text('B'), findsOneWidget);
      expect(find.text('A'), findsOneWidget);
      final fade = tester.widget<FadeTransition>(
          find.ancestor(of: find.text('B'), matching: find.byType(FadeTransition)).first);
      expect(fade.opacity.value, lessThan(1.0));

      await tester.pumpAndSettle();
      expect(find.text('B'), findsNothing);
      expect(find.text('A'), findsOneWidget);
    });
  });
}
