import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

/// Lists move by whole screen pixels (owner's screen recording, 27.12.2026:
/// "saytda titrəmə var"). The engine draws every line of text on a whole
/// pixel, but cards, pictures and lines at the exact, broken place of the
/// scroll: while a list glides, each text jumped up and down against its own
/// card by up to half a pixel. Drawn on a whole pixel, the list moves as one
/// piece. Only the drawing moves (at most half a pixel): the scroll itself,
/// its speed and the taps are Flutter's own.
class WholePixelScrollBehavior extends MaterialScrollBehavior {
  const WholePixelScrollBehavior();

  @override
  Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) {
    // [context] is the Scrollable's own; sideways rows draw text at broken
    // places already, so only up / down lists need it.
    final state = context is StatefulElement ? context.state : null;
    final list = state is ScrollableState && axisDirectionToAxis(details.direction) == Axis.vertical
        ? WholePixelPaint(
            position: state.position,
            devicePixelRatio: MediaQuery.maybeDevicePixelRatioOf(context) ?? 1,
            child: child,
          )
        : child;
    return super.buildOverscrollIndicator(context, list, details);
  }

  static const _iPhone = SteadyBouncingScrollPhysics(parent: RangeMaintainingScrollPhysics());
  static const _android = SteadyClampingScrollPhysics(parent: RangeMaintainingScrollPhysics());

  /// Flutter's own physics of each phone, only without the catch at the
  /// finger's lift; the computer as before.
  @override
  ScrollPhysics getScrollPhysics(BuildContext context) => switch (getPlatform(context)) {
        TargetPlatform.iOS => _iPhone,
        TargetPlatform.android => _android,
        _ => super.getScrollPhysics(context),
      };
}

/// No catch when the finger lifts (owner, 27.12.2026: "titrəmə, donma
/// olmasın"). Flutter starts a glide at the first frame AFTER the finger has
/// lifted, so on that frame the list stood still: 30 · 30 · 0 · 29 points,
/// worst with the iPhone's battery saver (30 frames a second). The glide is
/// the same one, only begun as much earlier as the first frame needs to go
/// on at the finger's speed.
mixin SteadyLift on ScrollPhysics {
  /// Slower than this nobody sees a catch (points a second).
  static const slowest = 20.0;

  Simulation? steady(ScrollMetrics metrics, double velocity, Simulation? glide) {
    if (glide == null || metrics.outOfRange || metrics is! ScrollPosition) return glide;
    final shown = _shown[metrics];
    if (shown == null || shown.gap <= 0 || velocity.abs() < SteadyLift.slowest) return glide;
    // What the finger still moved after the last frame is already done.
    final done = ((metrics.pixels - shown.pixels) / velocity).clamp(0.0, shown.gap);
    final lead = shown.gap - done;
    return lead <= 0 ? glide : EarlierSimulation(glide, lead);
  }
}

class SteadyBouncingScrollPhysics extends BouncingScrollPhysics with SteadyLift {
  const SteadyBouncingScrollPhysics({super.decelerationRate, super.parent});

  @override
  SteadyBouncingScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      SteadyBouncingScrollPhysics(parent: buildParent(ancestor), decelerationRate: decelerationRate);

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) =>
      steady(position, velocity, super.createBallisticSimulation(position, velocity));
}

class SteadyClampingScrollPhysics extends ClampingScrollPhysics with SteadyLift {
  const SteadyClampingScrollPhysics({super.parent});

  @override
  SteadyClampingScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      SteadyClampingScrollPhysics(parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) =>
      steady(position, velocity, super.createBallisticSimulation(position, velocity));
}

/// [glide], [lead] seconds further on.
class EarlierSimulation extends Simulation {
  final Simulation glide;
  final double lead;
  EarlierSimulation(this.glide, this.lead) : super(tolerance: glide.tolerance);

  @override
  double x(double time) => glide.x(time + lead);

  @override
  double dx(double time) => glide.dx(time + lead);

  @override
  bool isDone(double time) => glide.isDone(time + lead);
}

/// Where a list stood on its last drawn frame, and that frame's length in
/// seconds (0 = it was not moving just before).
class _Shown {
  double pixels = 0;
  double gap = 0;
  Duration at = Duration.zero;
}

final _shown = Expando<_Shown>();

void _rememberShown(ScrollPosition position) {
  if (!position.hasPixels) return;
  final now = SchedulerBinding.instance.currentFrameTimeStamp;
  final s = _shown[position] ??= _Shown();
  final gap = (now - s.at).inMicroseconds / 1e6;
  if (gap > 0) {
    // 45 ms: longer than a frame of the battery saver = it stood, or stuck.
    s.gap = gap <= 0.045 ? gap : 0;
    s.at = now;
  }
  s.pixels = position.pixels;
}

/// [px] on the nearest whole pixel of a screen with [devicePixelRatio].
double wholePixel(double px, double devicePixelRatio) => (px * devicePixelRatio).roundToDouble() / devicePixelRatio;

class WholePixelPaint extends SingleChildRenderObjectWidget {
  final ScrollPosition position;
  final double devicePixelRatio;
  const WholePixelPaint({super.key, required this.position, required this.devicePixelRatio, super.child});

  @override
  RenderWholePixelPaint createRenderObject(BuildContext context) => RenderWholePixelPaint(position, devicePixelRatio);

  @override
  void updateRenderObject(BuildContext context, RenderWholePixelPaint renderObject) => renderObject
    ..position = position
    ..devicePixelRatio = devicePixelRatio;
}

class RenderWholePixelPaint extends RenderProxyBox {
  RenderWholePixelPaint(this._position, this._devicePixelRatio);

  ScrollPosition _position;
  set position(ScrollPosition value) {
    if (identical(value, _position)) return;
    if (attached) _position.removeListener(markNeedsPaint);
    _position = value;
    if (attached) _position.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  double _devicePixelRatio;
  set devicePixelRatio(double value) {
    if (value == _devicePixelRatio) return;
    _devicePixelRatio = value;
    markNeedsPaint();
  }

  /// How far the list is drawn from its exact place (about half a pixel at most).
  double get shift {
    if (!_position.hasPixels) return 0;
    final d = _position.pixels - wholePixel(_position.pixels, _devicePixelRatio);
    // A list that grows upwards (chats) moves the other way.
    return (_position.axisDirection == AxisDirection.up ? -d : d) + _steady / _devicePixelRatio;
  }

  /// A text that stands exactly between two pixels would be rounded now up,
  /// now down by the last digits of the sum; this hair always tips it the
  /// same way.
  static const _steady = 1 / 32;

  /// Its own layer: a scroll step re-places the list's layer and draws
  /// nothing else of the page again.
  @override
  bool get isRepaintBoundary => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _position.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _position.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _rememberShown(_position);
    super.paint(context, offset.translate(0, shift));
  }
}
