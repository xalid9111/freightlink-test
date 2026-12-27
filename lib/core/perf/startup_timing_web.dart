import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Milliseconds since the page started loading (performance.now()).
double startupNow() {
  try {
    return web.window.performance.now();
  } catch (_) {
    return -1;
  }
}

/// Calls [f] once if the page is, or goes, out of sight (another app or tab):
/// the browser then stops it, and the wait is not a slow start.
void whenPageHidden(void Function() f) {
  try {
    final doc = web.document;
    if (doc.visibilityState == 'hidden') return f();
    void check(web.Event _) {
      if (doc.visibilityState == 'hidden') f();
    }

    doc.addEventListener('visibilitychange', check.toJS, web.AddEventListenerOptions(once: true));
  } catch (_) {}
}

/// The page's own timings, read from the browser (no network, no personal
/// data): html = the page itself, js = main.dart.js, wasm = the drawing engine
/// (CanvasKit) — each "end ms / KB" (0 KB = from the device's cache) — and
/// whether it runs as the Home Screen app.
Map<String, Object> startupPageTimes() {
  final out = <String, Object>{};
  try {
    final p = web.window.performance;
    final nav = p.getEntriesByType('navigation').toDart;
    if (nav.isNotEmpty) {
      final n = nav.first as web.PerformanceNavigationTiming;
      out['html'] = '${n.responseEnd.round()}ms/${(n.transferSize / 1024).round()}KB';
      out['dom'] = '${n.domContentLoadedEventEnd.round()}ms';
    }
    for (final e in p.getEntriesByType('resource').toDart) {
      final r = e as web.PerformanceResourceTiming;
      final name = r.name.split('?').first;
      final key = name.endsWith('/main.dart.js')
          ? 'js'
          : name.endsWith('canvaskit.wasm')
              ? 'wasm'
              : null;
      if (key == null || out.containsKey(key)) continue;
      out[key] = '${r.responseEnd.round()}ms/${(r.transferSize / 1024).round()}KB';
    }
    out['standalone'] = web.window.matchMedia('(display-mode: standalone)').matches ? 1 : 0;
  } catch (_) {}
  return out;
}
