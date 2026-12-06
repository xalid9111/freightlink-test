// TIR Bazarı — "Buraxılış ili" and "Şəhər" are picked, never typed (owner,
// 06.12.2026): the year from a turning wheel (filter: "Hamısı" + the years;
// sale form: the years), the city from the same city list as the sale form.
// The fields keep the look of the fields they replace.
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/city_picker.dart';
import '../domain/market_models.dart';

/// The wheel's answer: null = closed without a choice; year null = "Hamısı".
typedef MarketYearPick = ({int? year});

/// A min year after the max one: the two change places (never an empty search).
(int?, int?) marketYearRange(int? from, int? to) =>
    from != null && to != null && from > to ? (to, from) : (from, to);

/// The turning wheel: [allowAll] puts "Hamısı" first (filters); the sale
/// form has only the years. Opens on [initial] (else "Hamısı" / this year).
Future<MarketYearPick?> showMarketYearWheel(BuildContext context, AppStrings s,
    {required String title, int? initial, bool allowAll = true, DateTime? now}) {
  final years = marketYears(now);
  final items = <int?>[if (allowAll) null, ...years];
  final thisYear = (now ?? DateTime.now()).year;
  var index = items.indexOf(initial ?? (allowAll ? null : thisYear));
  if (index < 0) index = 0;
  return showModalBottomSheet<MarketYearPick>(
    context: context,
    useSafeArea: true,
    builder: (ctx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.text)),
          SizedBox(
            height: 216,
            child: CupertinoPicker(
              key: const ValueKey('mk-year-wheel'),
              scrollController: FixedExtentScrollController(initialItem: index),
              itemExtent: 40,
              onSelectedItemChanged: (i) => index = i,
              children: [
                for (final y in items)
                  Center(
                    child: Text(y == null ? s.t('svc_all') : '$y',
                        style: TextStyle(fontSize: 20, color: AppColors.text)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            key: const ValueKey('mk-year-done'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.accentFill,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(50),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: () => Navigator.pop(ctx, (year: items[index])),
            child: Text(s.t('mk_done'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
          ),
        ]),
      ),
    ),
  );
}

/// A closed field that looks like the text field it replaces; a tap opens
/// the year wheel.
class MarketYearField extends StatelessWidget {
  final AppStrings s;
  final String label;
  final int? value;
  final ValueChanged<int?> onChanged;
  final bool allowAll;
  final InputDecoration decoration;
  const MarketYearField(
      {super.key,
      required this.s,
      required this.label,
      required this.value,
      required this.onChanged,
      required this.decoration,
      this.allowAll = true});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final pick = await showMarketYearWheel(context, s, title: label, initial: value, allowAll: allowAll);
        if (pick != null) onChanged(pick.year);
      },
      child: InputDecorator(
        decoration: decoration,
        isEmpty: value == null,
        child: Text(value == null ? '' : '$value', maxLines: 1, style: TextStyle(color: AppColors.text)),
      ),
    );
  }
}

/// "Şəhər" in the filters: the sale form's city list; ✕ takes it off.
/// [city] is the stored name (catalogue cities in English).
class MarketCityField extends StatelessWidget {
  final AppStrings s;
  final String? city;
  final ValueChanged<String?> onChanged;
  final InputDecoration decoration;
  const MarketCityField(
      {super.key, required this.s, required this.city, required this.onChanged, required this.decoration});

  @override
  Widget build(BuildContext context) {
    // The app's language (MaterialApp follows the chosen one).
    final lang = Localizations.maybeLocaleOf(context)?.languageCode ?? 'az';
    final has = (city ?? '').isNotEmpty;
    final place = has ? PickedPlace.fromStored(city!, '') : null;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final p = await showModalBottomSheet<PickedPlace>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          builder: (_) => CityPickerSheet(languageCode: lang, strings: s, title: s.t('mk_city')),
        );
        if (p != null) onChanged(p.city);
      },
      child: InputDecorator(
        decoration: decoration.copyWith(
          suffixIcon: has
              ? IconButton(
                  key: const ValueKey('mk-city-clear'),
                  tooltip: s.t('mk_reset'),
                  icon: Icon(Icons.close, size: 20, color: AppColors.textSoft),
                  onPressed: () => onChanged(null),
                )
              : null,
        ),
        isEmpty: !has,
        child: Text(
          place == null ? '' : [place.flag, place.cityLabel(lang)].where((e) => e.isNotEmpty).join(' '),
          key: const ValueKey('mk-city-value'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: AppColors.text),
        ),
      ),
    );
  }
}
