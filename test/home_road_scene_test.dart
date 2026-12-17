// The phone's Yüklər page: the live map out, the owner's road pictures as the
// whole page's background (owner, 17.12.2026: "Xəritə çıxarılır. Yerində
// gecə və gündüz üçün bu şəkillər əvəz edir … rəsmi bütün arxa fon olaraq
// düzəlt").
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/theme/app_theme.dart';
import 'package:freightlink/features/cargo/presentation/cargo_marketplace_screen.dart';

void main() {
  tearDown(() => AppColors.use(AppPalette.dark));

  test('both pictures are bundled and light enough for phones', () {
    for (final day in [true, false]) {
      final f = File(HomeRoadScene.assetFor(day: day));
      expect(f.existsSync(), isTrue, reason: f.path);
      expect(f.lengthSync(), lessThan(200 * 1024), reason: f.path);
    }
  });

  testWidgets('night: the night road; day: the day road under a veil for the dark texts', (t) async {
    AppColors.use(AppPalette.dark);
    await t.pumpWidget(const MaterialApp(home: HomeRoadScene()));
    final night = t.widget<DecoratedBox>(find.byKey(const ValueKey('home-road-scene')));
    expect(((night.decoration as BoxDecoration).image!.image as AssetImage).assetName, 'assets/images/home_road_night.jpg');
    expect(find.byKey(const ValueKey('home-road-day-veil')), findsNothing);
    AppColors.use(AppPalette.light);
    await t.pumpWidget(const MaterialApp(home: HomeRoadScene(key: ValueKey('d'))));
    final dayBox = t.widget<DecoratedBox>(find.byKey(const ValueKey('home-road-scene')));
    expect(((dayBox.decoration as BoxDecoration).image!.image as AssetImage).assetName, 'assets/images/home_road_day.jpg');
    expect(find.byKey(const ValueKey('home-road-day-veil')), findsOneWidget);
    // Owner's choice B: scrolled, the day picture gives way to white.
    Color overlay() => t.widget<ColoredBox>(find.byKey(const ValueKey('home-road-day-scrolled'))).color;
    HomeRoadScene.scrolled.value = 0;
    await t.pump();
    expect(overlay().a, 0);
    HomeRoadScene.scrolled.value = HomeRoadScene.dayFadeAfter * 2;
    await t.pump();
    expect(overlay().a, 1);
    HomeRoadScene.scrolled.value = 0;
  });

  test('wired: behind the whole page, the map gone, its room kept; the computer unchanged', () {
    final m = File('lib/features/cargo/presentation/cargo_marketplace_screen.dart').readAsStringSync();
    expect(m, contains('const Positioned.fill(child: RepaintBoundary(child: HomeRoadScene())),'));
    expect(m.contains('LiveMap('), isFalse);
    expect(m, contains("key: const ValueKey('home-road-room'),"));
    expect(File('lib/features/cargo/presentation/cargo_marketplace_desktop.dart').readAsStringSync(), contains('LiveMap(liveLabel:'));
  });
}
