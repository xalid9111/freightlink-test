import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Owner, 22.12.2026 ("ikona basıldığında ən sürətli açılış"): push_sw.js
/// keeps the whole app shell of one published version (before, since
/// 07.12.2026, only main.dart.js). The opening asks the network for nothing
/// of it; a new version is fetched after the opening and shows next time.
void main() {
  String src(String p) => File(p).readAsStringSync();

  test('only a complete, checked version becomes current', () {
    final sw = src('web/push_sw.js');
    expect(sw, contains("fetch('/app_build.txt?t=' + Date.now(), { cache: 'no-store'"));
    expect(sw, contains('list.build !== build'));
    expect(sw, contains("if (await sha256(body) !== sha) throw new Error(path + ' changed');"));
    final update = sw.substring(sw.indexOf('async function update()'), sw.indexOf('async function sweep('));
    expect(update.indexOf('await Promise.all([worker()'), lessThan(update.indexOf('await writeMeta(CURRENT, build);')));
    expect(update, contains('await caches.delete(name);\n    throw e;'));
    // Kill switch removes everything kept.
    expect(sw, contains('var APP_CACHE_ON = true;'));
    expect(sw, contains('(!APP_CACHE_ON && /^tirlink-(shell|meta)-/.test(k))'));
    expect(sw, contains('if (!APP_CACHE_ON) return;'));
  });

  test('a page keeps the files of its own version; anything unknown = the network', () {
    final sw = src('web/push_sw.js');
    expect(sw, contains('caches.open(SHELL + build)).match(path)'));
    expect(sw, contains("if (url.pathname === '/' || url.pathname === '/index.html') event.respondWith(page(event));"));
    expect(sw, contains('url.origin !== self.location.origin) return;'));
    expect(sw, contains(r'/\/i18n\//.test(url.pathname)'));
    expect('return fetch(event.request);'.allMatches(sw).length, 2);
  });

  test('the shell list is written by the deploy, after index.html is final', () {
    final d = src('.github/workflows/deploy.yml');
    final list = d.indexOf('python3 scripts/app_shell_manifest.py build/web "\${{ github.sha }}"');
    expect(list, greaterThan(d.indexOf("Fill index.html's public Supabase address")));
    expect(list, lessThan(d.indexOf('actions/upload-pages-artifact')));
    expect(File('web/app_shell.json').existsSync(), isFalse, reason: 'only the deploy writes it');
  });

  test('the logo work is done once and kept, never in the busy start', () {
    final h = src('web/index.html');
    expect(h, contains('if (m) useIcons(m); else later(function () { makeIcons(url, revision); });'));
    expect(h, contains('if (ready) { show(ready.src, ready.side); return; }'));
    expect(h, contains('later(function () { iconImage(src).then(function (image) {'));
    expect(h, contains('if (window.flAfterOpening) window.flAfterOpening();'));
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
    expect(g, contains("postMessage('fl-shell-check')"));
    expect(g, contains("window.addEventListener('load', keepApp);"));
    expect(src('web/index.html'), isNot(contains('serviceWorker.register(')));
    // The push worker is still never unregistered by the cleanup.
    expect(g, contains('return !(w && isPush(w.scriptURL));'));
  });
}
