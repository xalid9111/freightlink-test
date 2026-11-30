// TIR Bazarı "Kateqoriya" list of the sale form (owner's approved design,
// 30.11.2026): one searchable list in three groups, each row = an icon left
// of its name — the Loads section's own truck icons, the owner's own icons
// for Dartıcı (kabin) and the trailers. A row is only a way to pick; what is
// stored stays the ad's category + body type (0064), so every older ad and
// the search / filter keep working.
import 'market_models.dart';

enum MarketKindGroup { trucks, trailers, other }

class MarketKind {
  /// Stable code (tests, keys).
  final String code;
  final MarketKindGroup group;
  final MarketCategory category;

  /// [kMarketBodyTypes] code or null.
  final String? bodyType;

  /// Text key of the row's name.
  final String labelKey;

  /// Icon asset without the "_night" ending; null = no icon.
  final String? icon;

  const MarketKind(this.code, this.group, this.category, this.bodyType, this.labelKey, this.icon);

  String? iconAsset({required bool night}) => icon == null ? null : '$icon${night ? '_night' : ''}.png';

  /// A dump body: the form asks its volume in cubic metres.
  bool get hasVolume => bodyType == 'dump';
}

const _cargo = 'assets/images/cargo/type_';
const _own = 'assets/images/market/kind_';

/// In the owner's order: trucks (Dartıcı first, then the Loads order),
/// trailers, other.
const kMarketKinds = <MarketKind>[
  MarketKind('tractor', MarketKindGroup.trucks, MarketCategory.truck, 'tractor_unit', 'mk_kind_tractor', '${_own}tractor'),
  MarketKind('tent', MarketKindGroup.trucks, MarketCategory.truck, 'tent', 'mk_body_tent', '${_cargo}tent'),
  MarketKind('ref', MarketKindGroup.trucks, MarketCategory.truck, 'ref', 'mk_body_ref', '${_cargo}ref'),
  MarketKind('container', MarketKindGroup.trucks, MarketCategory.truck, 'container', 'mk_body_container', '${_cargo}container'),
  MarketKind('dump', MarketKindGroup.trucks, MarketCategory.truck, 'dump', 'mk_body_dump', '${_cargo}dump'),
  MarketKind('open', MarketKindGroup.trucks, MarketCategory.truck, 'open', 'mk_body_open', '${_cargo}open'),
  MarketKind('tanker', MarketKindGroup.trucks, MarketCategory.truck, 'tanker', 'mk_body_tanker', '${_cargo}tanker'),
  MarketKind('gazelle', MarketKindGroup.trucks, MarketCategory.lightTruck, null, 'mk_kind_gazelle', '${_cargo}gazelle'),
  MarketKind('manipulator', MarketKindGroup.trucks, MarketCategory.truck, 'manipulator', 'mk_body_manipulator', '${_cargo}manipulator'),
  MarketKind('tow_truck', MarketKindGroup.trucks, MarketCategory.mediumTruck, 'tow_truck', 'mk_body_tow_truck', '${_cargo}tow_truck'),
  MarketKind('van', MarketKindGroup.trucks, MarketCategory.lightTruck, 'van', 'mk_body_van', '${_cargo}van'),
  MarketKind('lowbed', MarketKindGroup.trucks, MarketCategory.truck, 'lowbed', 'mk_body_lowbed', '${_cargo}lowbed'),
  MarketKind('car_carrier', MarketKindGroup.trucks, MarketCategory.truck, 'car_carrier', 'mk_body_car_carrier', '${_cargo}car_carrier'),
  MarketKind('trailer_ref', MarketKindGroup.trailers, MarketCategory.semitrailer, 'ref', 'mk_kind_trailer_ref', '${_own}trailer_ref'),
  MarketKind('trailer_tent', MarketKindGroup.trailers, MarketCategory.semitrailer, 'tent', 'mk_kind_trailer_tent', '${_own}trailer_tent'),
  MarketKind('trailer_dump', MarketKindGroup.trailers, MarketCategory.semitrailer, 'dump', 'mk_kind_trailer_dump', '${_own}trailer_dump'),
  MarketKind('trailer_other', MarketKindGroup.trailers, MarketCategory.trailer, null, 'mk_kind_trailer_other', null),
  MarketKind('construction', MarketKindGroup.other, MarketCategory.construction, null, 'mk_cat_construction', null),
  MarketKind('other', MarketKindGroup.other, MarketCategory.other, null, 'mk_cat_other', null),
];

String marketKindGroupKey(MarketKindGroup g) => switch (g) {
      MarketKindGroup.trucks => 'mk_grp_trucks',
      MarketKindGroup.trailers => 'mk_grp_trailers',
      MarketKindGroup.other => 'mk_grp_other',
    };

/// The row an ad stands on: its category + body type, else the row of its
/// category without a body type (an older ad / a body type not in the list),
/// else null (the form then shows the category's own name).
MarketKind? marketKindOf(MarketCategory category, String? bodyType) {
  for (final k in kMarketKinds) {
    if (k.category == category && k.bodyType == bodyType) return k;
  }
  for (final k in kMarketKinds) {
    if (k.category == category && k.bodyType == null) return k;
  }
  return null;
}

/// Rows whose name contains [query] (any case, Azerbaijani / Turkish i's
/// folded); an empty query = every row.
List<MarketKind> marketKindsMatching(String query, String Function(String key) label) {
  String fold(String v) => v
      .toLowerCase()
      .replaceAll('ı', 'i')
      .replaceAll('İ'.toLowerCase(), 'i')
      .replaceAll('ə', 'e')
      .replaceAll('ş', 's')
      .replaceAll('ç', 'c')
      .replaceAll('ğ', 'g')
      .replaceAll('ö', 'o')
      .replaceAll('ü', 'u')
      .trim();
  final q = fold(query);
  if (q.isEmpty) return kMarketKinds;
  return [for (final k in kMarketKinds) if (fold(label(k.labelKey)).contains(q)) k];
}

/// Dump body volumes offered (m³).
const kMarketBodyVolumes = [10, 12, 14, 16, 18, 20, 22, 25, 28, 30, 35, 40];

int? marketBodyVolume(Object? v) {
  final n = v is num ? v.toInt() : int.tryParse('${v ?? ''}');
  return n != null && n >= 1 && n <= 100 ? n : null;
}
