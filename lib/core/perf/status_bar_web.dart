import 'dart:js_interop';

@JS('flStatusBarRoom')
external JSNumber _room();

/// The see-through status bar test (index.html): the room above the app in
/// logical pixels, or 0 when it is not on.
double statusBarRoom() {
  try {
    return _room().toDartDouble;
  } catch (_) {
    return 0;
  }
}

@JS('flBottomRoom')
external JSNumber _bottom();

/// The height the iPhone's Home Screen app left off at the bottom (index.html,
/// owner 03.12.2026), now given back to the app: kept as the bottom safe area
/// so fields and buttons stay where they were while the ground runs to the
/// edge. 0 when not on.
double bottomRoom() {
  try {
    return _bottom().toDartDouble;
  } catch (_) {
    return 0;
  }
}
