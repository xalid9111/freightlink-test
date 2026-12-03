import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// Tells web/pwa_guard.js whether the open page is a main page and which
/// neighbours it has, so the browser's own back / forward swipe there moves
/// one icon (owner, 04.12.2026) instead of jumping through the history.
void publishTabInfo({required bool root, required bool prev, required bool next}) {
  try {
    final info = JSObject()
      ..['root'] = root.toJS
      ..['prev'] = prev.toJS
      ..['next'] = next.toJS;
    globalContext['flTabInfo'] = info;
  } catch (_) {}
}

/// pwa_guard.js calls window.flTabStep(dir) (−1 / +1) once the browser is
/// back on the page it left; true = the app changed the page.
void registerTabStep(bool Function(int dir)? step) {
  try {
    globalContext['flTabStep'] = step == null ? null : ((JSNumber dir) => step(dir.toDartInt).toJS).toJS;
  } catch (_) {}
}
