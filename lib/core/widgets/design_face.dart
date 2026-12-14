import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The buttons of the owner's phone design (pictures, 14.12.2026). Measured
/// on his pictures: every button is a RIM and a FACE with opposite colour
/// runs — the rim light at the top and dark at the bottom, the face dark at
/// the top and light at the bottom — so it looks pressed into the page.
///   chosen (orange): rim orange → dark brown, face dark brown → orange;
///   night: rim #2B2B2B → #0E0E0E, face #0E0E0E → #2B2B2B;
///   day:   rim #FFFFFF → #EBEAED, face #EBEAED → #FFFFFF.
class DesignFace extends StatelessWidget {
  final bool on;
  final double radius;
  final Widget child;
  final double rim;

  /// Round (the heart / share / rail buttons).
  final bool circle;
  const DesignFace({super.key, required this.on, required this.child, this.radius = 10, this.rim = 3.5, this.circle = false});

  /// Dark brown of the orange buttons.
  static Color get brown => Color.lerp(AppColors.accent, Colors.black, 0.6)!;

  /// [light, dark] ends for this button.
  static List<Color> ends({required bool on}) => on
      ? [AppColors.accent, brown]
      : AppColors.isDay
          ? const [AppColors.designDayLight, AppColors.designDayDark]
          : const [AppColors.designNightLight, AppColors.designNightDark];

  @override
  Widget build(BuildContext context) {
    final e = ends(on: on);
    const down = [Alignment.topCenter, Alignment.bottomCenter];
    return Container(
      padding: EdgeInsets.all(rim),
      decoration: BoxDecoration(
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(radius),
        gradient: LinearGradient(begin: down[0], end: down[1], colors: e),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: AppColors.isDay ? 0.10 : 0.45), blurRadius: 5, offset: const Offset(0, 2)),
        ],
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: circle ? null : BorderRadius.circular((radius - rim).clamp(0, radius)),
          gradient: LinearGradient(begin: down[0], end: down[1], colors: e.reversed.toList()),
        ),
        child: child,
      ),
    );
  }
}

/// The design's box around buttons (the "Hardan ⇄ Haraya" box): one colour
/// run, light at the top to dark at the bottom, with a thin dark edge.
class DesignBox extends StatelessWidget {
  final Widget child;
  final double radius;
  const DesignBox({super.key, required this.child, this.radius = 16});

  @override
  Widget build(BuildContext context) {
    final e = DesignFace.ends(on: false);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: e),
        border: Border.all(color: AppColors.isDay ? AppColors.designDayDark : Colors.black, width: 1.2),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: AppColors.isDay ? 0.10 : 0.5), blurRadius: 8, offset: const Offset(0, 3)),
        ],
      ),
      child: child,
    );
  }
}

/// The design's round "+": an orange rim (orange → dark brown) round a face
/// running dark brown → orange, a white plus.
class DesignPlusCircle extends StatelessWidget {
  final double size;
  const DesignPlusCircle({super.key, this.size = 56});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: DesignFace(
          on: true,
          circle: true,
          rim: size * 0.09,
          child: Icon(Icons.add, color: Colors.white, size: size * 0.6),
        ),
      );
}
