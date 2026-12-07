import 'dart:js_interop';

/// Web / PWA: flWheelHaptic in web/index.html (navigator.vibrate where
/// available, best-effort switch-haptic on iPhone). Fails silently.
@JS('flWheelHaptic')
external void _haptic(int kind);

@JS('navigator.vibrate')
external JSAny? get _vibrate;

/// iPhone Safari has no vibration API (owner, 06.12.2026: the feed then
/// does no per-frame work for a haptic that cannot be felt).
bool platformCanVibrate() {
  try {
    return _vibrate != null;
  } catch (_) {
    return false;
  }
}

void platformHaptic(bool isAd) {
  try {
    _haptic(isAd ? 1 : 0);
  } catch (_) {}
}
