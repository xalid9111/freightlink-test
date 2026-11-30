import 'package:web/web.dart' as web;

/// The page's own ground (html + body) = the app's ground colour.
///
/// Safari 26 on the iPhone (owner, 01.12.2026: TırLink beside Google Sites in
/// the app switcher) no longer reads theme-color: it tints the area behind
/// its address bar / the status bar and under its bottom toolbar with the
/// background of html / body (Flutter makes body a fixed box at every edge).
/// index.html only knows the colour from the LAST start (the classic #02050C
/// until html.neu is set), so the bars stayed near-black beside the graphite
/// app. Now the running app paints html / body with its real ground, sets
/// theme-color (older Safari, Chrome on Android, the Home Screen app) and keeps
/// html.neu / html.day in step, so the next start begins with the same colour.
void applyPageGround(String hex, {required bool neumorph, required bool day}) {
  try {
    final doc = web.document;
    final root = doc.documentElement as web.HTMLElement?;
    if (root == null) return;
    root.style.setProperty('background-color', hex);
    doc.body?.style.setProperty('background-color', hex);
    root.classList.toggle('neu', neumorph);
    root.classList.toggle('day', day);
    // index.html restores theme-color after the start-up clip: it reads this.
    root.setAttribute('data-ground', hex);
    final clip = doc.querySelector('#app-loading.startup-playing, #app-loading.startup-pending') != null;
    if (!clip) doc.querySelector('meta[name="theme-color"]')?.setAttribute('content', hex);
  } catch (_) {}
}
