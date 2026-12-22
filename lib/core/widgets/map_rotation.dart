import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../theme/app_theme.dart';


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

/// The compass (owner, 22.12.2026: the picture showed only WHERE it stands —
/// "rəngin fərqi yoxdur, dizaynımıza uyğun et"): ALWAYS on the Xəritə maps,
/// right under the filter button, in the look of the maps' other round
/// buttons (AppColors.card, AppColors.line edge, 50 pt); inside, a needle —
/// the north half in the accent colour with a small N, the south half soft —
/// that turns with the map, so it always points to the real north; a tap on
/// a turned map turns it back to north.
class MapCompassButton extends StatefulWidget {
  final MapController controller;
  final String tooltip;
  const MapCompassButton({super.key, required this.controller, required this.tooltip});

  /// The maps' round buttons are 50 pt.
  static const size = 50.0;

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
    return Material(
      color: AppColors.card,
      shape: CircleBorder(side: BorderSide(color: AppColors.line)),
      child: InkWell(
        key: const ValueKey('map-compass'),
        customBorder: const CircleBorder(),
        onTap: _north,
        child: Tooltip(
          message: widget.tooltip,
          child: SizedBox.square(
            dimension: MapCompassButton.size,
            child: CustomPaint(
              painter: CompassPainter(
                rotation: _rotation,
                north: AppColors.accent,
                south: AppColors.textSoft,
                letter: AppColors.text,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The needle; [rotation] = the map's turn in degrees.
class CompassPainter extends CustomPainter {
  final double rotation;
  final Color north, south, letter;
  const CompassPainter({required this.rotation, required this.north, required this.south, required this.letter});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(rotation * math.pi / 180);
    final len = r * 0.42, w = r * 0.16;
    canvas.drawPath(Path()..moveTo(0, -len + r * 0.12)..lineTo(w, r * 0.06)..lineTo(-w, r * 0.06)..close(), Paint()..color = north);
    canvas.drawPath(Path()..moveTo(0, len + r * 0.06)..lineTo(w, r * 0.06)..lineTo(-w, r * 0.06)..close(), Paint()..color = south);
    final tp = TextPainter(
      text: TextSpan(text: 'N', style: TextStyle(fontSize: r * 0.3, fontWeight: FontWeight.w600, color: letter, height: 1)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(-tp.width / 2, -r * 0.74));
    canvas.restore();
  }

  @override
  bool shouldRepaint(CompassPainter old) =>
      old.rotation != rotation || old.north != north || old.south != south || old.letter != letter;
}
