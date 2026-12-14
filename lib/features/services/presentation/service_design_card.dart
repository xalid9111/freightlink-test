import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/service_models.dart';
import '../../covers/profile_covers.dart' show CoverSection, placeMediaProvider;
import '../../favorites/favorites.dart' show FavKind;
import '../../promo/place_promo.dart';
import '../../tirpark/presentation/tir_park_design_card.dart' show PlaceDesignCard;
import 'service_search_logic.dart' show hasRealCoords;
import 'service_widgets.dart';
import 'services_providers.dart' show fmtKm;

/// A service / shop in the Servislər / Mağazalar list on the phone's design
/// (owner, 14.12.2026: "park kartı kimi et"): the park card's look — the
/// place's own round logo (else the initials), the name with its real
/// badges, its kind, "56 km ›", heart + "Paylaş" over the upper edge. A tap
/// opens the page as before; while a pin selects it, the way there, Zəng
/// et / Mesaj yaz and the review row stay under it ([footer]).
class ServiceDesignCard extends ConsumerWidget {
  final ServiceProvider p;
  final AppStrings s;
  final String kindLine;
  final bool selected;
  final VoidCallback onTap;
  final PlacePromo? promo;
  final Widget? footer;
  const ServiceDesignCard(
      {super.key,
      required this.p,
      required this.s,
      required this.kindLine,
      required this.onTap,
      this.selected = false,
      this.promo,
      this.footer});

  @override
  Widget build(BuildContext context, WidgetRef ref) => PlaceDesignCard(
        keyPrefix: 'svc',
        id: p.id,
        name: p.name,
        logo: ref.watch(placeMediaProvider((CoverSection.service, p.id))).valueOrNull?.logo,
        kmText: p.distanceKm == null ? null : fmtKm(p.distanceKm!),
        s: s,
        selected: selected,
        onTap: onTap,
        under: [
          Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            ServiceTrustBadge(p: p, s: s, compact: true),
            if (p.isPro) const ServiceProBadge(compact: true),
            if (promo != null && promo!.isPromoted) PlacePromoTag(s: s, promo: promo!),
          ]),
          if (kindLine.isNotEmpty)
            Text(kindLine, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: AppColors.textSoft)),
        ],
        below: [if (selected && footer != null) footer!],
        favKind: FavKind.service,
        routeTo: hasRealCoords(p.lat, p.lng) ? (lat: p.lat, lng: p.lng) : null,
        sharePath: '/service/${p.id}',
        shareText: [p.name, if ((p.city ?? '').isNotEmpty) p.city!].join(' · '),
      );
}
