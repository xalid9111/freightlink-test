// TIR Bazarı sale form step by step (owner's approved design, 30.11.2026:
// "səhifələr basıldıqca digərinə keçsin … baş qarışmadan doldursun"): one
// section a page with "Addım n / 7", Geri · Növbəti; the category is a
// searchable list (Loads icons + the owner's own) and a tap on a row moves on;
// a trailer has no engine fields, a dump body asks its m³; barter / credit
// switches on the price page reach the saved ad (0140).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/core/localization/locale_controller.dart';
import 'package:freightlink/features/auth/presentation/providers/auth_providers.dart';
import 'package:freightlink/features/market/data/market_repository.dart';
import 'package:freightlink/features/market/domain/market_kinds.dart';
import 'package:freightlink/features/market/domain/market_models.dart';
import 'package:freightlink/features/market/presentation/market_card.dart';
import 'package:freightlink/features/market/presentation/market_edit_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _az = AppStrings(Map<String, String>.from(jsonDecode(File('assets/i18n/az.json').readAsStringSync()) as Map));

class _Repo implements MarketRepository {
  _Repo([this.existing]);
  final MarketListing? existing;
  MarketDraft? saved;
  @override
  Future<MarketListing?> byId(String id) async => existing;
  @override
  Future<MarketListing> save(MarketDraft d, {String? id, required bool publish, MarketStatus? current}) async {
    saved = d;
    return MarketListing.fromJson({...d.toJson(), 'id': id ?? 'n1', 'owner_id': 'u1', 'status': 'draft', 'created_at': '2026-11-30T10:00:00Z'});
  }
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Widget _app(_Repo repo, {String? id}) => ProviderScope(
      overrides: [
        stringsProvider.overrideWithValue(_az),
        currentUserProvider.overrideWithValue(null),
        marketRepositoryProvider.overrideWithValue(repo),
      ],
      child: MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => MarketEditScreen(listingId: id))),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

String _step(int n) => _az.t('mk_step').replaceAll('{n}', '$n').replaceAll('{total}', '7');

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('a new ad: the category list asks first, a row moves on, Geri comes back', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 1400));
    await t.pumpWidget(_app(_Repo()));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(find.text(_step(1)), findsOneWidget);

    // Next without a category: says so and stays.
    await t.tap(find.byKey(const ValueKey('mk-step-next')));
    await t.pump();
    expect(find.text(_az.t('mk_err_kind')), findsOneWidget);
    expect(find.text(_step(1)), findsOneWidget);

    // Every group and the owner's rows are there; the search narrows them.
    expect(find.text(_az.t('mk_grp_trucks')), findsOneWidget);
    expect(find.byKey(const ValueKey('mk-kind-tractor')), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('mk-kind-search')), 'samos');
    await t.pump();
    expect(find.byKey(const ValueKey('mk-kind-dump')), findsOneWidget);
    expect(find.byKey(const ValueKey('mk-kind-trailer_dump')), findsOneWidget);
    expect(find.byKey(const ValueKey('mk-kind-tent')), findsNothing);

    // A tap on a row picks it and opens the next page.
    await t.tap(find.byKey(const ValueKey('mk-kind-trailer_dump')));
    await t.pumpAndSettle();
    expect(find.text(_step(2)), findsOneWidget);
    // The old body-type chips are gone (the list replaces them).
    expect(find.byKey(const ValueKey('mk-body-tent')), findsNothing);

    // Geri: back to the category with the choice kept.
    await t.tap(find.byKey(const ValueKey('mk-step-back')));
    await t.pumpAndSettle();
    expect(find.text(_step(1)), findsOneWidget);
    expect(find.text(_az.t('mk_kind_trailer_dump')), findsOneWidget);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('a dump trailer: no engine fields, m³ and new / used; barter + credit are saved', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 1400));
    final repo = _Repo(MarketListing.fromJson({
      'id': 'a1', 'owner_id': 'u1', 'status': 'active', 'category': 'semitrailer', 'body_type': 'dump',
      'brand': 'Krone', 'model': 'TU', 'year': 2018, 'price': 18000, 'currency': 'EUR', 'city': 'Bakı',
      'photos': ['a.jpg'], 'created_at': '2026-11-30T10:00:00Z',
    }));
    await t.pumpWidget(_app(repo, id: 'a1'));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(find.text(_az.t('mk_kind_trailer_dump')), findsOneWidget);

    await t.tap(find.byKey(const ValueKey('mk-step-next')));
    await t.pumpAndSettle();
    expect(find.text(_step(2)), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('mk-step-next')));
    await t.pumpAndSettle();
    expect(find.text(_step(3)), findsOneWidget);

    // Technical data of a trailer: no mileage / engine / power / fuel / gearbox.
    for (final k in ['mk_mileage', 'mk_engine', 'mk_power', 'mk_fuel_short', 'mk_gearbox']) {
      expect(find.text(_az.t(k)), findsNothing, reason: k);
    }
    expect(find.text(_az.t('mk_item_cond')), findsOneWidget);
    expect(find.text(_az.t('mk_volume')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('mk-vol-30')));
    await t.pump();

    await t.tap(find.byKey(const ValueKey('mk-step-next')));
    await t.pumpAndSettle();
    expect(find.text(_step(4)), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('mk-barter')));
    await t.tap(find.byKey(const ValueKey('mk-credit')));
    await t.pump();

    await t.tap(find.byKey(const ValueKey('mk-save-draft')));
    await t.pumpAndSettle();
    final d = repo.saved!;
    expect(d.barter, isTrue);
    expect(d.credit, isTrue);
    expect(d.bodyVolumeM3, 30);
    final j = d.toJson();
    expect(j['body_volume_m3'], 30);
    expect(j['fuel'], isNull);
    await t.binding.setSurfaceSize(null);
  });

  test('every ad stands on a row (or its category name); rows map to category + body', () {
    expect(marketKindOf(MarketCategory.truck, 'tent')!.code, 'tent');
    expect(marketKindOf(MarketCategory.semitrailer, 'ref')!.code, 'trailer_ref');
    expect(marketKindOf(MarketCategory.trailer, null)!.code, 'trailer_other');
    expect(marketKindOf(MarketCategory.construction, 'concrete_mixer')!.code, 'construction');
    expect(marketKindOf(MarketCategory.mediumTruck, 'tent'), isNull); // shown by its category name
    for (final k in kMarketKinds) {
      expect(marketKindOf(k.category, k.bodyType)!.code, k.code, reason: k.code);
      expect(_az.t(k.labelKey), isNot(k.labelKey), reason: k.labelKey);
      final a = k.iconAsset(night: true);
      if (a != null) {
        expect(File(a).existsSync(), isTrue, reason: a);
        expect(File(k.iconAsset(night: false)!).existsSync(), isTrue, reason: a);
      }
    }
    // Only a dump body keeps its m³.
    expect(MarketDraft(category: MarketCategory.truck, bodyType: 'tent', bodyVolumeM3: 30).toJson()['body_volume_m3'], isNull);
    expect(MarketDraft(category: MarketCategory.truck, bodyType: 'dump', bodyVolumeM3: 30).toJson()['body_volume_m3'], 30);
    expect(MarketDraft(category: MarketCategory.truck, bodyType: 'dump', bodyVolumeM3: 999).toJson()['body_volume_m3'], isNull);
  });

  testWidgets('the card shows the barter and credit marks only when on', (t) async {
    MarketListing l(bool b, bool c) => MarketListing.fromJson({
          'id': 'x', 'owner_id': 'o', 'status': 'active', 'barter': b, 'credit': c, 'created_at': '2026-11-30T10:00:00Z',
        });
    await t.pumpWidget(MaterialApp(home: Column(children: [MarketDealBadges(l(true, true)), MarketDealBadges(l(false, false))])));
    expect(find.byKey(const ValueKey('mk-badge-barter')), findsOneWidget);
    expect(find.byKey(const ValueKey('mk-badge-credit')), findsOneWidget);
    expect(marketCardDetails(MarketListing.fromJson({
      'id': 'x', 'owner_id': 'o', 'year': 2018, 'body_volume_m3': 30, 'created_at': '2026-11-30T10:00:00Z',
    })), '2018, 30 m³');
  });
}
