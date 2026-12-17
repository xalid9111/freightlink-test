import 'dart:async';

import 'package:flutter/material.dart';

import '../localization/app_strings.dart';
import '../theme/app_theme.dart';
import '../theme/theme_mode.dart';

/// Gecə / gündüz on the Profil header (owner's picture, 17.12.2026: "gecə
/// gündüz düyməsini bura yerləşdir. Ayarlarda olması tapılmasını
/// çətinləşdirir"), left of the bell. By day: the orange capsule with the
/// sun on the left and the white knob on the right (the owner's picture);
/// at night: the dark capsule with the moon on the right and the knob on the
/// left. A tap slides the knob, then the same [chooseTheme] as Ayarlar
/// (saved on the device, the page drawn again in the new colours). Ayarlar
/// keeps its own choice.
class DayNightToggle extends StatefulWidget {
  final AppStrings strings;
  const DayNightToggle({super.key, required this.strings});

  static const width = 62.0;
  static const height = 34.0;

  @override
  State<DayNightToggle> createState() => _DayNightToggleState();
}

class _DayNightToggleState extends State<DayNightToggle> {
  late bool _day = AppColors.isDay;
  bool _busy = false;

  void _flip() {
    if (_busy) return;
    _busy = true;
    final next = !_day;
    setState(() => _day = next);
    // The knob slides first (200 ms), then the colours change.
    Timer(const Duration(milliseconds: 220), () => chooseTheme(day: next));
  }

  @override
  Widget build(BuildContext context) {
    const w = DayNightToggle.width, h = DayNightToggle.height, pad = 3.0;
    const knob = h - pad * 2;
    final label = widget.strings.t(AppColors.isDay ? 'desk_light_mode' : 'desk_dark_mode');
    return Semantics(
      button: true,
      toggled: _day,
      label: label,
      child: Tooltip(
        message: label,
        child: GestureDetector(
          key: const ValueKey('profile-day-night'),
          behavior: HitTestBehavior.opaque,
          onTap: _flip,
          // A finger-sized target around the capsule (48 pt tall like the
          // header's buttons).
          child: SizedBox(
            height: 48,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: w,
                height: h,
                decoration: BoxDecoration(
                  color: _day ? AppColors.accentFill : AppColors.card,
                  borderRadius: BorderRadius.circular(h / 2),
                  border: Border.all(color: _day ? AppColors.accentFill : AppColors.line),
                ),
                child: Stack(children: [
                  // The sun by day (left), the moon at night (right).
                  AnimatedAlign(
                    duration: const Duration(milliseconds: 200),
                    alignment: _day ? const Alignment(-0.62, 0) : const Alignment(0.62, 0),
                    child: Icon(_day ? Icons.wb_sunny_outlined : Icons.dark_mode_outlined,
                        key: ValueKey(_day ? 'dn-sun' : 'dn-moon'), size: 17, color: Colors.white),
                  ),
                  AnimatedAlign(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut,
                    alignment: _day ? Alignment.centerRight : Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.all(pad),
                      child: Container(
                        width: knob,
                        height: knob,
                        decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
