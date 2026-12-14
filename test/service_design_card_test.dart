// The phone's Servislər / Mağazalar list (owner, 14.12.2026: "park kartı
// kimi et"): a service / shop is drawn like the park card — its own round
// logo (else the initials), the name, "56 km ›", heart + "Paylaş" over the
// upper edge; never overflowing on a narrow phone in any of the six
// languages at a big text size. While selected, Zəng et / Mesaj yaz stay.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/core/localization/locale_controller.dart';
import 'package:freightlink/features/covers/profile_covers.dart';
import 'package:freightlink/features/favorites/favorites.dart';
import 'package:freightlink/features/services/presentation/service_design_card.dart';
import 'package:freightlink/models/service_models.dart';

String src(String p) => File(p).readAsStringSync();
AppStrings lang(String l) => AppStrings(Map<String, String>.from(jsonDecode(src('assets/i18n/$l.json')) as Map));

const svc = ServiceProvider(
  id: 's1', ownerId: 'u9', kind: 'center', name: 'Yolüstü Böyük TIR Servis Mərkəzi Bakı–Şamaxı yolu', categories: ['engine'],
  lat: 40.4, lng: 49.8, isMobile: false, is24h: true, isActive: true, status: 'approved', isVerified: true,
  addedByAdmin: false, photos: [], ratingAvg: 0, ratingCount: 0, isPro: true, city: 'Bakı', distanceKm: 56,
);

Widget host(AppStrings s, {required double width, double scale = 1, bool selected = false}) => ProviderScope(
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
                child: ServiceDesignCard(
                  p: svc,
                  s: s,
                  kindLine: 'Servis mərkəzi · Mühərrik',
                  selected: selected,
                  onTap: () {},
                  footer: const Text('FOOTER'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

void main() {
  for (final l in ['az', 'tr', 'en', 'ru', 'ka', 'zh']) {
    for (final w in [320.0, 390.0]) {
      for (final scale in [1.0, 1.25]) {
        testWidgets('service card $l ${w.round()} pt × $scale: no overflow', (t) async {
          await t.pumpWidget(host(lang(l), width: w, scale: scale));
          await t.pump();
          expect(t.takeException(), isNull);
          expect(find.byKey(const ValueKey('svc-card-s1')), findsOneWidget);
          expect(find.byKey(const ValueKey('svc-share-s1')), findsOneWidget);
          expect(find.byKey(const ValueKey('svc-route-s1')), findsOneWidget);
          expect(find.byKey(const ValueKey('fav-service-s1')), findsOneWidget);
          expect(find.text('56.0 km'), findsOneWidget);
          expect(find.text('FOOTER'), findsNothing);
        });
      }
    }
  }

  testWidgets('selected: the contact part (Zəng et / Mesaj yaz) stays', (t) async {
    await t.pumpWidget(host(lang('az'), width: 320, scale: 1.25, selected: true));
    await t.pump();
    expect(t.takeException(), isNull);
    expect(find.text('FOOTER'), findsOneWidget);
  });

  test('the list uses it only on the design and keeps the contact part', () {
    final screen = src('lib/features/services/presentation/services_map_screen.dart');
    expect(screen, contains('if (RailDesign.of(context)) {\n      return ServiceDesignCard('));
    expect(screen, contains('footer: selected ? _selectedPart() : null'));
    expect(screen, contains('ServiceContactBar(p: p, s: s, dense: true)'));
  });
}
