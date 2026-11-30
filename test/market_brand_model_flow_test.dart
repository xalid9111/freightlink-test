// TIR Bazarı Marka → Model (owner's Turbo.az pictures, 30.11.2026: "keçid
// ardıcıl olsun … hazırdır basdıqdan sonra mövcud səhifəyə geri dönsün …
// marka seçib model qeyd etmədən hazırdır seçilə bilsin"): from the filter
// sheet's Marka field the Marka page opens, a brand opens its Model page
// (tick boxes, several allowed, Sıfırla), "Hazırdır" always works and comes
// back to the filter sheet with the choice; the search asks for every
// ticked model.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/features/market/domain/market_brand_index.dart';
import 'package:freightlink/features/market/domain/market_models.dart';
import 'package:freightlink/features/market/presentation/market_home_screen.dart' show MarketFilterSheet;
import 'package:freightlink/features/market/presentation/market_providers.dart';

const _s = AppStrings({});

final _index = MarketBrandIndex.fromRows([
  for (var i = 0; i < 5; i++) {'brand': 'Volvo', 'model': 'FH'},
  for (var i = 0; i < 3; i++) {'brand': 'Volvo', 'model': 'FM'},
  {'brand': 'DAF', 'model': 'XF'},
]);

/// What the filter sheet gave back when it closed.
class _Result {
  MarketFilter? filter;
}

Future<_Result> _open(WidgetTester t) async {
  final r = _Result();
  await t.pumpWidget(ProviderScope(
    overrides: [marketBrandIndexProvider.overrideWith((ref, c) async => _index)],
    child: MaterialApp(
      home: Builder(
        builder: (ctx) => Scaffold(
          body: TextButton(
            onPressed: () async {
              r.filter = await showModalBottomSheet<MarketFilter>(
                context: ctx,
                isScrollControlled: true,
                builder: (_) => const SizedBox(height: 700, child: MarketFilterSheet(filter: MarketFilter(), s: _s)),
              );
            },
            child: const Text('filters'),
          ),
        ),
      ),
    ),
  ));
  await t.tap(find.text('filters'));
  await t.pumpAndSettle();
  return r;
}

String _field(WidgetTester t, String key) => t
    .widgetList<Text>(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(Text)))
    .map((w) => w.data ?? '')
    .join('|');

Future<void> _apply(WidgetTester t) async {
  await t.tap(find.byKey(const ValueKey('mk-filter-show')));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('Marka → Model (two ticked) → Hazırdır → back in the filters → applied', (t) async {
    await t.binding.setSurfaceSize(const Size(400, 900));
    final r = await _open(t);
    await t.tap(find.byKey(const ValueKey('mk-filter-brand')));
    await t.pumpAndSettle();
    // The Marka page: the brand opens its Model page at once.
    await t.tap(find.byKey(const ValueKey('mk-pop-Volvo')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('mk-model-done')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('mk-model-FH')));
    await t.tap(find.byKey(const ValueKey('mk-model-FM')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('mk-model-done')));
    await t.pumpAndSettle();
    // Back in the filter sheet (not on the Marka page) with the choice.
    expect(find.byKey(const ValueKey('mk-filter-brand')), findsOneWidget);
    expect(_field(t, 'mk-filter-brand'), contains('Volvo'));
    expect(_field(t, 'mk-filter-model'), contains('FH, FM'));
    // Apply: the sheet returns brand + both models.
    await _apply(t);
    expect(r.filter?.brand, 'Volvo');
    expect(r.filter?.chosenModels, ['FH', 'FM']);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('Hazırdır with no model ticked = the whole brand', (t) async {
    await t.binding.setSurfaceSize(const Size(400, 900));
    await _open(t);
    await t.tap(find.byKey(const ValueKey('mk-filter-brand')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('mk-pop-Volvo')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('mk-model-done')));
    await t.pumpAndSettle();
    expect(_field(t, 'mk-filter-brand'), contains('Volvo'));
    expect(_field(t, 'mk-filter-model'), contains('mk_all_models'));
    // Model field again: the ticks come back; Sıfırla takes them off.
    await t.tap(find.byKey(const ValueKey('mk-filter-model')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('mk-model-FM')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('mk-model-reset')));
    await t.pump();
    expect(find.byIcon(Icons.check_box), findsNothing);
    await t.tap(find.byKey(const ValueKey('mk-model-FH')));
    await t.tap(find.byKey(const ValueKey('mk-model-done')));
    await t.pumpAndSettle();
    expect(_field(t, 'mk-filter-model'), contains('FH'));
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('"Elanları göstər" stays fixed at the bottom while the filters scroll; a brand alone is enough', (t) async {
    await t.binding.setSurfaceSize(const Size(400, 900));
    final r = await _open(t);
    final button = find.byKey(const ValueKey('mk-filter-show'));
    final before = t.getRect(button);
    // Scroll the choices far down: the button does not move.
    await t.drag(find.byType(SingleChildScrollView).last, const Offset(0, -600));
    await t.pumpAndSettle();
    expect(t.getRect(button), before);
    expect(find.byKey(const ValueKey('mk-filter-reset')), findsOneWidget);
    // Only a brand, no price: the ads show at once.
    await t.drag(find.byType(SingleChildScrollView).last, const Offset(0, 600));
    await t.pumpAndSettle();
    await t.tap(find.text('Volvo').first);
    await t.pump();
    await t.tap(button);
    await t.pumpAndSettle();
    expect(r.filter?.brand, 'Volvo');
    expect(r.filter?.minPrice, isNull);
    expect(r.filter?.maxPrice, isNull);
    await t.binding.setSurfaceSize(null);
  });

  test('the search asks for every ticked model (any spelling); one model as before', () {
    final two = const MarketFilter(brand: 'Volvo').copyWith(models: () => ['FH', 'FM']);
    expect(two.model, 'FH');
    expect(two.chosenModels, ['FH', 'FM']);
    final p = two.toParams();
    expect(p['p_model'], isNull);
    expect(p['p_models'], containsAll(['FH', 'FM']));
    final one = const MarketFilter(brand: 'Volvo').copyWith(models: () => ['FH']);
    expect(one.models, isEmpty);
    expect(one.toParams()['p_model'], 'FH');
    final none = const MarketFilter(brand: 'Volvo').copyWith(models: () => const []);
    expect(none.model, isNull);
    expect(none.toParams().containsKey('p_models'), isFalse);
    // Setting a single model (older paths) drops the list.
    expect(two.copyWith(model: () => 'FM').models, isEmpty);
    expect(two == const MarketFilter(brand: 'Volvo', model: 'FH'), isFalse);
  });
}
