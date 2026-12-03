import 'package:flutter/material.dart';

import '../perf/status_bar_stub.dart' if (dart.library.js_interop) '../perf/status_bar_web.dart' as status_bar;
import '../theme/app_theme.dart';

/// The page ground under the iPhone's clock and down to the home bar
/// (owner, 03.12.2026: "klassik dizaynda mövcud fon tam olsun … sadəcə
/// klassik fondakı arxa fonu uzat"). At night on a phone index.html makes
/// the status bar see-through (black-translucent): the app gets the bar's
/// height as room on top, painted with the page's own ground (nothing added,
/// no filter); in the Home Screen app the height iOS leaves off at the bottom
/// is given back and kept as the bottom safe area, so fields and buttons stay
/// where they were and only the ground and lists reach the edge.
/// By day, on the computer or with the solid bar — [child] as it is.
class StatusRoom extends StatelessWidget {
  final Widget child;
  const StatusRoom({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    if (AppColors.isDay || MediaQuery.sizeOf(context).width >= 900) return child;
    final room = status_bar.statusBarRoom();
    if (room <= 0) return child;
    final bottom = status_bar.bottomRoom();
    final mq = MediaQuery.of(context);
    return ColoredBox(
      key: const ValueKey('status-room'),
      color: AppColors.background,
      child: Padding(
        padding: EdgeInsets.only(top: room),
        child: bottom <= 0
            ? child
            : MediaQuery(
                key: const ValueKey('bottom-room'),
                data: mq.copyWith(
                  viewPadding: mq.viewPadding.copyWith(bottom: bottom),
                  padding: mq.padding.copyWith(bottom: (bottom - mq.viewInsets.bottom).clamp(0.0, bottom)),
                ),
                child: child,
              ),
      ),
    );
  }
}
