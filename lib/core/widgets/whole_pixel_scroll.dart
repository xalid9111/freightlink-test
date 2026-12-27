import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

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
  void paint(PaintingContext context, Offset offset) => super.paint(context, offset.translate(0, shift));
}
