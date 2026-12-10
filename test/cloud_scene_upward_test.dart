// The top cloud picture reaches the top of the Yüklər page (owner,
// 10.12.2026, "A"): above the picture its own sky colour, no band of
// another colour; the picture stays where it was, on the map.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/theme/app_theme.dart';
import 'package:freightlink/features/cargo/presentation/cargo_marketplace_screen.dart';

void main() {
  // live_map_cloud_test checks that each picture's top row IS this colour.
  test('the sky colour is the ground the pictures were drawn for', () {
    expect(CloudSceneUpward.skyOf(day: false), AppPalette.dark.hero);
    expect(CloudSceneUpward.skyOf(day: true), AppPalette.light.hero);
  });

  testWidgets('the whole title area is the scene; the picture sits at its bottom, full width', (tester) async {
    await tester.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: Center(child: SizedBox(width: 390, height: 160, child: CloudSceneUpward(asset: 'assets/images/world_map_night_v4_top.jpg'))),
    ));
    final box = tester.widget<DecoratedBox>(find.byKey(const ValueKey('cloud-scene-upward')));
    final d = box.decoration as BoxDecoration;
    expect(d.color, AppPalette.dark.hero);
    expect(d.image!.fit, BoxFit.fitWidth);
    expect(d.image!.alignment, Alignment.bottomCenter);
    expect(tester.getSize(find.byKey(const ValueKey('cloud-scene-upward'))), const Size(390, 160));
  });

  test('only the top scene changed; the bottom scene keeps its picture as before', () {
    final s = File('lib/features/cargo/presentation/cargo_marketplace_screen.dart').readAsStringSync();
    expect(s, contains('if (outerTop) Positioned.fill(child: CloudSceneUpward(asset: asset)),'));
    expect(s, contains('if (!outerTop) Positioned.fill('));
    expect(s, contains('DecorationImage(image: AssetImage(asset), fit: BoxFit.fitWidth, alignment: alignment)'));
  });
}
