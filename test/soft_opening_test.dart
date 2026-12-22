// The soft opening (owner, 22.12.2026, choice A): Yüklər on a phone comes
// out from under the start-up logo whole and softly — never an endless wait.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/features/cargo/presentation/first_screen_pictures.dart';

void main() {
  testWidgets('waits for every picture, then two drawn frames', (t) async {
    await t.pumpWidget(const SizedBox());
    final a = Completer<void>(), b = Completer<void>();
    var done = false;
    unawaited(FirstScreenPictures.settled([a.future, b.future]).then((_) => done = true));
    a.complete();
    await t.pump(const Duration(milliseconds: 300));
    await t.pump();
    expect(done, isFalse);
    b.complete();
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(done, isTrue);
    await t.pump(FirstScreenPictures.longest);
  });

  testWidgets('a picture that never comes: opens after 1.5 s; a failure is no error', (t) async {
    expect(FirstScreenPictures.longest, const Duration(milliseconds: 1500));
    await t.pumpWidget(const SizedBox());
    var done = false, failed = false;
    unawaited(FirstScreenPictures.settled([Completer<void>().future]).then((_) => done = true));
    unawaited(FirstScreenPictures.settled([Future<void>.error('x')]).then((_) => failed = true));
    await t.pump(const Duration(milliseconds: 1400));
    expect(failed, isTrue);
    expect(done, isFalse);
    await t.pump(const Duration(milliseconds: 200));
    expect(done, isTrue);
  });

  testWidgets('a missing file counts as answered', (t) async {
    await t.runAsync(() => FirstScreenPictures.loaded(const AssetImage('assets/none.png')).timeout(const Duration(seconds: 5)));
    await t.runAsync(() => FirstScreenPictures.loaded(const AssetImage('assets/images/home_road_night.jpg')).timeout(const Duration(seconds: 5)));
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
