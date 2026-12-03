import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'tab_swipe_bridge_stub.dart' if (dart.library.js_interop) 'tab_swipe_bridge_web.dart' as bridge;

/// Swiping between the main pages in the order of the bar's icons (owner,
/// 04.12.2026: "səhifələr keçidi sürüşdürülərək ikonlara görə hərəkət
/// etsin … 1-2-3-4-5, 5-4-3-2-1. Yalnız ana səhifələr"). Before this a swipe
/// was the browser's history step, so it jumped to whatever page had been
/// open before ("atdanır").
///
/// The bar's order: Yüklər · Xəritə · TIR Bazarı · Mesajlar · Profil.
const kTabSwipeOrder = <int>[0, 5, 6, 3, 4];

/// The main page (tab root) of each path, null = not a main page (a load,
/// a chat, a form … — those keep the browser's own back swipe).
const kTabSwipeRoots = <String, int>{
  '/cargo': 0,
  '/tirpark': 5,
  '/services': 5,
  '/fleet': 5,
  '/market': 6,
  '/messages': 3,
  '/profile': 4,
};

/// Pages whose content itself moves sideways (the maps): there a swipe from
/// the screen's edge changes the page, anywhere else it moves the map.
const kTabSwipeEdgeOnly = <String>{'/tirpark', '/services'};

/// Pages whose rows are swiped to the LEFT for their own work (Mesajlar:
/// a chat is deleted that way): no right-edge strip there, the rows keep
/// that swipe; the page changes by a swipe on its free parts or the left edge.
const kTabSwipeNoRightEdge = <String>{'/messages'};

/// The edge strip (pt) a swipe may always start in, on every main page.
const double kTabSwipeEdge = 24;

/// Whether [path] is a main page.
bool tabSwipeRoot(String path) => kTabSwipeRoots.containsKey(path);

/// The branch one step from [branch] ([dir] −1 = the icon on the left,
/// +1 = the icon on the right); null at either end (no wrap-around).
int? tabSwipeTarget(int branch, int dir) {
  final i = kTabSwipeOrder.indexOf(branch);
  if (i < 0 || dir == 0) return null;
  final j = i + (dir < 0 ? -1 : 1);
  if (j < 0 || j >= kTabSwipeOrder.length) return null;
  return kTabSwipeOrder[j];
}

/// The step a finished drag asks for: −1 / +1, or 0 = stay. A finger moving
/// LEFT (dx < 0) brings the next icon's page (+1), as pages follow the
/// finger. Far enough (a quarter of the width) or a quick flick.
int tabSwipeStep({required double dx, required double velocity, required double width}) {
  if (width <= 0) return 0;
  final far = dx.abs() >= width * 0.25;
  final flick = velocity.abs() >= 650 && dx.abs() >= 24 && velocity.sign == dx.sign;
  if (!far && !flick) return 0;
  return dx < 0 ? 1 : -1;
}

/// The main pages with a horizontal swipe. On a main page the page follows
/// the finger; let go far enough (or flick) and the neighbour icon's page
/// comes in from that side, otherwise it slides back. Lists and pictures
/// that scroll sideways themselves keep their own swipe (the inner one wins);
/// a swipe that starts at the screen's very edge always changes the page.
class TabSwipe extends StatefulWidget {
  final Widget child;

  /// The open branch (shell index).
  final int branch;

  /// The open page's path.
  final String path;

  /// False while a sheet / dialog is open or the keyboard is up.
  final bool enabled;

  /// Opens [branch] (the bar's own tab switch).
  final ValueChanged<int> onGo;

  const TabSwipe({
    super.key,
    required this.child,
    required this.branch,
    required this.path,
    required this.onGo,
    this.enabled = true,
  });

  @override
  State<TabSwipe> createState() => _TabSwipeState();
}

class _TabSwipeState extends State<TabSwipe> with SingleTickerProviderStateMixin {
  /// The page's sideways offset (pt).
  final _dx = ValueNotifier<double>(0);
  late final AnimationController _anim;
  double _from = 0;
  bool _dragging = false;

  bool get _active => widget.enabled && tabSwipeRoot(widget.path);

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 220))..addListener(_tick);
    _publish();
    bridge.registerTabStep(_browserStep);
  }

  @override
  void didUpdateWidget(TabSwipe old) {
    super.didUpdateWidget(old);
    _publish();
  }

  @override
  void dispose() {
    bridge.registerTabStep(null);
    bridge.publishTabInfo(root: false, prev: false, next: false);
    _anim.dispose();
    _dx.dispose();
    super.dispose();
  }

  /// The browser's own back / forward swipe on a main page (web/pwa_guard.js)
  /// moves one icon too, never through the history.
  void _publish() {
    final on = _active;
    bridge.publishTabInfo(
      root: on,
      prev: on && tabSwipeTarget(widget.branch, -1) != null,
      next: on && tabSwipeTarget(widget.branch, 1) != null,
    );
  }

  bool _browserStep(int dir) {
    if (!mounted || !_active) return false;
    final to = tabSwipeTarget(widget.branch, dir);
    if (to == null) return false;
    _go(to, dir, width: context.size?.width ?? 0);
    return true;
  }

  void _tick() {
    final t = Curves.easeOutCubic.transform(_anim.value);
    _dx.value = _from * (1 - t);
  }

  void _settle(double from) {
    _from = from;
    _dx.value = from;
    _anim.forward(from: 0);
  }

  void _go(int to, int dir, {required double width}) {
    widget.onGo(to);
    // The new page comes in from the side the finger came from.
    _settle(dir * width * 0.3);
  }

  void _start(DragStartDetails d) {
    if (!_active) return;
    _anim.stop();
    _dragging = true;
  }

  void _update(DragUpdateDetails d) {
    if (!_dragging) return;
    final dir = (_dx.value + d.delta.dx) < 0 ? 1 : -1;
    // At either end the page only gives a little (no neighbour there).
    final free = tabSwipeTarget(widget.branch, dir) != null;
    _dx.value += free ? d.delta.dx : d.delta.dx * 0.25;
  }

  void _end(DragEndDetails d) {
    if (!_dragging) return;
    _dragging = false;
    final width = context.size?.width ?? 0;
    final step = tabSwipeStep(dx: _dx.value, velocity: d.primaryVelocity ?? 0, width: width);
    final to = step == 0 ? null : tabSwipeTarget(widget.branch, step);
    if (to == null) {
      _settle(_dx.value);
      return;
    }
    _go(to, step, width: width);
  }

  void _cancel() {
    if (!_dragging) return;
    _dragging = false;
    _settle(_dx.value);
  }

  /// [on] false = no gestures, but the same widget tree (the tab's own
  /// navigator under it must never be rebuilt).
  Widget _detector(
          {Key? key,
          required bool on,
          required Widget child,
          HitTestBehavior behavior = HitTestBehavior.deferToChild}) =>
      RawGestureDetector(
        key: key,
        behavior: behavior,
        gestures: !on
            ? const <Type, GestureRecognizerFactory>{}
            : {
                HorizontalDragGestureRecognizer: GestureRecognizerFactoryWithHandlers<HorizontalDragGestureRecognizer>(
                  HorizontalDragGestureRecognizer.new,
                  (r) => r
                    ..onStart = _start
                    ..onUpdate = _update
                    ..onEnd = _end
                    ..onCancel = _cancel,
                ),
              },
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final on = _active;
    final edgeOnly = kTabSwipeEdgeOnly.contains(widget.path);
    final page = ValueListenableBuilder<double>(
      valueListenable: _dx,
      builder: (context, dx, child) => Transform.translate(offset: Offset(dx, 0), child: child),
      child: RepaintBoundary(child: widget.child),
    );
    // One fixed tree on every page; off the main pages nothing reacts.
    return Stack(children: [
      Positioned.fill(child: _detector(on: on && !edgeOnly, child: page)),
      // The edges: drawn nothing, a tap goes through to the page under them;
      // a swipe that starts here changes the page even over a map or a list
      // row that moves sideways itself.
      Positioned(
        left: 0,
        top: 0,
        bottom: 0,
        width: kTabSwipeEdge,
        child: _detector(
            key: const ValueKey('tab-swipe-left'),
            on: on,
            behavior: HitTestBehavior.translucent,
            child: const SizedBox.expand()),
      ),
      Positioned(
        right: 0,
        top: 0,
        bottom: 0,
        width: kTabSwipeEdge,
        child: _detector(
            key: const ValueKey('tab-swipe-right'),
            on: on && !kTabSwipeNoRightEdge.contains(widget.path),
            behavior: HitTestBehavior.translucent,
            child: const SizedBox.expand()),
      ),
    ]);
  }
}
