import 'dart:js_interop';
import 'dart:typed_data';

// The helpers of web/index.html (script "first-screen"); missing = no-ops.

@JS('flFirstScreenMeta')
external JSFunction? get _meta;

@JS('flSaveFirstScreen')
external JSFunction? get _save;

@JS('flDropFirstScreen')
external JSFunction? get _drop;

@JS('flFirstScreenReady')
external JSFunction? get _ready;

@JS('flFirstScreenShownAt')
external JSFunction? get _shownAt;

String? firstScreenMeta() {
  try {
    final v = _meta?.callAsFunction().dartify();
    return v is String ? v : null;
  } catch (_) {
    return null;
  }
}

void saveFirstScreen(Uint8List rgba, int width, int height, String meta) {
  try {
    _save?.callAsFunction(null, rgba.toJS, width.toJS, height.toJS, meta.toJS);
  } catch (_) {}
}

void dropFirstScreen() {
  try {
    _drop?.callAsFunction();
  } catch (_) {}
}

void firstScreenReady() {
  try {
    _ready?.callAsFunction();
  } catch (_) {}
}

int? firstScreenShownAt() {
  try {
    final v = _shownAt?.callAsFunction().dartify();
    if (v is! num || v < 0) return null;
    return v.round();
  } catch (_) {
    return null;
  }
}
