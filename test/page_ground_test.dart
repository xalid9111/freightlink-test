// Safari 26 tints its address bar / status bar and the area under its bottom
// toolbar with the page's html / body background (it no longer reads
// theme-color). Owner, 01.12.2026 (TırLink beside Google Sites in the app
// switcher): the bars stayed #02050C — index.html's classic ground — beside
// the graphite app. The running app now paints html / body with its own
// ground every time a palette is put in use.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AppColors.use paints the page ground (web) with the palette background', () {
    final theme = File('lib/core/theme/app_theme.dart').readAsStringSync();
    expect(theme, contains("import 'page_ground_stub.dart' if (dart.library.js_interop) 'page_ground_web.dart' as page_ground;"));
    expect(theme, contains('page_ground.applyPageGround('));
    final web = File('lib/core/theme/page_ground_web.dart').readAsStringSync();
    expect(web, contains("root.style.setProperty('background-color', hex);"));
    expect(web, contains("doc.body?.style.setProperty('background-color', hex);"));
    expect(web, contains("root.classList.toggle('neu', neumorph);"));
    expect(web, contains("root.setAttribute('data-ground', hex);"));
  });

  test('the start-up clip gives theme-color back as the app\'s ground, not the old copy', () {
    final html = File('web/index.html').readAsStringSync();
    expect(html, contains("var ground = document.documentElement.getAttribute('data-ground');"));
    expect(html, contains("meta.setAttribute('content', ground || startupState.themeColor);"));
  });

  test('MaterialApp gives Flutter the page ground for theme-color (not primaryColor #141218)', () {
    final main = File('lib/main.dart').readAsStringSync();
    expect(main, contains('color: AppColors.background,'));
  });
}
