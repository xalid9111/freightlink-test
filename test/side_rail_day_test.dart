import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/router/floating_nav.dart' show FloatingNavItem;
import 'package:freightlink/core/router/side_rail_nav.dart';
import 'package:freightlink/core/theme/app_theme.dart';

// The rail's open round button by day (owner, 14.12.2026): its orange ring
// left 40 pt for icon + name, the 26 pt icon overflowed by 2 pt; the
// selected icon is 24 pt now. Checked with the real font, day and night.
void main() {
  setUpAll(() async {
    for (final w in ['Regular', 'Bold']) {
      final f = FontLoader('FreightLinkSans');
      f.addFont(Future.value(ByteData.view(File('assets/fonts/FreightLinkSans-$w.ttf').readAsBytesSync().buffer)));
      await f.load();
    }
  });

  const items = [
    FloatingNavItem(0, Icons.inventory_2_outlined, Icons.inventory_2, 'Yüklər'),
    FloatingNavItem(5, Icons.map_outlined, Icons.map, 'Xəritə'),
    FloatingNavItem(6, Icons.storefront_outlined, Icons.storefront, 'TIR Bazarı'),
    FloatingNavItem(3, Icons.chat_bubble_outline, Icons.chat_bubble, 'Mesajlar'),
    FloatingNavItem(4, Icons.person_outline, Icons.person, 'Profil'),
  ];

  for (final day in [true, false]) {
    for (final current in [0, 5, 6, 3, 4]) {
      testWidgets('rail ${day ? 'day' : 'night'}, open $current: no overflow', (t) async {
        AppColors.use(day ? AppPalette.light : AppPalette.dark);
        addTearDown(() => AppColors.use(AppPalette.dark));
        await t.pumpWidget(MaterialApp(
            theme: ThemeData(fontFamily: 'FreightLinkSans'),
            home: Scaffold(
                body: Align(
                    alignment: Alignment.centerLeft,
                    child: SideRailNav(items: items, current: current, onTap: (_) {})))));
        expect(t.takeException(), isNull);
      });
    }
  }
}
