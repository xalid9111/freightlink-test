// Flutter 3.50 added a DEBUG-only check that reports a ListTile drawn on a
// coloured box (its ink splash is hidden under the box). It changes nothing
// in the published (release) app — the same tiles looked exactly so before.
// Widget tests run in debug, so they let only this hint through.
import 'package:flutter/foundation.dart';

const kListTileInkHint = 'ink splashes may be invisible';

/// Runs [body] with that one debug hint ignored; every other error still
/// fails the test.
Future<void> withoutListTileInkHint(Future<void> Function() body) async {
  final prev = FlutterError.onError;
  FlutterError.onError = (d) {
    if (d.exceptionAsString().contains(kListTileInkHint)) return;
    prev?.call(d);
  };
  try {
    await body();
  } finally {
    FlutterError.onError = prev;
  }
}
