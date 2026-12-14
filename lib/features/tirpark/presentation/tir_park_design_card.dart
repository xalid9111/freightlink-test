import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/design_face.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../../services/share_link.dart';
import '../../covers/profile_covers.dart' show CoverSection, placeMediaProvider;
import '../../favorites/favorites.dart' show FavKind, LikeHeart;
import '../domain/tir_park.dart';

/// A park in "Yaxınlıqda olan TIR parkları" on the phone's design (owner's
/// picture, 14.12.2026): the park's own round picture (its profile picture,
/// else the name's initials), the name, "56 km ›", and the heart and
/// "Paylaş" half over the card's upper right edge, as on the load cards.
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

  /// How far the round buttons stand over the card's top edge.
  static const double buttonsLift = 16;
  static const double buttonSize = 38;

  static String initialsOf(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2).toList();
    return parts.isEmpty ? 'P' : parts.map((p) => p.characters.first.toUpperCase()).join();
  }

  Future<void> _share(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final copied = await shareOrCopy(
      title: 'TırLink',
      text: [park.name, if ((park.city ?? '').isNotEmpty) park.city!].join(' · '),
      url: appPageLink('/tirpark/p/${park.id}'),
    );
    if (copied) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(s.t('row_link_copied'))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final night = !AppColors.isDay;
    final logo = ref.watch(placeMediaProvider((CoverSection.park, park.id))).valueOrNull?.logo;
    final open = onOpen ?? onTap;
    Widget opens(String key, Widget child) => GestureDetector(
          key: ValueKey('$key-${park.id}'),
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
          key: ValueKey('tp-card-${park.id}'),
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 10, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                opens(
                  'tp-photo',
                  UserAvatar(key: ValueKey('tp-logo-${park.id}'), imageUrl: logo, initials: initialsOf(park.name), radius: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    // Room on the right for the heart and "Paylaş" above.
                    Padding(
                      padding: const EdgeInsets.only(right: 2 * buttonSize - 20),
                      child: opens(
                        'tp-name',
                        Text(park.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.text)),
                      ),
                    ),
                    if (badge != null) ...[const SizedBox(height: 4), badge!],
                    if (park.isPending)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(s.t('tp_pending'),
                            key: ValueKey('tp-pending-${park.id}'), style: TextStyle(fontSize: 12.5, color: AppColors.promoVip)),
                      ),
                  ]),
                ),
                const SizedBox(width: 8),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  const SizedBox(height: 18),
                  opens(
                    'tp-km',
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      if (km != null)
                        Text(distanceLabel(km!),
                            key: ValueKey('tp-km-text-${park.id}'), style: TextStyle(fontSize: 19, color: AppColors.textSoft)),
                      Icon(Icons.chevron_right, size: 22, color: AppColors.textSoft),
                    ]),
                  ),
                ]),
              ]),
              if (booking != null) ...[const SizedBox(height: 8), booking!],
              if (selected && footer != null) ...[const SizedBox(height: 8), footer!],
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
          // The heart only on an approved park (as on its page, 0106).
          if (park.isApproved) ...[
            round(LikeHeart(kind: FavKind.park, id: park.id, size: 20, compact: true)),
            const SizedBox(width: 8),
          ],
          Tooltip(
            message: s.t('row_share'),
            child: InkResponse(
              key: ValueKey('tp-share-${park.id}'),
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
