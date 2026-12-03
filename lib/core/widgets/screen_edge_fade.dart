import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Soft screen edges (owner, 03.12.2026: "kəsik əvəzinə yüngül buzlu keçid
/// … kəskin xətt olmasın"; the turbo.az pictures): on a phone the page's
/// list no longer ends in a hard line under Safari's address bar / the
/// iPhone's clock and at the bottom edge — a short, light "frosted" gradient
/// from the page ground (a breath of white at the very edge) to clear.
///
/// * Only when needed: the top one once the page's own list has left its
///   start (on open the logo / title stand fully clear), the bottom one while
///   more is below. A page that opens (its list lays out at 0) takes it off.
/// * Light: two plain LinearGradients in IgnorePointer — no blur, no
///   BackdropFilter, no running animation (one 160 ms fade on change); only
///   the two thin strips rebuild, never a page. Taps and scrolls go through.
/// * The computer (≥ 900 pt) is left as it is.
class ScreenEdgeFade extends StatefulWidget {
  final Widget child;
  const ScreenEdgeFade({super.key, required this.child});

  static const double top = 26, bottom = 14;

  @override
  State<ScreenEdgeFade> createState() => _ScreenEdgeFadeState();
}

class _ScreenEdgeFadeState extends State<ScreenEdgeFade> {
  final _top = ValueNotifier<bool>(false);
  final _bottom = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _top.dispose();
    _bottom.dispose();
    super.dispose();
  }

  bool _on(ScrollMetrics m, int depth) {
    if (depth != 0 || m.axis != Axis.vertical) return false;
    _top.value = m.pixels > 4;
    _bottom.value = m.extentAfter > 4 && m.pixels > 4;
    return false;
  }

  Widget _strip(ValueNotifier<bool> on, {required bool top}) {
    final g = AppColors.background;
    return IgnorePointer(
      child: ValueListenableBuilder<bool>(
        valueListenable: on,
        builder: (_, shown, __) => AnimatedOpacity(
          key: ValueKey(top ? 'screen-fade-top' : 'screen-fade-bottom'),
          opacity: shown ? 1 : 0,
          duration: const Duration(milliseconds: 160),
          child: SizedBox(
            height: top ? ScreenEdgeFade.top : ScreenEdgeFade.bottom,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: top ? Alignment.topCenter : Alignment.bottomCenter,
                  end: top ? Alignment.bottomCenter : Alignment.topCenter,
                  // "Buzlu": a breath of white at the edge, then the ground.
                  colors: [Color.lerp(g, Colors.white, 0.05)!, g.withValues(alpha: 0.75), g.withValues(alpha: 0)],
                  stops: const [0, 0.35, 1],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).width >= 900) return widget.child;
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _on(n.metrics, n.depth),
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) => _on(n.metrics, n.depth),
        child: Stack(children: [
          widget.child,
          Positioned(left: 0, right: 0, top: 0, child: _strip(_top, top: true)),
          Positioned(left: 0, right: 0, bottom: 0, child: _strip(_bottom, top: false)),
        ]),
      ),
    );
  }
}
