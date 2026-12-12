import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../domain/market_brand_index.dart';
import '../domain/market_brand_logos.dart';
import '../domain/market_catalog.dart';
import '../domain/market_models.dart';
import 'market_providers.dart';

/// What the TIR Bazarı search page returns: a brand (and model), or a
/// free text, or [cleared] (everything off).
class MarketSearchPick {
  final String? brand;
  /// The models ticked on the Model page; empty = every model of [brand].
  final List<String> models;
  final String? text;
  final bool cleared;
  const MarketSearchPick({this.brand, this.models = const [], this.text, this.cleared = false});

  /// The first ticked model (or none).
  String? get model => models.isEmpty ? null : models.first;
}

/// Opens the full-screen "Marka" page (owner, 24.10.2026, like the brand
/// list of big car markets). One tap on a brand picks it and goes back
/// (owner, 25.10.2026).
Future<MarketSearchPick?> openMarketSearch(BuildContext context, {required AppStrings s, required MarketFilter filter}) =>
    Navigator.of(context, rootNavigator: true).push<MarketSearchPick>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _BrandPage(s: s, filter: filter),
    ));

/// Only the Model page of [brand] (the filter sheet's "Model" field):
/// the ticked models, an empty list = every model, null = closed with ✕.
Future<List<String>?> openMarketModels(BuildContext context, {required AppStrings s, required MarketFilter filter, required String brand}) =>
    Navigator.of(context, rootNavigator: true).push<List<String>>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _ModelPage(s: s, filter: filter, brand: brand),
    ));

/// What the sale form's Marka page returns for its "Digər" row.
const kMarketBrandOtherPick = '__other__';

/// The sale form's Marka (owner, 12.12.2026: "marka seçimində həm axtarış,
/// həm də marka loqoları olsun … yarımçıq səhifə açılmasın, tam açılsın"):
/// the same full-screen page as the search's Marka — ✕, title, "Marka
/// axtar" (every letter, other spellings too), Populyar with logos, then
/// every brand of [brands] A–Z, and "Digər" last. One tap picks and goes
/// back; ✕ = null (nothing changes).
Future<String?> openMarketBrandChoice(BuildContext context,
        {required AppStrings s, required List<String> brands, String? current}) =>
    Navigator.of(context, rootNavigator: true).push<String>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _BrandChoicePage(s: s, brands: brands, current: current),
    ));

class _BrandChoicePage extends StatefulWidget {
  final AppStrings s;
  final List<String> brands;
  final String? current;
  const _BrandChoicePage({required this.s, required this.brands, this.current});

  @override
  State<_BrandChoicePage> createState() => _BrandChoicePageState();
}

class _BrandChoicePageState extends State<_BrandChoicePage> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final typing = _q.trim().isNotEmpty;
    final popular = typing ? const <String>[] : [for (final b in kMarketPopularBrands) if (widget.brands.contains(b)) b];
    final all = [
      for (final b in widget.brands)
        if (marketBrandMatch(b, _q) case final rank?) (rank, b),
    ]..sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.toLowerCase().compareTo(b.$2.toLowerCase()));
    final current = widget.current?.toLowerCase();
    Widget row(String b, String keyPrefix) => _PickRow(
          key: ValueKey('$keyPrefix-$b'),
          leading: BrandBadge(b),
          name: b,
          count: 0,
          selected: current == b.toLowerCase(),
          onTap: () => Navigator.of(context).pop(b),
        );
    return _PickFrame(
      title: s.t('mk_brand'),
      hint: s.t('mk_pick_brand_search'),
      fieldKey: const ValueKey('mk-form-brand-field'),
      onQuery: (v) => setState(() => _q = v),
      children: [
        if (popular.isNotEmpty) ...[
          _section(s.t('mk_popular')),
          for (final b in popular) row(b, 'mk-form-pop'),
        ],
        if (all.isEmpty)
          Padding(
            key: const ValueKey('mk-form-brand-none'),
            padding: const EdgeInsets.only(top: 24, bottom: 8),
            child: Center(child: Text(s.t('mk_brand_not_found'), style: TextStyle(fontSize: 16, color: AppColors.textSoft))),
          )
        else ...[
          _section(s.t('mk_all_brands')),
          for (final (_, b) in all) row(b, 'mk-form-brand'),
        ],
        // A brand not in the list is typed by hand, as before.
        _PickRow(
          key: const ValueKey('mk-form-brand-other'),
          leading: Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.tileBg, borderRadius: BorderRadius.circular(8)),
            child: Icon(Icons.edit_outlined, color: AppColors.textSoft),
          ),
          name: s.t('mk_other'),
          count: 0,
          selected: false,
          onTap: () => Navigator.of(context).pop(kMarketBrandOtherPick),
        ),
      ],
    );
  }
}

List<String> _catalogueBrands(MarketCategory? c) => c == null
    ? ({for (final x in MarketCategory.values) ...marketBrands(x)}.toList()..sort())
    : marketBrands(c);

/// Square on the left of a brand: its checked logo on a white plate (day
/// and night alike, owner 25.10.2026), otherwise the brand's letters.
class BrandBadge extends StatelessWidget {
  final String brand;
  /// 44 on the "Marka" page; smaller in the computer's brand list.
  final double size;
  const BrandBadge(this.brand, {super.key, this.size = 44});

  @override
  Widget build(BuildContext context) {
    final logo = marketBrandLogoAsset(brand);
    if (logo == null) return _letters();
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size / 11),
      decoration: BoxDecoration(
        color: AppColors.logoPlate,
        borderRadius: BorderRadius.circular(size * 0.18),
        border: Border.all(color: AppColors.tileLine),
      ),
      child: Image.asset(logo, fit: BoxFit.contain, errorBuilder: (_, __, ___) => _lettersText(AppColors.logoPlateText)),
    );
  }

  Widget _lettersText(Color color) {
    final t = brandInitials(brand);
    final k = size / 44;
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(t, style: TextStyle(fontSize: (t.length > 2 ? 12.5 : 15) * k, fontWeight: FontWeight.w900, color: color)),
      ),
    );
  }

  Widget _letters() => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.tileBg,
          borderRadius: BorderRadius.circular(size * 0.18),
          border: Border.all(color: AppColors.tileLine),
        ),
        child: _lettersText(AppColors.tileFg),
      );
}

/// One row: badge, name, (count), selection circle.
class _PickRow extends StatelessWidget {
  final Widget leading;
  final String name;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  const _PickRow({super.key, required this.leading, required this.name, required this.count, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.line.withValues(alpha: 0.6)))),
        child: Row(children: [
          leading,
          const SizedBox(width: 14),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: name, style: TextStyle(fontSize: 17, color: AppColors.text)),
                if (count > 0) TextSpan(text: '  ($count)', style: TextStyle(fontSize: 16, color: AppColors.textSoft)),
              ]),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Icon(selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              color: selected ? AppColors.accent : AppColors.line, size: 26),
        ]),
      ),
    );
  }
}

/// Shared frame: ✕, big title, search field, then the list.
class _PickFrame extends StatelessWidget {
  final String title;
  final String hint;
  final ValueChanged<String> onQuery;
  final List<Widget> children;
  final Key fieldKey;
  /// "Sıfırla" on the right of ✕ (Model page).
  final Widget? action;
  /// "Hazırdır" fixed at the bottom (Model page).
  final Widget? bottom;
  const _PickFrame({
    required this.title,
    required this.hint,
    required this.onQuery,
    required this.children,
    required this.fieldKey,
    this.action,
    this.bottom,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: bottom,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            Row(children: [
              IconButton(
                key: const ValueKey('mk-pick-close'),
                icon: Icon(Icons.close, size: 28, color: AppColors.textSoft),
                onPressed: () => Navigator.of(context).pop(),
              ),
              const Spacer(),
              if (action != null) action!,
            ]),
            const SizedBox(height: 6),
            Text(title, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w600, color: AppColors.text)),
            const SizedBox(height: 16),
            TextField(
              key: fieldKey,
              onChanged: onQuery,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: hint,
                prefixIcon: Icon(Icons.search, color: AppColors.textSoft),
                filled: true,
                fillColor: AppColors.card,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: AppColors.line)),
                enabledBorder:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: AppColors.line)),
              ),
            ),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }
}

Widget _section(String text) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 4),
      child: Text(text, style: TextStyle(fontSize: 15, color: AppColors.textSoft)),
    );

class _BrandPage extends ConsumerStatefulWidget {
  final AppStrings s;
  final MarketFilter filter;
  const _BrandPage({required this.s, required this.filter});

  @override
  ConsumerState<_BrandPage> createState() => _BrandPageState();
}

class _BrandPageState extends ConsumerState<_BrandPage> {
  String _q = '';

  /// One tap on a brand opens its models at once (owner, 25.10.2026);
  /// a brand without models is picked and the page goes back.
  Future<void> _pickBrand(String brand) async {
    final nav = Navigator.of(context);
    final index = ref.read(marketBrandIndexProvider(widget.filter.category)).valueOrNull ?? MarketBrandIndex.empty;
    if (index.models(brand, marketFilterModels(widget.filter.category, brand)).isEmpty) {
      nav.pop(MarketSearchPick(brand: brand));
      return;
    }
    // Marka → Model → "Hazırdır" → back where the flow began (owner's
    // Turbo.az pictures, 30.11.2026); no model ticked = the whole brand.
    final models = await nav.push<List<String>>(MaterialPageRoute(
      builder: (_) => _ModelPage(s: widget.s, filter: widget.filter, brand: brand),
    ));
    if (!mounted || models == null) return; // ✕ on Model: stay on Marka
    nav.pop(MarketSearchPick(brand: brand, models: models));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final f = widget.filter;
    final indexAsync = ref.watch(marketBrandIndexProvider(f.category));
    final index = indexAsync.valueOrNull ?? MarketBrandIndex.empty;
    // Drawn once (owner, 12.12.2026: "1 saniyə içində iki dəfə yüklənir"):
    // until the counts arrive a spinner stands in place of the list — the
    // list without Populyar / counts is never shown and then redrawn.
    final waiting = !indexAsync.hasValue;
    final typing = _q.trim().isNotEmpty;
    // Filtered with every letter typed; other spellings too ("мерседес"
    // finds Mercedes-Benz, "qazel" GAZ, "kogel" Kögel). Names that start
    // with the text come first, then the ones that contain it (A–Z).
    final popular = typing ? const <BrandCount>[] : index.popular();
    final all = [
      for (final b in index.all(_catalogueBrands(f.category)))
        if (marketBrandMatch(b.name, _q) case final rank?) (rank, b),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    final current = f.brand?.toLowerCase();

    Widget row(BrandCount b, String keyPrefix) => _PickRow(
          key: ValueKey('$keyPrefix-${b.name}'),
          leading: BrandBadge(b.name),
          name: b.name,
          count: b.count,
          selected: current == b.name.toLowerCase(),
          onTap: () => _pickBrand(b.name),
        );

    return _PickFrame(
      title: s.t('mk_brand'),
      hint: s.t('mk_pick_brand_search'),
      fieldKey: const ValueKey('mk-pick-brand-field'),
      onQuery: (v) => setState(() => _q = v),
      children: waiting
          ? [
              const Padding(
                key: ValueKey('mk-brand-loading'),
                padding: EdgeInsets.only(top: 48),
                child: Center(child: CircularProgressIndicator()),
              ),
            ]
          : [
        if (f.brand != null || f.model != null || (f.q ?? '').isNotEmpty)
          _PickRow(
            key: const ValueKey('mk-pick-clear'),
            leading: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.tileBg, borderRadius: BorderRadius.circular(8)),
              child: Icon(Icons.apps, color: AppColors.textSoft),
            ),
            name: s.t('mk_all_brands'),
            count: 0,
            selected: false,
            onTap: () => Navigator.of(context).pop(const MarketSearchPick(cleared: true)),
          ),
        if (popular.isNotEmpty) ...[
          _section(s.t('mk_popular')),
          for (final b in popular) row(b, 'mk-pop'),
        ],
        if (all.isEmpty)
          Padding(
            key: const ValueKey('mk-brand-none'),
            padding: const EdgeInsets.only(top: 24),
            child: Center(child: Text(s.t('mk_brand_not_found'), style: TextStyle(fontSize: 16, color: AppColors.textSoft))),
          )
        else ...[
          _section(s.t('mk_all_brands')),
          for (final (_, b) in all) row(b, 'mk-brand'),
        ],
      ],
    );
  }
}

/// Models of the chosen brand (owner's Turbo.az pictures, 30.11.2026):
/// catalogue + models that have ads with their counts, a tick box each —
/// several may be ticked; "Sıfırla" takes every tick off; "Hazırdır" at the
/// bottom always works — with no tick it means every model of the brand.
class _ModelPage extends ConsumerStatefulWidget {
  final AppStrings s;
  final MarketFilter filter;
  final String brand;
  const _ModelPage({required this.s, required this.filter, required this.brand});

  @override
  ConsumerState<_ModelPage> createState() => _ModelPageState();
}

class _ModelPageState extends ConsumerState<_ModelPage> {
  String _q = '';

  /// Ticked models, lower-case name → name as shown.
  late final Map<String, String> _ticked = {
    if (widget.filter.brand != null && canonicalMarketBrand(widget.filter.brand!) == canonicalMarketBrand(widget.brand))
      for (final m in widget.filter.chosenModels) m.toLowerCase(): m,
  };

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final f = widget.filter;
    final index = ref.watch(marketBrandIndexProvider(f.category)).valueOrNull ?? MarketBrandIndex.empty;
    final q = marketSearchKey(_q.trim());
    final models = index
        .models(widget.brand, marketFilterModels(f.category, widget.brand))
        .where((m) => q.isEmpty || marketSearchKey(m.name).contains(q))
        .toList();

    return _PickFrame(
      title: widget.brand,
      hint: s.t('mk_pick_model_search'),
      fieldKey: const ValueKey('mk-pick-model-field'),
      onQuery: (v) => setState(() => _q = v),
      action: TextButton(
        key: const ValueKey('mk-model-reset'),
        onPressed: _ticked.isEmpty ? null : () => setState(_ticked.clear),
        child: Text(s.t('mk_reset'), style: TextStyle(fontSize: 17, color: _ticked.isEmpty ? AppColors.textSoft : AppColors.accent)),
      ),
      bottom: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: FilledButton(
            key: const ValueKey('mk-model-done'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            // Never blocked: no tick = every model of the brand.
            onPressed: () => Navigator.of(context).pop(_ticked.values.toList()),
            child: Text(s.t('mk_done'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500)),
          ),
        ),
      ),
      children: [
        _section(s.t('mk_model')),
        for (final m in models)
          _TickRow(
            key: ValueKey('mk-model-${m.name}'),
            name: m.name,
            count: m.count,
            ticked: _ticked.containsKey(m.name.toLowerCase()),
            onTap: () => setState(() {
              final k = m.name.toLowerCase();
              _ticked.containsKey(k) ? _ticked.remove(k) : _ticked[k] = m.name;
            }),
          ),
        if (models.isEmpty)
          Padding(
            key: const ValueKey('mk-model-none'),
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(s.t('mk_model_not_found'), style: TextStyle(fontSize: 16, color: AppColors.textSoft)),
          ),
      ],
    );
  }
}

/// One model row: name, (count), a square tick box on the right.
class _TickRow extends StatelessWidget {
  final String name;
  final int count;
  final bool ticked;
  final VoidCallback onTap;
  const _TickRow({super.key, required this.name, required this.count, required this.ticked, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.line.withValues(alpha: 0.6)))),
        child: Row(children: [
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: name, style: TextStyle(fontSize: 17, color: AppColors.text)),
                if (count > 0) TextSpan(text: '  ($count)', style: TextStyle(fontSize: 16, color: AppColors.textSoft)),
              ]),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Icon(ticked ? Icons.check_box : Icons.check_box_outline_blank,
              color: ticked ? AppColors.accent : AppColors.line, size: 28),
        ]),
      ),
    );
  }
}
