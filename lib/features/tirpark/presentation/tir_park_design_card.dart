import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/design_face.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../../services/share_link.dart';
import '../../chat/presentation/widgets/location_message.dart' show ChatLocation, showNavigationPicker;
import '../../services/presentation/service_search_logic.dart' show hasRealCoords;
import '../../covers/profile_covers.dart' show CoverSection, placeMediaProvider;
import '../../favorites/favorites.dart' show FavKind, LikeHeart;
import '../domain/tir_park.dart';

/// A place in the map pages' lists on the phone's design (owner's picture,
/// 14.12.2026; services and shops the same, owner "park kartı kimi et"):
/// the place's own round picture (its profile picture, else the name's
/// initials), the name, "56 km ›", and the heart and "Paylaş" half over the
/// card's upper right edge, as on the load cards.
class PlaceDesignCard extends StatelessWidget {
  /// 'tp' (park) or 'svc' (service / shop): the keys' prefix.
  final String keyPrefix;
  final String id, name;
  final String? logo;
  final String? kmText;
  final AppStrings s;
  final bool selected;
  final VoidCallback onTap;

  /// The picture, the name and "km ›" (null = [onTap]).
  final VoidCallback? onOpen;

  /// Next to the name (the real blue badge, PRO …) and under it (a line of
  /// text, the promotion mark, "waiting for approval" …).
  final List<Widget> nameTrailing;
  final List<Widget> under;

  /// Under the card's row: the way there / contact while selected, booking.
  final List<Widget> below;

  /// The heart (null = none, e.g. a park not approved yet).
  final FavKind? favKind;

  /// "Marşrut" under the distance (owner, 14.12.2026): the place's point on
  /// the map apps (null = no real point, no button).
  final ({double lat, double lng})? routeTo;

  /// "Paylaş": the page's link and a short text.
  final String sharePath, shareText;

  const PlaceDesignCard({
    super.key,
    required this.keyPrefix,
    required this.id,
    required this.name,
    required this.logo,
    required this.kmText,
    required this.s,
    required this.onTap,
    required this.sharePath,
    required this.shareText,
    this.selected = false,
    this.onOpen,
    this.nameTrailing = const [],
    this.under = const [],
    this.below = const [],
    this.favKind,
    this.routeTo,
  });

  /// How far the round buttons stand over the card's top edge.
  static const double buttonsLift = 16;
  static const double buttonSize = 38;

  static String initialsOf(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2).toList();
    return parts.isEmpty ? 'P' : parts.map((p) => p.characters.first.toUpperCase()).join();
  }

  Future<void> _share(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final copied = await shareOrCopy(title: 'TırLink', text: shareText, url: appPageLink(sharePath));
    if (copied) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(s.t('row_link_copied'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final night = !AppColors.isDay;
    final open = onOpen ?? onTap;
    Widget opens(String key, Widget child) => GestureDetector(
          key: ValueKey('$keyPrefix-$key-$id'),
          behavior: HitTestBehavior.opaque,
          onTap: open,
          child: child,
        );
    Widget round(Widget child) => SizedBox(
          width: buttonSize,
          height: buttonSize,
          child: DesignFace(on: false, circle: true, rim: 4, child: Center(child: child)),
        );

    final card = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: night
              ? const [AppColors.designCardNightTop, AppColors.designCardNightBottom]
              : const [AppColors.designDayDark, AppColors.designDayLight],
        ),
        border: Border.all(
          color: selected ? AppColors.designAccent : (night ? AppColors.designCardLineNight : AppColors.designDayDark),
          width: selected ? 1.5 : 1,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: ValueKey('$keyPrefix-card-$id'),
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 10, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                opens('photo', UserAvatar(key: ValueKey('$keyPrefix-logo-$id'), imageUrl: logo, initials: initialsOf(name), radius: 22)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    // Room on the right for the heart and "Paylaş" above
                    // (with a distance its column already stands there).
                    Padding(
                      padding: EdgeInsets.only(right: kmText == null ? 2 * buttonSize - 20 : 0),
                      child: opens(
                        'name',
                        Row(children: [
                          Flexible(
                            child: Text(name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.text)),
                          ),
                          for (final w in nameTrailing) ...[const SizedBox(width: 5), w],
                        ]),
                      ),
                    ),
                    for (final w in under) Padding(padding: const EdgeInsets.only(top: 4), child: w),
                  ]),
                ),
                const SizedBox(width: 8),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  const SizedBox(height: 18),
                  opens(
                    'km',
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      // A long distance shrinks; it never squeezes the name.
                      if (kmText != null)
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 84),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(kmText!,
                                key: ValueKey('$keyPrefix-km-text-$id'), style: TextStyle(fontSize: 19, color: AppColors.textSoft)),
                          ),
                        ),
                      Icon(Icons.chevron_right, size: 22, color: AppColors.textSoft),
                    ]),
                  ),
                  if (routeTo != null) ...[
                    const SizedBox(height: 8),
                    _RouteButton(
                      key: ValueKey('$keyPrefix-route-$id'),
                      label: s.t('svc_route'),
                      onTap: () => showNavigationPicker(
                        context,
                        s,
                        ChatLocation(
                            url: 'https://maps.google.com/?q=${routeTo!.lat},${routeTo!.lng}', lat: routeTo!.lat, lng: routeTo!.lng),
                      ),
                    ),
                  ],
                ]),
              ]),
              for (final w in below) Padding(padding: const EdgeInsets.only(top: 8), child: w),
            ]),
          ),
        ),
      ),
    );

    return Stack(clipBehavior: Clip.none, children: [
      Padding(padding: const EdgeInsets.only(top: buttonsLift), child: card),
      Positioned(
        top: 0,
        right: 20,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (favKind != null) ...[
            round(LikeHeart(kind: favKind!, id: id, size: 20, compact: true)),
            const SizedBox(width: 8),
          ],
          Tooltip(
            message: s.t('row_share'),
            child: InkResponse(
              key: ValueKey('$keyPrefix-share-$id'),
              onTap: () => _share(context),
              radius: buttonSize / 2 + 4,
              child: round(Icon(Icons.ios_share, size: 19, color: AppColors.text)),
            ),
          ),
        ]),
      ),
    ]);
  }
}

/// The orange "Marşrut" pill (the selected tabs' orange).
class _RouteButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _RouteButton({super.key, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: 32,
          child: DesignFace(
            on: true,
            radius: 16,
            rim: 3,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.directions, size: 17, color: Colors.white),
                const SizedBox(width: 5),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 74),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: Colors.white)),
                  ),
                ),
              ]),
            ),
          ),
        ),
      );
}

/// A park in "Yaxınlıqda olan TIR parkları" (owner's picture, 14.12.2026).
/// The picture and the name open the park's page; the rest selects it (the
/// way there on the map + [footer]), as the old card did.
class TirParkDesignCard extends ConsumerWidget {
  final TirPark park;
  final double? km;
  final AppStrings s;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onOpen;
  final Widget? badge, footer, booking;
  const TirParkDesignCard(
      {super.key,
      required this.park,
      required this.km,
      required this.s,
      required this.onTap,
      this.selected = false,
      this.onOpen,
      this.badge,
      this.footer,
      this.booking});

  static String initialsOf(String name) => PlaceDesignCard.initialsOf(name);

  @override
  Widget build(BuildContext context, WidgetRef ref) => PlaceDesignCard(
        keyPrefix: 'tp',
        id: park.id,
        name: park.name,
        logo: ref.watch(placeMediaProvider((CoverSection.park, park.id))).valueOrNull?.logo,
        kmText: km == null ? null : distanceLabel(km!),
        s: s,
        selected: selected,
        onTap: onTap,
        onOpen: onOpen,
        under: [
          if (badge != null) badge!,
          if (park.isPending)
            Text(s.t('tp_pending'), key: ValueKey('tp-pending-${park.id}'), style: TextStyle(fontSize: 12.5, color: AppColors.promoVip)),
        ],
        below: [
          if (booking != null) booking!,
          if (selected && footer != null) footer!,
        ],
        // The heart only on an approved park (as on its page, 0106).
        favKind: park.isApproved ? FavKind.park : null,
        routeTo: hasRealCoords(park.lat, park.lng) ? (lat: park.lat, lng: park.lng) : null,
        sharePath: '/tirpark/p/${park.id}',
        shareText: [park.name, if ((park.city ?? '').isNotEmpty) park.city!].join(' · '),
      );
}
