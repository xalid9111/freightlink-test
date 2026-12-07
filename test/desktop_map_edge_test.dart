import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Owner, 07.12.2026: a straight vertical line on the computer's Loads map —
/// rings near the map's left edge were drawn outside the fade mask and cut
/// on the box's edge. The hero map box must stay clipped.
void main() {
  test('the computer hero map is clipped to its box', () {
    final src = File('lib/features/cargo/presentation/cargo_marketplace_desktop.dart').readAsStringSync();
    final box = src.indexOf('height: mapBoxH,');
    expect(box, greaterThan(0));
    final clip = src.indexOf('child: ClipRect(', box);
    final mask = src.indexOf('child: ShaderMask(', box);
    expect(clip, greaterThan(box));
    expect(clip, lessThan(mask));
  });
}
