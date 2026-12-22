import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';


/// The Xəritə maps (Parklar, Servislər, Mağazalar) turn with two fingers
/// (owner, 22.12.2026). Zooming and turning race each other: a pinch zooms
/// unless the fingers clearly turn first (20°), so a zoom never tilts the map.
/// Other maps (load route, place pickers, admin) keep rotation off.
const kTurnableMapInteraction = InteractionOptions(
  flags: InteractiveFlag.all,
  enableMultiFingerGestureRace: true,
  rotationThreshold: 20,
);

/// Below this many degrees the map counts as facing north.
const kNorthTolerance = 0.5;

/// True when the map is turned away from north.
bool mapIsTurned(double rotation) {
  final r = rotation % 360;
  return r > kNorthTolerance && r < 360 - kNorthTolerance;
}

/// The compass of the owner's picture (22.12.2026, "həmişə görünsün,
/// şəkildəki kimi"): a real compass — silver rim, white face, the eight
/// directions, a red (north) and blue (south) needle — always on the Xəritə
/// maps, right under the filter button. The dial turns with the map, so its
/// N always faces the real north; a tap turns the map back to north. Drawn
/// in code (no picture file), its colours are the picture's own.
class MapCompassButton extends StatefulWidget {
  final MapController controller;
  final String tooltip;
  const MapCompassButton({super.key, required this.controller, required this.tooltip});

  /// The picture's size (about 46 pt on the owner's phone).
  static const size = 46.0;

  @override
  State<MapCompassButton> createState() => _MapCompassButtonState();
}

class _MapCompassButtonState extends State<MapCompassButton> {
  StreamSubscription<MapEvent>? _sub;
  double _rotation = 0;

  @override
  void initState() {
    super.initState();
    _sub = widget.controller.mapEventStream.listen((e) {
      final r = e.camera.rotation;
      if (r != _rotation && mounted) setState(() => _rotation = r);
    });
    // The map may already stand turned (camera memory).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        final r = widget.controller.camera.rotation;
        if (r != _rotation) setState(() => _rotation = r);
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _north() {
    if (mapIsTurned(_rotation)) widget.controller.rotate(0);
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      child: GestureDetector(
        key: const ValueKey('map-compass'),
        behavior: HitTestBehavior.opaque,
        onTap: _north,
        child: SizedBox.square(
          dimension: MapCompassButton.size,
          child: RepaintBoundary(child: CustomPaint(painter: CompassPainter(rotation: _rotation))),
        ),
      ),
    );
  }
}

/// The compass picture; [rotation] = the map's turn in degrees.
class CompassPainter extends CustomPainter {
  final double rotation;
  const CompassPainter({required this.rotation});

  static const _rimLight = Color(0xFFF4F6F8);
  static const _rimDark = Color(0xFF8E98A3);
  static const _face = Color(0xFFFFFFFF);
  static const _tick = Color(0xFF6B7480);
  static const _letter = Color(0xFF1C232B);
  static const _north = Color(0xFFE53935);
  static const _south = Color(0xFF3B5BDB);
  static const _shadow = Color(0x66000000);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    // Shadow and silver rim.
    canvas.drawCircle(c + const Offset(0, 1.5), r - 0.5, Paint()..color = _shadow..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
    canvas.drawCircle(
        c,
        r - 0.5,
        Paint()
          ..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [_rimLight, _rimDark])
              .createShader(Rect.fromCircle(center: c, radius: r)));
    final face = r * 0.84;
    canvas.drawCircle(c, face, Paint()..color = _face);
    canvas.drawCircle(c, face, Paint()..color = _rimDark..style = PaintingStyle.stroke..strokeWidth = 0.8);

    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(rotation * math.pi / 180);
    // Ticks every 22.5°.
    final tick = Paint()..color = _tick..strokeWidth = 0.7;
    for (var i = 0; i < 16; i++) {
      final a = i * math.pi / 8;
      final long = i.isEven;
      final o = Offset(math.sin(a), -math.cos(a));
      canvas.drawLine(o * face * 0.97, o * face * (long ? 0.86 : 0.91), tick);
    }
    // The eight directions.
    const names = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      final main = i.isEven;
      final tp = TextPainter(
        text: TextSpan(
          text: names[i],
          style: TextStyle(
            fontSize: main ? face * 0.26 : face * 0.15,
            fontWeight: main ? FontWeight.w600 : FontWeight.w400,
            color: _letter,
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.rotate(a);
      canvas.translate(0, -face * (main ? 0.66 : 0.7));
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
    // The needle: red half to the north, blue half to the south.
    final len = face * 0.82, w = face * 0.13;
    canvas.drawPath(Path()..moveTo(0, -len)..lineTo(w, 0)..lineTo(-w, 0)..close(), Paint()..color = _north);
    canvas.drawPath(Path()..moveTo(0, len)..lineTo(w, 0)..lineTo(-w, 0)..close(), Paint()..color = _south);
    canvas.drawCircle(Offset.zero, w * 0.7, Paint()..color = _face);
    canvas.drawCircle(Offset.zero, w * 0.7, Paint()..color = _rimDark..style = PaintingStyle.stroke..strokeWidth = 0.8);
    canvas.restore();
  }

  @override
  bool shouldRepaint(CompassPainter old) => old.rotation != rotation;
}
