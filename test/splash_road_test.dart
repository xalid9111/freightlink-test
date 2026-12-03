// The start-up screen (owner, 04.12.2026): the logo a little smaller (72 →
// 56 px), the turning circle replaced by "C — Yol xətti" (orange road
// markings running under the logo; the owner chose it from the samples), and
// the logo no longer jumps twice while the Home Screen app starts — the box
// keeps one height from the first moment instead of following the page's
// height, which Flutter's viewport tag swap and iOS's late status-bar room
// change twice during start-up.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final html = File('web/index.html').readAsStringSync();
  String rule(String selector) {
    final i = html.indexOf('$selector {');
    expect(i, greaterThan(0), reason: selector);
    return html.substring(i, html.indexOf('}', i));
  }

  test('the logo is 56 px, rounded like the app icon', () {
    expect(rule('#app-loading img'), allOf(contains('width: 56px;'), contains('height: 56px;'), contains('border-radius: 12.5px;')));
    expect(html, contains('width="56" height="56"'));
    expect(html, isNot(contains('width="72" height="72"')));
  });

  test('the loader is the road line, not a turning circle', () {
    final road = rule('#app-loading .spinner');
    expect(road, contains('width: 72px;'));
    expect(road, contains('height: 3px;'));
    expect(road, isNot(contains('border-radius: 50%')));
    expect(rule('#app-loading .spinner::before'), contains('repeating-linear-gradient(90deg, #FF5A1F 0 10px, transparent 10px 18px)'));
    expect(html, contains('@keyframes fl-road { to { transform: translateX(-18px); } }'));
    expect(html, isNot(contains('fl-spin')));
    // Still for less motion; hidden with the logo while the start-up clip runs.
    expect(html, contains('#app-loading .spinner::before { animation: none; }'));
    expect(html, contains('#app-loading.startup-playing .spinner { visibility: hidden; }'));
  });

  test('the page box is never resized (owner, 04.12.2026: "saytın alt və üst hissəsinə toxunma")', () {
    // The splash-pin script set #app-loading's height in the Home Screen
    // app; it is gone — the box keeps inset: 0 as before.
    expect(html, isNot(contains('splash-pin')));
    expect(html, isNot(contains("el.style.height = h + 'px';")));
    expect(rule('#app-loading'), contains('inset: 0;'));
  });
}
