// The sale form's Marka (owner, 12.12.2026: "marka seçimində həm axtarış,
// həm də marka loqoları olsun … yarımçıq səhifə açılmasın, tam açılsın"):
// a full page with "Marka axtar", Populyar + every brand with its logo, and
// "Digər"; one tap picks and goes back, ✕ changes nothing.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/features/market/domain/market_catalog.dart';
import 'package:freightlink/features/market/domain/market_models.dart';
import 'package:freightlink/features/market/presentation/market_brand_picker.dart';

const _s = AppStrings({});

class _Got {
  String? value;
  bool done = false;
}

Future<_Got> _open(WidgetTester t, {String? current}) async {
  final got = _Got();
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    home: Builder(
      builder: (ctx) => Scaffold(
        body: TextButton(
          onPressed: () async {
            got.value = await openMarketBrandChoice(ctx, s: _s, brands: marketBrands(MarketCategory.truck), current: current);
            got.done = true;
          },
          child: const Text('open'),
        ),
      ),
    ),
  ));
  await t.tap(find.text('open'));
  await t.pumpAndSettle();
  return got;
}

void main() {
  test('the catalogue has TIR brands with logos to show', () {
    expect(marketBrands(MarketCategory.truck), isNotEmpty);
  });

  testWidgets('a full page (not a menu): search field, Populyar with logos, Digər', (t) async {
    await _open(t);
    expect(find.byKey(const ValueKey('mk-form-brand-field')), findsOneWidget);
    expect(find.byType(DropdownMenuItem<String>), findsNothing);
    expect(find.byType(BrandBadge), findsWidgets);
    // The page fills the screen.
    expect(t.getSize(find.byType(Scaffold).last).height, 844);
  });

  testWidgets('typing filters at once; a tap picks and goes back', (t) async {
    final got = await _open(t);
    await t.enterText(find.byKey(const ValueKey('mk-form-brand-field')), 'scan');
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('mk-form-brand-Scania')), findsOneWidget);
    expect(find.byKey(const ValueKey('mk-form-brand-Volvo')), findsNothing);
    await t.tap(find.byKey(const ValueKey('mk-form-brand-Scania')));
    await t.pumpAndSettle();
    expect(got.done, isTrue);
    expect(got.value, 'Scania');
  });

  testWidgets('Digər returns the "other" pick (typed by hand); ✕ returns nothing', (t) async {
    var got = await _open(t);
    // A brand not in the list: nothing found, "Digər" stays right there.
    await t.enterText(find.byKey(const ValueKey('mk-form-brand-field')), 'qwxyz');
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('mk-form-brand-none')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('mk-form-brand-other')));
    await t.pumpAndSettle();
    expect(got.value, kMarketBrandOtherPick);

    got = await _open(t);
    await t.tap(find.byKey(const ValueKey('mk-pick-close')));
    await t.pumpAndSettle();
    expect(got.done, isTrue);
    expect(got.value, isNull);
  });

  test('the sale form opens this page for Marka (no dropdown menu any more)', () {
    final form = File('lib/features/market/presentation/market_edit_screen.dart').readAsStringSync();
    expect(form, contains('final v = await openMarketBrandChoice(context,'));
    expect(form, contains("key: const ValueKey('mk-form-brand')"));
    expect(form, isNot(contains("label: s.t('mk_brand'),\n                                value: brands.contains(_d.brand) ? _d.brand : null,\n                                items:")));
  });
}
