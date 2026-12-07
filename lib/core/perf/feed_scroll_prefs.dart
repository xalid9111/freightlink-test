import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The admin's scroll test for the Yüklər and TIR Bazarı feeds (owner,
/// 07.12.2026: "Admin panelinde temalar bolmesine ayrica elave et … yalniz
/// menim cihazimda"). Kept on THIS device only — nobody else is touched.
///
/// * [speed] 1–100: how far / fast the list glides after the finger lifts
///   (50 = as now, 1 = about a fifth, 100 = twice). The finger itself always
///   moves the list 1:1.
/// * [tilt3d]: the old 3D wheel look on the Yüklər feed (smaller, darker,
///   tilted cards away from the centre; off since 22.10.2026). Off by default.
class FeedScrollPrefs {
  FeedScrollPrefs._();

  static const int normal = 50;
  static final speed = ValueNotifier<int>(normal);
  static final tilt3d = ValueNotifier<bool>(false);

  static const _kSpeed = 'feed_scroll_speed';
  static const _kTilt = 'feed_scroll_3d';

  static Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      speed.value = clampSpeed(p.getInt(_kSpeed) ?? normal);
      tilt3d.value = p.getBool(_kTilt) ?? false;
    } catch (_) {}
  }

  static Future<void> setSpeed(int v) async {
    speed.value = clampSpeed(v);
    try {
      (await SharedPreferences.getInstance()).setInt(_kSpeed, speed.value);
    } catch (_) {}
  }

  static Future<void> setTilt(bool on) async {
    tilt3d.value = on;
    try {
      (await SharedPreferences.getInstance()).setBool(_kTilt, on);
    } catch (_) {}
  }

  static int clampSpeed(int v) => v.clamp(1, 100);

  /// 1 → 0.2 · 50 → 1.0 · 100 → 2.0 (straight lines in between).
  static double factorOf(int v) {
    final s = clampSpeed(v);
    if (s <= normal) return 0.2 + (s - 1) * 0.8 / (normal - 1);
    return 1.0 + (s - normal) / normal;
  }
}

/// The feeds' physics: the parent's own behaviour, only the glide after the
/// finger lifts is scaled by [FeedScrollPrefs.speed]. At 50 it is exactly
/// the parent (nothing changes for anybody who never moved the slider).
class FeedScrollPhysics extends ScrollPhysics {
  const FeedScrollPhysics({super.parent});

  @override
  FeedScrollPhysics applyTo(ScrollPhysics? ancestor) => FeedScrollPhysics(parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    final f = FeedScrollPrefs.factorOf(FeedScrollPrefs.speed.value);
    return super.createBallisticSimulation(position, f == 1.0 ? velocity : velocity * f);
  }
}
