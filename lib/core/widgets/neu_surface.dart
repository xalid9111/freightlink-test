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
      // The "Qabarıq yastıq" rim at night over the child's own card.
      position: DecorationPosition.background,
      child: AppColors.neuSurfaceGradient == null
          ? child
          : DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(radius), border: const NeuRimBorder()),
              child: child,
            ),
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

/// Neumorf: a raised surface's decoration (card colour + two shadows). At
/// night the owner's "Qabarıq yastıq" (30.11.2026): the surface lit upper
/// left and darker lower right, a thin light rim upper left and a dark rim
/// lower right ([NeuRimBorder]); a [color] of its own keeps it flat.
BoxDecoration neuRaisedDecoration({double radius = 16, double depth = 1, Color? color, bool circle = false}) {
  final g = color == null ? AppColors.neuSurfaceGradient : null;
  return BoxDecoration(
    color: color ?? AppColors.card,
    gradient: g,
    shape: circle ? BoxShape.circle : BoxShape.rectangle,
    borderRadius: circle ? null : BorderRadius.circular(radius),
    border: g == null ? null : const NeuRimBorder(),
    boxShadow: AppColors.neuRaised(depth: depth),
  );
}

/// The inner rim of a raised surface at night: a light line on its upper
/// left fading to a dark line on its lower right (CSS inset 1 px white 7 % /
/// black 35 %), drawn on the shape's own edge — rounded box or circle.
///
/// A [Border] with no sides of its own (owner, 30.11.2026: grey boxes on
/// Mesajlar when switching Şəxsi · Qruplar · Bəyəndiklərim): an animated
/// change of decoration (AnimatedContainer) interpolates borders with
/// BoxBorder.lerp, which accepts only Border / BorderDirectional — any other
/// BoxBorder threw there. As a Border it fades like any other border and the
/// rim is drawn again once the animation ends.
class NeuRimBorder extends Border {
  const NeuRimBorder();

  @override
  void paint(Canvas canvas, Rect rect,
      {TextDirection? textDirection, BoxShape shape = BoxShape.rectangle, BorderRadius? borderRadius}) {
    final r = rect.deflate(0.5);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0x12FFFFFF), Color(0x00FFFFFF), Color(0x00000000), Color(0x59000000)],
        stops: [0, 0.4, 0.6, 1],
      ).createShader(rect);
    if (shape == BoxShape.circle) {
      canvas.drawCircle(r.center, r.shortestSide / 2, paint);
    } else {
      canvas.drawRRect((borderRadius ?? BorderRadius.zero).toRRect(r), paint);
    }
  }
}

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
      decoration: neuRaisedDecoration(circle: true, depth: size / 48),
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
      // The app now runs to the very bottom (owner, 03.12.2026): the height
      // iOS left off there is the bottom safe area, so fields / buttons stay
      // where they were and only the ground (and lists) reach the edge.
      final bottom = status_bar.bottomRoom();
      final mq = MediaQuery.of(context);
      return ColoredBox(
        key: const ValueKey('neu-status-room'),
        color: AppColors.background,
        child: Padding(
          padding: EdgeInsets.only(top: room),
          child: bottom <= 0
              ? child
              : MediaQuery(
                  key: const ValueKey('neu-bottom-room'),
                  data: mq.copyWith(
                    viewPadding: mq.viewPadding.copyWith(bottom: bottom),
                    padding: mq.padding.copyWith(bottom: (bottom - mq.viewInsets.bottom).clamp(0.0, bottom)),
                  ),
                  child: child,
                ),
        ),
      );
    }
    return child;
  }
}
