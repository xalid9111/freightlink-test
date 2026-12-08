import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Owner, 07.12.2026 ("A təsdiq"): the iPhone Home Screen app downloaded the
/// 1.9 MB main.dart.js on every open. push_sw.js keeps that one file of the
/// PUBLISHED version (app_build.txt = the commit, written by deploy.yml);
/// a new version reaches the device at once; pwa_guard.js registers the
/// worker for everybody, after the start, asking for nothing.
void main() {
  String src(String p) => File(p).readAsStringSync();

  test('the kept copy is used only for the version read from the network now', () {
    final sw = src('web/push_sw.js');
    expect(sw, contains("fetch('/app_build.txt?t=' + Date.now(), opts)"));
    expect(sw, contains("var opts = { cache: 'no-store' };"));
    expect(sw, contains("hit.headers.get('X-TirLink-Build') === build"));
    // Kept only when the file carries the commit (no old file under a new tag).
    expect(sw, contains("text.indexOf('\"' + build + '\"') < 0) return;"));
    // Unknown version / a reload request: the network, as before.
    expect(sw, contains('if (build && hit.headers.get'));
    expect(sw, contains("if (req.cache === 'reload' || req.cache === 'no-store') return fetch(req);"));
    expect(sw, contains('return await Promise.race([version, deadline]);'));
    expect(sw, contains('}, 3000);'));
    // Kill switch removes the copy.
    expect(sw, contains('var APP_CACHE_ON = true;'));
    expect(sw, contains("(!APP_CACHE_ON || k !== APP_CACHE)"));
    expect(sw, contains("if (!APP_CACHE_ON) return;"));
  });

  // Owner, 07.12.2026: "Versiya nişanını da sürətləndir".
  test('the version is asked for at the page open, used once, at most 10 s old', () {
    final sw = src('web/push_sw.js');
    expect(sw, contains("if (req.mode === 'navigate') {"));
    expect(sw, contains('early = { at: Date.now(), promise: currentBuild() };'));
    expect(sw, contains('if (early && now - early.at < 10000) {'));
    expect(sw, contains('early = null;'));
    expect(sw, contains('var pendingBuild = buildFor(Date.now());'));
    expect(sw, contains('if (hit) {\n    var build = await pendingBuild;'));
    // The page itself is never answered by the worker.
    final nav = sw.substring(sw.indexOf("if (req.mode === 'navigate') {"));
    expect(nav.substring(0, nav.indexOf('}')).contains('respondWith'), isFalse);
  });

  test('deploy writes the version; deploy still runs only on main', () {
    final d = src('.github/workflows/deploy.yml');
    expect(d, contains("printf '%s' \"\${{ github.sha }}\" > build/web/app_build.txt"));
    expect(d, contains('--dart-define=BUILD_ID=\${{ github.sha }}'));
    expect(d, contains('  push:\n    branches: [main]'));
    expect(File('web/app_build.txt').existsSync(), isFalse, reason: 'only the deploy writes it');
  });

  test('pwa_guard registers the one site worker after load, never in index.html', () {
    final g = src('web/pwa_guard.js');
    expect(g, contains("navigator.serviceWorker.register('/push_sw.js', { scope: '/' })"));
    expect(g, contains('}, 4000);'));
    expect(g, contains("window.addEventListener('load', keepApp);"));
    expect(src('web/index.html'), isNot(contains('serviceWorker.register(')));
    // The push worker is still never unregistered by the cleanup.
    expect(g, contains('return !(w && isPush(w.scriptURL));'));
  });
}
