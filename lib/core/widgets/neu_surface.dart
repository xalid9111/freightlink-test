import 'package:flutter/material.dart';

import '../perf/status_bar_stub.dart' if (dart.library.js_interop) '../perf/status_bar_web.dart' as status_bar;
import '../theme/app_theme.dart';

/// The "Neumorf" look (0137): a raised surface — shade lower right, light
/// upper left — around [child]. With Neumorf off it returns [child] as it
/// is, so nothing changes in the classic look.
class NeuSurface extends StatelessWidget {
  final Widget child;
  final double radius;
  final double depth;
  const NeuSurface({super.key, required this.child, this.radius = 16, this.depth = 1});

  @override
  Widget build(BuildContext context) {
    if (!AppColors.neumorph) return child;
    return DecoratedBox(
      key: const ValueKey('neu-surface'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: AppColors.neuRaised(depth: depth),
      ),
      child: child,
    );
  }
}

/// Neumorf (0137): a pressed-in surface (search fields, the switch track,
/// the map's frame) — darker ground, the shade on its upper left edge and
/// the light on its lower right, as in the owner's approved picture.
BoxDecoration neuInsetDecoration({double radius = 16}) {
  // By day exactly as approved; at night (owner, 30.11.2026: "batıq …
  // hissələri bir az tündləşdir … kölgə effekti səliqəli olsun") a deeper
  // upper-left shade that fades evenly to a soft light edge lower right.
  final day = AppColors.isDay;
  return BoxDecoration(
    color: AppColors.cardAlt,
    borderRadius: BorderRadius.circular(radius),
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: day
          ? [
              Color.lerp(AppColors.cardAlt, AppColors.neuShade, 0.45)!,
              AppColors.cardAlt,
              Color.lerp(AppColors.cardAlt, AppColors.neuLight, 0.25)!,
            ]
          : [
              Color.lerp(AppColors.cardAlt, AppColors.neuInsetShade, 0.7)!,
              AppColors.cardAlt,
              AppColors.cardAlt,
              Color.lerp(AppColors.cardAlt, AppColors.neuLight, 0.22)!,
            ],
      stops: day ? const [0, 0.35, 1] : const [0, 0.3, 0.7, 1],
    ),
    border: Border.all(
        color: day ? AppColors.neuShade.withValues(alpha: 0.35) : AppColors.neuInsetShade.withValues(alpha: 0.55), width: 0.8),
  );
}

/// Neumorf: a raised surface's decoration (card colour + two shadows).
BoxDecoration neuRaisedDecoration({double radius = 16, double depth = 1, Color? color}) => BoxDecoration(
      color: color ?? AppColors.card,
      borderRadius: BorderRadius.circular(radius),
      boxShadow: AppColors.neuRaised(depth: depth),
    );

/// Neumorf: a round raised button (bell, heart, share, filter …).
class NeuRoundButton extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double size;
  final String? tooltip;
  const NeuRoundButton({super.key, required this.child, this.onTap, this.size = 44, this.tooltip});

  @override
  Widget build(BuildContext context) {
    Widget b = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: AppColors.card, shape: BoxShape.circle, boxShadow: AppColors.neuRaised(depth: size / 48)),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(customBorder: const CircleBorder(), onTap: onTap, child: Center(child: child)),
      ),
    );
    if (tooltip != null) b = Tooltip(message: tooltip!, child: b);
    return b;
  }
}

/// Neumorf: [child] (a picture: the live map, a banner) in a pressed-in
/// frame; with Neumorf off it is [child] as it is.
class NeuInsetFrame extends StatelessWidget {
  final Widget child;
  final double radius;
  const NeuInsetFrame({super.key, required this.child, this.radius = 24});

  @override
  Widget build(BuildContext context) {
    if (!AppColors.neumorph) return child;
    return Container(
      key: const ValueKey('neu-inset-frame'),
      padding: const EdgeInsets.all(8),
      decoration: neuInsetDecoration(radius: radius),
      child: ClipRRect(borderRadius: BorderRadius.circular(radius - 6), child: child),
    );
  }
}

/// Neumorf at night: the top of the page. The soft shade it drew under the
/// iPhone's status bar (24.11.2026) is gone (owner, 25.11.2026: "sayıtın
/// yuxarı hissəsindəki kölgə effektini sil"); only the see-through status bar
/// (when on) still gets its room on top. Off / by day / on the computer —
/// [child] as it is.
class NeuTopBlend extends StatelessWidget {
  final Widget child;
  const NeuTopBlend({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    if (!AppColors.neumorph || AppColors.isDay || MediaQuery.sizeOf(context).width >= 900) return child;
    // The see-through status bar test (admin, this device): the graphite
    // already runs under the clock — no shade needed.
    final room = status_bar.statusBarRoom();
    if (room > 0) {
      return ColoredBox(
        key: const ValueKey('neu-status-room'),
        color: AppColors.background,
        child: Padding(padding: EdgeInsets.only(top: room), child: child),
      );
    }
    return child;
  }
}
