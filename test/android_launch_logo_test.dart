// The Android Home Screen app's start-up logo stands where Android's own
// launch icon stood (owner, 22.12.2026, choice A): the middle of the whole
// screen and 78 px, so the two black screens look like one (no jump).
// Elsewhere (browser tabs, iPhone, computers) the logo is as before.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final html = File('web/index.html').readAsStringSync();
  final start = html.indexOf('<script id="splash-place">');
  final block = html.substring(start, html.indexOf('</script>', start));

  test('only the Android Home Screen app', () {
    expect(block, contains('/Android/i.test(navigator.userAgent)'));
    expect(block, contains("window.matchMedia('(display-mode: standalone)').matches"));
    expect(block, contains('if (android && sh >= h && sh - h <= 160) {'));
  });

  test('the middle of the whole screen, the launch icon size', () {
    // Minus the clock's bar: the page starts under it (owner's 2nd video,
    // 22.12.2026: without it the logo dropped ~40 pt).
    expect(block, contains('y = sh / 2 - clockBar(sh - h);'));
    expect(block, contains('if (missing <= 30) return 0;'));
    expect(block, contains('Math.max(24, Math.min(48, missing - (missing >= 100 ? 80 : 24)))'));
    expect(block, contains("de.classList.add('fl-android-launch');"));
    expect(html, contains('html.fl-android-launch #app-loading img { width: 78px; height: 78px; }'));
    // An admin's own start-up picture keeps its square corners.
    expect(html, contains('html.fl-android-launch #app-loading:not([data-custom-splash]) img { border-radius: 17px; }'));
  });

  test('everywhere else unchanged: the window middle, 72 px', () {
    expect(block, contains('var y = h / 2'));
    expect(html, contains('width: 72px;\n      height: 72px;'));
  });
}
