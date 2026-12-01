import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Soft scroll edges (owner, 01.12.2026: "kontent ekranın yuxarı və aşağı
/// kənarına yaxınlaşdıqda kəskin kəsilmə əvəzinə yumşaq şəffaf keçid"): a
/// short gradient from the page ground to clear over the top and the bottom
/// edge of [child]'s vertical list.
///
/// * Only when needed: the top shade shows once the list has left its start
///   (so the logo and title stand fully clear on open), the bottom one while
///   there is more below. Each turns on / off with one short fade — no
///   continuous animation; only the two thin shades rebuild, never the list.
/// * The page's own colour ([AppColors.background]) by day and by night.
/// * Plain [LinearGradient]s in [IgnorePointer]: no blur, no BackdropFilter,
///   every tap and scroll goes straight through; the list's size and
///   coordinates are untouched (a [Stack] over it, nothing padded).
class ScrollEdgeFade extends StatefulWidget {
  final Widget child;

  /// The shades' heights (plus the safe-area inset of their edge).
  final double top, bottom;

  const ScrollEdgeFade({super.key, required this.child, this.top = 28, this.bottom = 36});

  @override
  State<ScrollEdgeFade> createState() => _ScrollEdgeFadeState();
}

class _ScrollEdgeFadeState extends State<ScrollEdgeFade> {
  final _top = ValueNotifier<bool>(false);
  final _bottom = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _top.dispose();
    _bottom.dispose();
    super.dispose();
  }

  bool _onMetrics(ScrollMetrics m, int depth) {
    if (depth != 0 || m.axis != Axis.vertical) return false;
    _top.value = m.pixels > 4;
    _bottom.value = m.extentAfter > 4;
    return false;
  }

  Widget _shade(ValueNotifier<bool> on, {required bool top, required double height}) => IgnorePointer(
        child: ValueListenableBuilder<bool>(
          valueListenable: on,
          builder: (_, shown, __) => AnimatedOpacity(
            key: ValueKey(top ? 'edge-fade-top' : 'edge-fade-bottom'),
            opacity: shown ? 1 : 0,
            duration: const Duration(milliseconds: 160),
            child: SizedBox(
              height: height,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: top ? Alignment.topCenter : Alignment.bottomCenter,
                    end: top ? Alignment.bottomCenter : Alignment.topCenter,
                    colors: [AppColors.background, AppColors.background.withValues(alpha: 0)],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _onMetrics(n.metrics, n.depth),
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) => _onMetrics(n.metrics, n.depth),
        child: Stack(children: [
          widget.child,
          Positioned(left: 0, right: 0, top: 0, child: _shade(_top, top: true, height: widget.top + pad.top)),
          Positioned(left: 0, right: 0, bottom: 0, child: _shade(_bottom, top: false, height: widget.bottom + pad.bottom)),
        ]),
      ),
    );
  }
}
