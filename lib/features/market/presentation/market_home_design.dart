import 'package:flutter/material.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/design_face.dart';
import '../../cargo/presentation/widgets/cargo_picture.dart' show HeaderCircle, HeaderProfileCircle;
import '../../favorites/favorites.dart' show openFavorites, FavTab;
import '../../notices/notices.dart' show NoticeBell;
import '../domain/market_models.dart';

// TIR Bazarı on the phone's design (owner's picture, 14.12.2026): no
// banner and no big "Elan yerləşdir" — the header (🚚 Tır Bazarı, 🔔, ❤️,
// profile picture on a thin orange line), the quick filters Premium ·
// Sifarişlə · Kredit, the search, "Bütün elanlar n" + "Elanlarım ›", the
// ads two in a row right of the rail and the orange "+" bottom right.

/// The page's ground under the ads (night black as on Yüklər).
Color marketDesignGround() => AppColors.isDay ? AppColors.background : Colors.black;

/// The band behind the header, the quick filters and the search.
BoxDecoration marketDesignBand() => BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: AppColors.isDay
            ? const [AppColors.designDayLight, AppColors.designDayDark]
            : const [AppColors.designCardNightTop, AppColors.designCardNightBottom],
      ),
    );

class MarketDesignHeader extends StatelessWidget {
  final AppStrings s;
  const MarketDesignHeader({super.key, required this.s});

  static const double height = 58;

  @override
  Widget build(BuildContext context) {
    // "TIR Bazarı": the first word in the text colour, the rest orange.
    final title = s.t('nav_market').trim();
    final cut = title.indexOf(' ');
    final first = cut < 0 ? title : title.substring(0, cut);
    final rest = cut < 0 ? '' : title.substring(cut);
    return SizedBox(
      key: const ValueKey('mk-design-header'),
      height: height,
      child: Stack(children: [
        Positioned(
          left: 0,
          right: 0,
          top: 8 + HeaderCircle.defaultSize / 2 - 0.75,
          height: 1.5,
          child: ColoredBox(color: AppColors.designAccent),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 16, 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(children: [
                  Icon(Icons.local_shipping, color: AppColors.designAccent, size: 24),
                  const SizedBox(width: 6),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text.rich(
                        TextSpan(children: [
                          TextSpan(text: first, style: TextStyle(color: AppColors.text)),
                          TextSpan(text: rest, style: TextStyle(color: AppColors.designAccent)),
                        ]),
                        key: const ValueKey('mk-design-title'),
                        maxLines: 1,
                        style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
            const SizedBox(width: 8),
            NoticeBell(
              strings: s,
              size: 21,
              frame: (icon, onTap, tip) => HeaderCircle(key: const ValueKey('notice-bell'), tooltip: tip, onTap: onTap, child: icon),
            ),
            const SizedBox(width: 10),
            HeaderCircle(
              key: const ValueKey('mk-favorites'),
              tooltip: s.t('mk_favorites'),
              onTap: () => openFavorites(context, FavTab.market),
              child: Icon(Icons.favorite_border, size: 21, color: AppColors.accent),
            ),
            const SizedBox(width: 10),
            HeaderProfileCircle(strings: s),
          ]),
        ),
      ]),
    );
  }
}

/// Premium · Sifarişlə · Kredit: each turns its filter on / off (the chosen
/// one orange). Premium and Kredit stay grey until SQL 0154 is run.
class MarketQuickFilters extends StatelessWidget {
  final AppStrings s;
  final MarketFilter filter;
  final bool flagsReady;
  final ValueChanged<MarketFilter> onChanged;
  const MarketQuickFilters({super.key, required this.s, required this.filter, required this.flagsReady, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    Widget pill(String key, String label, bool on, bool enabled, MarketFilter Function() next) => Expanded(
          child: Opacity(
            opacity: enabled ? 1 : 0.45,
            child: Semantics(
              button: true,
              selected: on,
              enabled: enabled,
              child: GestureDetector(
                key: ValueKey(key),
                behavior: HitTestBehavior.opaque,
                onTap: enabled ? () => onChanged(next()) : null,
                child: SizedBox(
                  height: 36,
                  child: DesignFace(
                    on: on,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(label,
                              maxLines: 1,
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: on ? FontWeight.w500 : FontWeight.w400,
                                  color: on ? Colors.white : AppColors.textSoft)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
    final onOrder = filter.availability == 'on_order';
    return Row(children: [
      pill('mk-quick-premium', s.t('mk_promo_premium'), filter.premiumOnly, flagsReady,
          () => filter.copyWith(premiumOnly: !filter.premiumOnly)),
      const SizedBox(width: 12),
      pill('mk-quick-order', s.t('mk_avail_on_order'), onOrder, true,
          () => filter.copyWith(availability: () => onOrder ? null : 'on_order')),
      const SizedBox(width: 12),
      pill('mk-quick-credit', s.t('mk_quick_credit'), filter.credit, flagsReady, () => filter.copyWith(credit: !filter.credit)),
    ]);
  }
}

/// The search line: the field (opens the Marka page) and the filter icon.
class MarketDesignSearch extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final bool highlighted;
  final VoidCallback onOpen;
  final VoidCallback? onClear;
  final VoidCallback onFilters;
  final String filtersTooltip;
  const MarketDesignSearch({
    super.key,
    required this.controller,
    required this.hint,
    required this.highlighted,
    required this.onOpen,
    required this.onClear,
    required this.onFilters,
    required this.filtersTooltip,
  });

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Expanded(
        child: Container(
          height: 50,
          decoration: DesignBox.decoration(radius: 16),
          child: TextField(
            key: const ValueKey('mk-search-box'),
            controller: controller,
            readOnly: true,
            canRequestFocus: false,
            showCursor: false,
            enableInteractiveSelection: false,
            onTap: onOpen,
            decoration: InputDecoration(
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              hintText: hint,
              prefixIcon: Icon(Icons.search, color: AppColors.textSoft),
              suffixIcon: onClear == null
                  ? null
                  : IconButton(
                      key: const ValueKey('mk-search-clear'), icon: Icon(Icons.close, color: AppColors.textSoft), onPressed: onClear),
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),
      ),
      const SizedBox(width: 4),
      IconButton(
        key: const ValueKey('mk-search-filters'),
        tooltip: filtersTooltip,
        onPressed: onFilters,
        icon: Icon(Icons.tune, size: 28, color: highlighted ? AppColors.designAccent : AppColors.textSoft),
      ),
    ]);
  }
}

/// "Bütün elanlar 167540" and the orange "Elanlarım ›".
class MarketAllAdsRow extends StatelessWidget {
  final AppStrings s;
  final int? count;
  final VoidCallback onMine;
  const MarketAllAdsRow({super.key, required this.s, required this.count, required this.onMine});

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Expanded(
        child: Text.rich(
          TextSpan(children: [
            TextSpan(text: s.t('mk_all_ads')),
            if (count != null) TextSpan(text: '  $count', style: TextStyle(color: AppColors.textSoft)),
          ]),
          key: const ValueKey('mk-all-ads'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 17, color: AppColors.textSoft),
        ),
      ),
      const SizedBox(width: 8),
      GestureDetector(
        key: const ValueKey('mk-my-ads'),
        behavior: HitTestBehavior.opaque,
        onTap: onMine,
        child: SizedBox(
          height: 36,
          child: DesignFace(
            on: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 130),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(s.t('mk_my_ads_short'),
                        maxLines: 1, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: Colors.white)),
                  ),
                ),
                const Icon(Icons.chevron_right, size: 20, color: Colors.white),
              ]),
            ),
          ),
        ),
      ),
    ]);
  }
}

/// The orange "+" at the bottom right: a new sale ad.
class MarketAddRound extends StatelessWidget {
  final String tooltip;
  final VoidCallback onTap;
  const MarketAddRound({super.key, required this.tooltip, required this.onTap});

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Semantics(
          button: true,
          label: tooltip,
          child: GestureDetector(
            key: const ValueKey('mk-new-ad'),
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: const DesignPlusCircle(size: 60),
          ),
        ),
      );
}
