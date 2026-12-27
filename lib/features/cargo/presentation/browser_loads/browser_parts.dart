// What the browser-scrolled pages share: the colours of the chosen look and the
// ad cards of the parks, services and shops.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/light_image.dart';
import '../../../../core/widgets/tirlink_wordmark.dart';
import '../../../covers/profile_covers.dart' show defaultServiceCover;
import '../../../promo/promo_cross.dart' show placeCrossProvider, watchPlaceAd;
import 'browser_loads_html.dart';
import 'browser_view_stub.dart' if (dart.library.js_interop) 'browser_view_web.dart';

/// "#RRGGBBAA".
String cssColor(Color c, [double? alpha]) {
  String two(double v) => (v * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
  return '#${two(c.r)}${two(c.g)}${two(c.b)}${two(alpha ?? c.a)}';
}

/// The text size and the colours of the chosen look, for every such page.
Map<String, String> browserColorVars(BuildContext context) {
  final day = AppColors.isDay;
  return {
    '--ts': '${MediaQuery.textScalerOf(context).scale(100) / 100}',
    '--bg': cssColor(AppColors.background),
    '--bg0': cssColor(AppColors.background, 0),
    '--bg95': cssColor(AppColors.background, 0.95),
    '--bg80': cssColor(AppColors.background, 0.8),
    '--hero': cssColor(AppColors.hero),
    '--card': cssColor(AppColors.card),
    '--card92': cssColor(AppColors.card, 0.92),
    '--alt': cssColor(AppColors.cardAlt),
    '--ln': cssColor(AppColors.line),
    '--tl': cssColor(AppColors.tileLine),
    '--tx': cssColor(AppColors.text),
    '--base': cssColor(TirLinkWordmark.baseColor),
    '--soft': cssColor(AppColors.textSoft),
    '--ac': cssColor(AppColors.accent),
    '--ac20': cssColor(AppColors.accent, 0.2),
    '--ac32': cssColor(AppColors.accent, 0.32),
    '--ac60': cssColor(AppColors.accent, 0.6),
    '--ac75': cssColor(AppColors.accent, 0.75),
    '--ac22': cssColor(AppColors.accent, 0.22),
    '--on': cssColor(AppColors.online),
    '--on14': cssColor(AppColors.online, 0.14),
    '--on60': cssColor(AppColors.online, 0.6),
    '--iv': cssColor(Theme.of(context).colorScheme.onSurfaceVariant),
    '--pull': cssColor(Theme.of(context).canvasColor),
    '--af': cssColor(AppColors.accentFill),
    '--glass': day ? cssColor(AppColors.tileBg, 0.92) : cssColor(AppColors.card, 0.82),
    '--jobs': day ? cssColor(AppColors.tileBg, 0.92) : cssColor(AppColors.card, 0.72),
  };
}

/// The parks, services and shops whose Premium chose [place] ('loads' / 'market', 0103).
PageBlock? placeAdsBlock(WidgetRef ref, AppStrings s, String place) {
  final items = ref.watch(placeCrossProvider(place)).valueOrNull ?? const [];
  if (items.isEmpty) return null;
  return PageBlock(
      'ads',
      placeAdsHtml(
        [
          for (final item in items)
            if (watchPlaceAd(ref, s, item) case (final info, final where))
              PlaceAdData(
                route: item.route,
                name: item.name,
                where: where,
                photo: info.photo,
                about: info.about,
                icon: item.icon.codePoint,
                fallback: browserAssetUrl(defaultServiceCover(shop: item.shop)),
              ),
        ],
        badge: s.t('pp_ad').toUpperCase(),
        open: s.t('job_view_profile'),
        pin: Icons.place_outlined.codePoint,
        chevron: Icons.chevron_right.codePoint,
        light: (u) => storageLightUrl(u, 640),
      ));
}
