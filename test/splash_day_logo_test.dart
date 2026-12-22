// The start-up logo (owner's screen recording, 21.12.2026: the logo dropped
// ~22 pt 0.6 s after it showed; choice B: a day start-up logo in Admin →
// Loqolar, SQL 0159).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/brand/site_logos.dart';
import 'package:freightlink/features/admin/presentation/admin_logos_page.dart';

void main() {
  final html = File('web/index.html').readAsStringSync();

  test('the logo stands where it first appears (no jump while the bars settle)', () {
    expect(html, contains('<script id="splash-place">'));
    expect(html, contains("de.style.setProperty('--fl-splash-y', Math.round(y) + 'px');"));
    expect(html, contains('var y = h / 2, sh = window.screen && window.screen.height;'));
    // only a new width (a turn of the phone) measures again
    expect(html, contains("window.addEventListener('resize', function () { if (window.innerWidth !== w) place(); });"));
    expect(html, contains('top: var(--fl-splash-y, 50%);'));
    expect(html, contains('transform: translate(-50%, -50%);'));
    // the spinner hangs under the logo, it no longer pushes it up
    expect(html, contains('top: calc(var(--fl-splash-y, 50%) + 50px);'));
    // the place script stands right after the start-up markup (before the first paint)
    expect(html.indexOf('<script id="splash-place">'), greaterThan(html.indexOf('<div id="app-loading">')));
    expect(html.indexOf('<script id="splash-place">'), lessThan(html.indexOf('<script id="site-logos">')));
  });

  test('day mode: the day logo, never the night one', () {
    expect(html, contains('function splashOf(o) { return isDay ? o.splash_day : o.splash; }'));
    expect(html, contains('if (isDay && !saved.splash_day) builtInDay();'));
    expect(html, contains('applySplash(splashOf(saved));'));
    expect(html, contains('applySplash(splashOf(o));'));
    expect(html.contains('applySplash(saved.splash);'), isFalse);
  });

  test('Admin → Loqolar has the fourth place; the app knows the slot', () {
    expect(SiteLogos.slots, ['app_icon', 'home_logo', 'splash', 'splash_day']);
    expect(identical(SiteLogos.of('splash_day'), SiteLogos.splashDay), isTrue);
    expect(identical(SiteLogos.of('splash'), SiteLogos.splash), isTrue);
    expect(kLogoPlaces.map((p) => p.slot), ['app_icon', 'home_logo', 'splash', 'splash_day']);
  });
}
