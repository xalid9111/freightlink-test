import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The buttons of the owner's phone design (14.12.2026): a rounded face with
/// a darker rim around it and a colour run from top to bottom — chosen:
/// dark orange at the top to bright orange at the bottom; not chosen: dark
/// grey at night, white to light grey by day.
class DesignFace extends StatelessWidget {
  final bool on;
  final double radius;
  final Widget child;
  final double rim;
  const DesignFace({super.key, required this.on, required this.child, this.radius = 12, this.rim = 3});

  static List<Color> faceColors({required bool on}) => on
      ? [Color.lerp(AppColors.accent, Colors.black, 0.42)!, AppColors.accent]
      : AppColors.isDay
          ? const [AppColors.designFaceDayTop, AppColors.designFaceDayBottom]
          : const [AppColors.designFaceNightTop, AppColors.designFaceNightBottom];

  static Color rimColor({required bool on}) => on
      ? Color.lerp(AppColors.accent, Colors.black, 0.6)!
      : AppColors.isDay
          ? AppColors.designRimDay
          : AppColors.designRimNight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(rim),
      decoration: BoxDecoration(
        color: rimColor(on: on),
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: AppColors.isDay ? 0.12 : 0.4), blurRadius: 4, offset: const Offset(0, 2)),
        ],
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius - rim),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: faceColors(on: on)),
        ),
        child: child,
      ),
    );
  }
}

/// The design's round "+" (owner's picture, 14.12.2026): a bright orange
/// ring, inside it dark orange at the top running to orange at the bottom.
class DesignPlusCircle extends StatelessWidget {
  final double size;
  const DesignPlusCircle({super.key, this.size = 52});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.07),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.accent,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.45), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(AppColors.accent, Colors.black, 0.55)!, AppColors.accent],
          ),
        ),
        child: Icon(Icons.add, color: Colors.white, size: size * 0.6),
      ),
    );
  }
}
