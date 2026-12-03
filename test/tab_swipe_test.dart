// The main pages swipe in the order of the bar's icons (owner, 04.12.2026:
// "səhifələr keçidi sürüşdürülərək ikonlara görə hərəkət etsin … 1-2-3-4-5,
// 5-4-3-2-1. Yalnız ana səhifələr"). Before, a swipe was the browser's
// history step and jumped to whatever page had been open before.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/router/tab_swipe.dart';

void main() {
  group('order', () {
    test('Yüklər · Xəritə · TIR Bazarı · Mesajlar · Profil, no wrap-around', () {
      expect(kTabSwipeOrder, [0, 5, 6, 3, 4]);
      expect(tabSwipeTarget(0, 1), 5);
      expect(tabSwipeTarget(5, 1), 6);
      expect(tabSwipeTarget(6, 1), 3);
      expect(tabSwipeTarget(3, 1), 4);
      expect(tabSwipeTarget(4, 1), isNull);
      expect(tabSwipeTarget(4, -1), 3);
      expect(tabSwipeTarget(3, -1), 6);
      expect(tabSwipeTarget(6, -1), 5);
      expect(tabSwipeTarget(5, -1), 0);
      expect(tabSwipeTarget(0, -1), isNull);
      // Search / Shipments are not in the bar.
      expect(tabSwipeTarget(1, 1), isNull);
      expect(tabSwipeTarget(2, -1), isNull);
    });

    test('only the main pages swipe; pages inside a tab keep their back step', () {
      for (final p in ['/cargo', '/tirpark', '/services', '/fleet', '/market', '/messages', '/profile']) {
        expect(tabSwipeRoot(p), isTrue, reason: p);
      }
      for (final p in ['/cargo/12', '/messages/abc', '/profile/personal', '/tirpark/p/1', '/fleet/t/1', '/market/l/1']) {
        expect(tabSwipeRoot(p), isFalse, reason: p);
      }
    });

    test('far enough or a flick; the finger moving left brings the next icon', () {
      expect(tabSwipeStep(dx: -120, velocity: 0, width: 390), 1);
      expect(tabSwipeStep(dx: 120, velocity: 0, width: 390), -1);
      expect(tabSwipeStep(dx: -40, velocity: 0, width: 390), 0);
      expect(tabSwipeStep(dx: -40, velocity: -900, width: 390), 1);
      expect(tabSwipeStep(dx: 40, velocity: 900, width: 390), -1);
      // A flick back against the drag stays.
      expect(tabSwipeStep(dx: -40, velocity: 900, width: 390), 0);
      expect(tabSwipeStep(dx: -10, velocity: -2000, width: 390), 0);
    });
  });

  group('widget', () {
    Future<List<int>> pump(WidgetTester tester, {required String path, required int branch, Widget? content}) async {
      final went = <int>[];
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: TabSwipe(
            branch: branch,
            path: path,
            onGo: went.add,
            child: content ?? ListView(children: [for (var i = 0; i < 30; i++) ListTile(title: Text('row $i'))]),
          ),
        ),
      ));
      return went;
    }

    testWidgets('a swipe left on Yüklər opens Xəritə, right on Profil opens Mesajlar', (tester) async {
      var went = await pump(tester, path: '/cargo', branch: 0);
      await tester.drag(find.text('row 3'), const Offset(-220, 0));
      await tester.pumpAndSettle();
      expect(went, [5]);

      went = await pump(tester, path: '/profile', branch: 4);
      await tester.drag(find.text('row 3'), const Offset(220, 0));
      await tester.pumpAndSettle();
      expect(went, [3]);
    });

    testWidgets('at the ends nothing happens; the page slides back', (tester) async {
      var went = await pump(tester, path: '/cargo', branch: 0);
      await tester.drag(find.text('row 3'), const Offset(260, 0));
      await tester.pumpAndSettle();
      expect(went, isEmpty);
      went = await pump(tester, path: '/profile', branch: 4);
      await tester.drag(find.text('row 3'), const Offset(-260, 0));
      await tester.pumpAndSettle();
      expect(went, isEmpty);
      expect(tester.getTopLeft(find.text('row 3')).dx, greaterThan(0));
    });

    testWidgets('a short drag does not change the page; scrolling up and down still scrolls', (tester) async {
      final went = await pump(tester, path: '/market', branch: 6);
      await tester.drag(find.text('row 3'), const Offset(-50, 0));
      await tester.pumpAndSettle();
      await tester.drag(find.text('row 3'), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(went, isEmpty);
      expect(find.text('row 0'), findsNothing);
    });

    testWidgets('inside a tab (a load, a chat) no swipe is added', (tester) async {
      final went = await pump(tester, path: '/cargo/12', branch: 0);
      await tester.drag(find.text('row 3'), const Offset(-260, 0));
      await tester.pumpAndSettle();
      expect(went, isEmpty);
    });

    testWidgets('a list that scrolls sideways keeps its swipe; the screen edge changes the page', (tester) async {
      final went = await pump(
        tester,
        path: '/cargo',
        branch: 0,
        content: SizedBox(
          height: 120,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [for (var i = 0; i < 20; i++) SizedBox(width: 100, child: Text('tile $i'))],
          ),
        ),
      );
      await tester.drag(find.text('tile 2'), const Offset(-250, 0));
      await tester.pumpAndSettle();
      expect(went, isEmpty);
      expect(find.text('tile 0'), findsNothing); // the tiles moved instead

      final size = tester.getSize(find.byType(TabSwipe));
      await tester.dragFrom(Offset(size.width - 6, 60), const Offset(-250, 0));
      await tester.pumpAndSettle();
      expect(went, [5]);
    });

    testWidgets('on the map pages only the edge changes the page (the map keeps its pan)', (tester) async {
      final went = await pump(tester, path: '/tirpark', branch: 5);
      await tester.drag(find.text('row 3'), const Offset(-250, 0));
      await tester.pumpAndSettle();
      expect(went, isEmpty);
      final size = tester.getSize(find.byType(TabSwipe));
      await tester.dragFrom(Offset(size.width - 6, 200), const Offset(-250, 0));
      await tester.pumpAndSettle();
      expect(went, [6]);
      await tester.dragFrom(const Offset(6, 200), const Offset(250, 0));
      await tester.pumpAndSettle();
      expect(went, [6, 0]);
    });

    testWidgets('Mesajlar: a row swiped left keeps deleting; no right-edge strip there', (tester) async {
      var dismissed = 0;
      final went = await pump(
        tester,
        path: '/messages',
        branch: 3,
        content: ListView(children: [
          for (var i = 0; i < 5; i++)
            Dismissible(
              key: ValueKey(i),
              direction: DismissDirection.endToStart,
              onDismissed: (_) => dismissed++,
              child: SizedBox(height: 70, child: Text('chat $i')),
            ),
        ]),
      );
      final size = tester.getSize(find.byType(TabSwipe));
      final y = tester.getCenter(find.text('chat 1')).dy;
      await tester.dragFrom(Offset(size.width - 6, y), Offset(-size.width + 20, 0));
      await tester.pumpAndSettle();
      expect(dismissed, 1);
      expect(went, isEmpty);
      // The left edge still goes to TIR Bazarı.
      await tester.dragFrom(Offset(6, tester.getCenter(find.text('chat 2')).dy), const Offset(250, 0));
      await tester.pumpAndSettle();
      expect(went, [6]);
    });

    testWidgets('a tap at the edge still reaches the page', (tester) async {
      var taps = 0;
      await pump(
        tester,
        path: '/profile',
        branch: 4,
        content: Align(
          alignment: Alignment.topRight,
          child: GestureDetector(
              behavior: HitTestBehavior.opaque, onTap: () => taps++, child: const SizedBox(width: 40, height: 40)),
        ),
      );
      final size = tester.getSize(find.byType(TabSwipe));
      await tester.tapAt(Offset(size.width - 6, 20));
      expect(taps, 1);
    });

    testWidgets('the tab under it is never rebuilt when the page changes from a main page to an inner one',
        (tester) async {
      final key = GlobalKey<_CounterState>();
      Widget app(String path) => MaterialApp(
            home: TabSwipe(branch: 0, path: path, onGo: (_) {}, child: _Counter(key: key)),
          );
      await tester.pumpWidget(app('/cargo'));
      key.currentState!.n = 7;
      await tester.pumpWidget(app('/cargo/12'));
      await tester.pumpWidget(app('/cargo'));
      expect(key.currentState!.n, 7);
    });
  });

  test('the browser back / forward swipe on a main page moves one icon (pwa_guard.js)', () {
    final js = File('web/pwa_guard.js').readAsStringSync();
    expect(js, contains('var info = window.flTabInfo;'));
    expect(js, contains('if (forward ? info.next : info.prev) {'));
    expect(js, contains('window.flTabStep(dir)'));
    // Checked before the old "forward = one step back" rule.
    expect(js.indexOf('var info = window.flTabInfo;'), lessThan(js.indexOf('history.go(-(steps + (current > 0 ? 1 : 0)));')));
    final web = File('lib/core/router/tab_swipe_bridge_web.dart').readAsStringSync();
    expect(web, contains("globalContext['flTabInfo']"));
    expect(web, contains("globalContext['flTabStep']"));
  });

  test('a tab switch replaces the history entry (no jump back through tabs)', () {
    final shell = File('lib/core/router/main_shell.dart').readAsStringSync();
    expect(shell, contains('Router.neglect('));
    expect(shell, contains('TabSwipe('));
  });
}

class _Counter extends StatefulWidget {
  const _Counter({super.key});
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int n = 0;
  @override
  Widget build(BuildContext context) => Text('$n', textDirection: TextDirection.ltr);
}
