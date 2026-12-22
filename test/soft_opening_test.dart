// The soft opening (owner, 22.12.2026, choice A): Yüklər on a phone comes
// out from under the start-up logo whole and softly — never an endless wait.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/features/cargo/presentation/cargo_marketplace_screen.dart' show SoftPicture;
import 'package:freightlink/features/cargo/presentation/first_screen_pictures.dart';

void main() {
  testWidgets('waits for every picture, then a drawn frame', (t) async {
    await t.pumpWidget(const SizedBox());
    final a = Completer<void>(), b = Completer<void>();
    var done = false;
    unawaited(FirstScreenPictures.settled([a.future, b.future], atMost: const Duration(seconds: 1)).then((_) => done = true));
    a.complete();
    await t.pump(const Duration(milliseconds: 300));
    await t.pump();
    expect(done, isFalse);
    b.complete();
    for (var i = 0; i < 3; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(done, isTrue);
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('a picture that never comes: opens when the time is up; a failure is no error', (t) async {
    await t.pumpWidget(const SizedBox());
    var done = false, failed = false, late = false;
    unawaited(FirstScreenPictures.settled([Completer<void>().future], atMost: const Duration(milliseconds: 500)).then((_) => done = true));
    unawaited(FirstScreenPictures.settled([Future<void>.error('x')], atMost: const Duration(milliseconds: 500)).then((_) => failed = true));
    // No time left (a slow phone): only the drawn frame.
    unawaited(FirstScreenPictures.settled([Completer<void>().future], atMost: Duration.zero).then((_) => late = true));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump();
    expect(failed, isTrue);
    expect(late, isTrue);
    expect(done, isFalse);
    await t.pump(const Duration(milliseconds: 150));
    await t.pump();
    expect(done, isTrue);
  });

  test('the page stands 1.5 s after the opening began, fade included', () {
    const fade = Duration(milliseconds: 450);
    expect(FirstScreenPictures.leaveBy + fade, const Duration(milliseconds: 1500));
    expect(FirstScreenPictures.timeLeft(400), const Duration(milliseconds: 650));
    expect(FirstScreenPictures.timeLeft(1050), Duration.zero);
    expect(FirstScreenPictures.timeLeft(3000), Duration.zero);
    expect(FirstScreenPictures.timeLeft(-1), Duration.zero);
  });

  testWidgets('a missing file counts as answered', (t) async {
    await t.runAsync(() => FirstScreenPictures.loaded(const AssetImage('assets/none.png')).timeout(const Duration(seconds: 5)));
    await t.runAsync(() => FirstScreenPictures.loaded(const AssetImage('assets/images/home_road_night.jpg')).timeout(const Duration(seconds: 5)));
  });

  testWidgets('a late road picture appears softly; one that is there stands at once', (t) async {
    double shown() => t.widget<FadeTransition>(find.descendant(of: find.byType(SoftPicture), matching: find.byType(FadeTransition))).opacity.value;
    const road = AssetImage('assets/images/home_road_night.jpg');
    Widget page(Key k) => MaterialApp(home: SoftPicture(key: k, image: road, child: const SizedBox()));
    imageCache.clear();
    await t.pumpWidget(page(const ValueKey(1)));
    expect(shown(), 0);
    await t.runAsync(() => FirstScreenPictures.loaded(road));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(shown(), allOf(greaterThan(0), lessThan(1)));
    await t.pump(const Duration(milliseconds: 250));
    expect(shown(), 1);
    await t.pumpWidget(page(const ValueKey(2)));
    expect(shown(), 1);
  });

  test('wired: only Yüklər on a phone; the rest leaves at once', () {
    final m = File('lib/main.dart').readAsStringSync();
    expect(m, contains('if (kIsWeb && phone && CargoFeedPrefetch.opensOnLoads(Uri.base)) {'));
    expect(m, contains('FirstScreenPictures.ready(logos: siteLogos).whenComplete(hideStartupSplash)'));
    expect(m, contains('} else {\n      hideStartupSplash();\n    }'));
    final h = File('web/index.html').readAsStringSync();
    final s = h.indexOf('<script id="home-road-preload">');
    final block = h.substring(s, h.indexOf('</script>', s));
    expect(block.indexOf('window.innerWidth >= 1100) return;'), lessThan(block.indexOf("classList.add('fl-soft-open')")));
    expect(h, contains('html.fl-soft-open #app-loading { transition: opacity 450ms ease-in-out; }'));
    expect(h, contains('#app-loading, html.fl-soft-open #app-loading { transition: none; }'));
    expect(h, contains("if ((!soft && !el.classList.contains('startup-playing')) || matchMedia"));
    expect(h, contains('setTimeout(finish, soft ? 520 : 280);'));
  });
}
