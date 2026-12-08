import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/startup/first_screen_shot.dart';

/// "Dərhal görünən ilk ekran" (owner, 08.12.2026, "B təsdiq"): the kept
/// picture of the Yüklər page's first screen shows at once on the next open.
void main() {
  String src(String p) => File(p).readAsStringSync();
  String look({String? uid = 'u1', bool day = false, String locale = 'az', double scale = 1}) =>
      firstShotLook(uid: uid, isDay: day, background: 0xFF02050C, accent: 0xFFFF5A1F, locale: locale, uiScale: scale);
  FirstShotMeta meta(String l, {DateTime? at, double w = 390, double h = 844}) =>
      FirstShotMeta(look: l, at: at ?? DateTime(2026, 12, 8, 10), width: w, height: h);
  final now = DateTime(2026, 12, 8, 11);
  bool wanted({
    bool phone = true,
    bool onLoads = true,
    bool touched = false,
    bool keyboard = false,
    bool visible = true,
    FirstShotMeta? m,
    String? l,
    Size size = const Size(390, 844),
  }) =>
      firstShotWanted(
          phone: phone,
          onLoads: onLoads,
          touched: touched,
          keyboard: keyboard,
          visible: visible,
          meta: m,
          look: l ?? look(),
          size: size,
          now: now);

  test('the look changes with the account, day / night, language and text size', () {
    final base = look();
    expect(look(uid: 'u2'), isNot(base));
    expect(look(uid: null), isNot(base), reason: 'signed out = a visitor');
    expect(look(day: true), isNot(base));
    expect(look(locale: 'ru'), isNot(base));
    expect(look(scale: 1.25), isNot(base));
    expect(look(), base);
  });

  test('a kept picture of another look is dropped (sign-out, other account, other language)', () {
    expect(firstShotStale(null, look()), isFalse);
    expect(firstShotStale(meta(look()), look()), isFalse);
    expect(firstShotStale(meta(look()), look(uid: null)), isTrue);
    expect(firstShotStale(meta(look()), look(locale: 'en')), isTrue);
  });

  test('taken only on a phone, on Yüklər at its top, untouched, no keyboard, visible', () {
    expect(wanted(), isTrue, reason: 'nothing kept yet');
    expect(wanted(phone: false), isFalse, reason: 'the computer keeps its logo');
    expect(wanted(onLoads: false), isFalse);
    expect(wanted(touched: true), isFalse, reason: 'scrolled / a sheet may be open');
    expect(wanted(keyboard: true), isFalse);
    expect(wanted(visible: false), isFalse);
  });

  test('a fresh picture of the same look and size is not taken again', () {
    expect(wanted(m: meta(look())), isFalse);
    expect(wanted(m: meta(look(), at: now.subtract(const Duration(hours: 7)))), isTrue, reason: 'older than 6 h');
    expect(wanted(m: meta(look(locale: 'tr'))), isTrue, reason: 'another look');
    expect(wanted(m: meta(look()), size: const Size(390, 800)), isTrue, reason: 'another screen size');
    expect(wanted(m: meta(look()), size: const Size(391, 845)), isFalse, reason: '±2 pt is the same');
  });

  test('the kept facts are read safely', () {
    expect(FirstShotMeta.parse(null), isNull);
    expect(FirstShotMeta.parse(''), isNull);
    expect(FirstShotMeta.parse('{bad'), isNull);
    expect(FirstShotMeta.parse(jsonEncode({'v': 2, 'look': 'x', 'at': 1, 'w': 1, 'h': 1})), isNull);
    final m = FirstShotMeta.parse(jsonEncode({'v': 1, 'look': 'x', 'at': 1765000000000, 'w': 390, 'h': 844, 'uid': 'u'}));
    expect(m!.look, 'x');
    expect(m.width, 390);
    expect(m.height, 844);
  });

  test('index.html shows the picture only when everything matches, else the logo', () {
    final html = src('web/index.html');
    final block = html.substring(html.indexOf("var FIRST_SHOT_KEY = 'fl_first_screen_v1';"));
    // Never with the start-up animation, only on a phone, only on Yüklər.
    expect(block, contains('startupState.active) return;'));
    expect(block, contains("startupDevice() !== 'phone'"));
    expect(block, contains("route === '' || route === '/' || route === '/cargo'"));
    // Same account, theme, size; at most 7 days.
    expect(block, contains('if (m.uid !== firstShotUid()) return;'));
    expect(block, contains("? 'day' : 'night')) return;"));
    expect(block, contains('Math.abs(m.w - window.innerWidth) > 2'));
    expect(block, contains('var FIRST_SHOT_MAX_AGE_MS = 7 * 24 * 3600 * 1000;'));
    // Reading it never holds the page: the logo comes back after 0.8 s.
    expect(block, contains('var FIRST_SHOT_READ_MS = 800;'));
    // The picture never stays longer than 1.5 s after the app's first frame.
    expect(block, contains('var FIRST_SHOT_HOLD_MS = 1500;'));
    final hide = block.substring(block.indexOf('window.flHideSplash = function () {'));
    expect(hide.substring(0, hide.indexOf('};')), contains('if (firstShotHolds()) return;'));
    expect(hide.substring(0, hide.indexOf('};')), contains('startupState.appReady = true;'));
    // The picture fills the page and its logo / spinner stay hidden.
    expect(html, contains('#app-loading #first-shot {'));
    expect(html, contains('#app-loading.shot-on .spinner { visibility: hidden; }'));
    // A cache name the app-file worker never deletes.
    expect(block, contains("var FIRST_SHOT_CACHE = 'tirlink-shot-v1';"));
    expect(src('web/push_sw.js'), contains('/^tirlink-app-/.test(k)'));
  });

  test('the app is wrapped once, the Yüklər page reports its first cards', () {
    expect(src('lib/main.dart'), contains('builder: (context, child) => ScrollPerfScope(\n          // The first screen'));
    expect(src('lib/main.dart'), contains('child: FirstScreenShotScope('));
    final page = src('lib/features/cargo/presentation/cargo_marketplace_screen.dart');
    expect(page.indexOf('FirstScreenShot.cardsBuilt();') > page.indexOf("StartupMeter.mark('cards');"), isTrue);
  });
}
