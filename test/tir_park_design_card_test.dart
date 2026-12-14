// The phone's Xəritə page (owner's picture, 14.12.2026): a park in
// "Yaxınlıqda olan TIR parkları" is the park's own round picture (else the
// name's initials), the name, "56 km ›", and the heart + "Paylaş" over the
// card's upper right edge. The names never overflow on a narrow phone, in
// any of the six languages, at a big text size.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/core/localization/locale_controller.dart';
import 'package:freightlink/features/covers/profile_covers.dart';
import 'package:freightlink/features/favorites/favorites.dart';
import 'package:freightlink/features/tirpark/domain/tir_park.dart';
import 'package:freightlink/features/tirpark/presentation/tir_park_design_card.dart';

String src(String p) => File(p).readAsStringSync();
AppStrings lang(String l) => AppStrings(Map<String, String>.from(jsonDecode(src('assets/i18n/$l.json')) as Map));

const park = TirPark(
  id: 'p1',
  name: 'Utep Reklam Böyük TIR Dayanacağı Bakı–Şamaxı yolu',
  lat: 40.4,
  lng: 49.8,
  city: 'Bakı',
  status: 'approved',
);

Widget host(AppStrings s, {required double width, double scale = 1, TirPark p = park}) => ProviderScope(
      overrides: [
        stringsProvider.overrideWithValue(s),
        placeMediaProvider.overrideWith((ref, k) async => const PlaceMedia()),
        userFavoritesProvider.overrideWith((ref) async => const <FavKey>[]),
      ],
      child: MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: Size(width, 800), textScaler: TextScaler.linear(scale)),
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: width - 28,
                child: TirParkDesignCard(park: p, km: 56, s: s, onTap: () {}),
              ),
            ),
          ),
        ),
      ),
    );

void main() {
  test('initials of a park name', () {
    expect(TirParkDesignCard.initialsOf('Utep Reklam'), 'UR');
    expect(TirParkDesignCard.initialsOf('  '), 'P');
  });

  for (final l in ['az', 'tr', 'en', 'ru', 'ka', 'zh']) {
    for (final w in [320.0, 390.0]) {
      for (final scale in [1.0, 1.25]) {
        testWidgets('park card $l ${w.round()} pt × $scale: no overflow', (t) async {
          await t.pumpWidget(host(lang(l), width: w, scale: scale));
          await t.pump();
          expect(t.takeException(), isNull);
          expect(find.byKey(const ValueKey('tp-card-p1')), findsOneWidget);
          expect(find.byKey(const ValueKey('tp-share-p1')), findsOneWidget);
          expect(find.byKey(const ValueKey('tp-route-p1')), findsOneWidget);
          expect(find.byKey(const ValueKey('fav-park-p1')), findsOneWidget);
          expect(find.text('56 km'), findsOneWidget);
        });
      }
    }
  }

  testWidgets('no heart on a park waiting for approval', (t) async {
    await t.pumpWidget(host(lang('az'), width: 390, p: const TirPark(id: 'p2', name: 'Park', lat: 0, lng: 0)));
    await t.pump();
    expect(find.byKey(const ValueKey('fav-park-p2')), findsNothing);
    expect(find.byKey(const ValueKey('tp-share-p2')), findsOneWidget);
    // No real point on the map (0, 0): no "Marşrut".
    expect(find.byKey(const ValueKey('tp-route-p2')), findsNothing);
  });
}
