import 'dart:js_interop';

@JS('flAutoFix.ua')
external JSString _ua();

@JS('flAutoFix.reload')
external void _reload();

@JS('flAutoFix.hidden')
external JSBoolean _hidden();

@JS('flFreshReload')
external JSBoolean _freshReload();

@JS('flEngineReloadAllowed')
external JSBoolean _engineReloadAllowed();

@JS('flEngineMemoryMb')
external JSNumber _engineMemoryMb();

String userAgent() {
  try {
    return _ua().toDart;
  } catch (_) {
    return '';
  }
}

void reloadPage() {
  try {
    _reload();
  } catch (_) {}
}

bool pageHidden() {
  try {
    return _hidden().toDart;
  } catch (_) {
    return false;
  }
}

/// Fresh app files + one reload (web/pwa_guard.js); false when it was
/// already done in the last minutes (then the page shows the retry button).
bool freshReload() {
  try {
    return _freshReload().toDart;
  } catch (_) {
    return false;
  }
}

/// May the page be loaded again after the drawing engine broke down (at most
/// once in 2 minutes, web/pwa_guard.js)? Asking counts as the one time.
bool engineReloadAllowed() {
  try {
    return _engineReloadAllowed().toDart;
  } catch (_) {
    return false;
  }
}

/// The drawing engine's memory in MB, null when it cannot be read.
int? engineMemoryMb() {
  try {
    final mb = _engineMemoryMb().toDartInt;
    return mb > 0 ? mb : null;
  } catch (_) {
    return null;
  }
}
