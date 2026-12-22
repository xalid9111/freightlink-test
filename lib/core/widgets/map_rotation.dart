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

/// "Şimala qaytar": shown only while the map is turned; its needle points to
/// north, a tap turns the map back and the button goes. Same look as the
/// satellite / place buttons (round, card ground, 50 pt).
class MapCompassButton extends StatefulWidget {
  final MapController controller;
  final String tooltip;
  const MapCompassButton({super.key, required this.controller, required this.tooltip});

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

  @override
  Widget build(BuildContext context) {
    if (!mapIsTurned(_rotation)) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.card,
        shape: CircleBorder(side: BorderSide(color: AppColors.line)),
        child: InkWell(
          key: const ValueKey('map-compass'),
          customBorder: const CircleBorder(),
          onTap: () => widget.controller.rotate(0),
          child: Tooltip(
            message: widget.tooltip,
            child: SizedBox(
              width: 50,
              height: 50,
              child: Transform.rotate(
                angle: _rotation * math.pi / 180,
                child: Icon(Icons.navigation, color: AppColors.accent, size: 24),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
