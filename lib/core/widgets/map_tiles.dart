import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_theme.dart';

import '../autofix/autofix.dart';

/// Map pictures ("tiles") for every map in the app.
///
/// OpenStreetMap first, as before. On some computers / networks its tiles
/// do not load and the map stayed empty; then the app switches — once,
/// for this visit — to a second tile server (CARTO, same OpenStreetMap
/// data, similar look) and notes it in Admin → AutoFix.
class MapTiles {
  MapTiles._();

  static const osm = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const backup = 'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}.png';
  static const userAgent = 'az.freightlink.app';

  /// True after OpenStreetMap failed on this device.
  static final ValueNotifier<bool> useBackup = ValueNotifier(false);
  static final TileFailureCounter _osmFailures = TileFailureCounter();

  /// Map parts that did not load are asked for again (owner, 01.11.2026:
  /// "the map does not load fully"): after a failed part the visible map
  /// reloads its parts, at most once in 20 s (no timer is left behind).
  static final StreamController<void> _reload = StreamController<void>.broadcast();
  static Stream<void> get reloads => _reload.stream;
  static final TileRetry _retry = TileRetry();

  static void _scheduleRetry() {
    if (!_retry.allow(DateTime.now())) return;
    scheduleMicrotask(() => _reload.add(null));
  }

  static void onTileError(TileImage tile, Object error, StackTrace? stack) {
    _scheduleRetry();
    if (useBackup.value) return;
    if (_osmFailures.add(DateTime.now())) {
      useBackup.value = true;
      AutoFix.instance.capture('Map tiles: tile.openstreetmap.org failed, switched to backup ($error)', stack,
          source: 'map.tiles', forceKind: 'network');
    }
  }
}

/// Satellite pictures for the Xəritə maps (owner, 21.12.2026: "xəritəyə
/// peyk görüntüsü … TomTom ilə davam et"): TomTom's satellite tiles, free up
/// to its daily tile allowance. The key comes only from the build
/// (--dart-define=TOMTOM_KEY, GitHub secret TOMTOM_KEY in deploy.yml); no
/// key = no satellite button, the maps stay as before. Asked only while a
/// user has chosen "Peyk"; the choice is kept on the device.
class MapSatellite {
  MapSatellite._();

  static const _buildKey = String.fromEnvironment('TOMTOM_KEY');

  /// Set only by tests.
  @visibleForTesting
  static String? testKey;
  static String get key => testKey ?? _buildKey;
  static bool get available => key.isNotEmpty;
  static const prefKey = 'map_satellite_v1';

  /// TomTom Map Display API, raster satellite (zoom 0–19).
  static String urlTemplate(String apiKey) => 'https://api.tomtom.com/map/1/tile/sat/main/{z}/{x}/{y}.jpg?key=$apiKey';

  static final ValueNotifier<bool> on = ValueNotifier(false);
  static bool _loaded = false;

  /// Reads the device's last choice once.
  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      on.value = (await SharedPreferences.getInstance()).getBool(prefKey) ?? false;
    } catch (_) {}
  }

  static Future<void> toggle() async {
    on.value = !on.value;
    try {
      await (await SharedPreferences.getInstance()).setBool(prefKey, on.value);
    } catch (_) {}
  }
}

/// Switch to the backup after [threshold] failed tiles within [window]
/// (a map screen asks for 12–40 tiles at once, so a blocked server fails
/// many quickly; one lost tile on a weak connection does not switch).
class TileFailureCounter {
  final int threshold;
  final Duration window;
  final List<DateTime> _times = [];
  TileFailureCounter({this.threshold = 4, this.window = const Duration(seconds: 20)});

  /// Records a failure at [now]; true when the threshold is reached.
  bool add(DateTime now) {
    _times
      ..add(now)
      ..removeWhere((t) => now.difference(t) > window);
    return _times.length >= threshold;
  }
}

/// At most one reload of failed map parts per [gap].
class TileRetry {
  final Duration gap;
  DateTime? _last;
  TileRetry({this.gap = const Duration(seconds: 20)});

  bool allow(DateTime now) {
    if (_last != null && now.difference(_last!) < gap) return false;
    _last = now;
    return true;
  }
}

/// The app's tile layer: OpenStreetMap, or the backup when it fails here.
class AppTileLayer extends StatelessWidget {
  /// The Xəritə maps (Parklar, Servislər, Mağazalar) may show satellite
  /// pictures; every other map stays the street map.
  final bool allowSatellite;
  const AppTileLayer({super.key, this.allowSatellite = false});

  @override
  Widget build(BuildContext context) {
    if (!allowSatellite || !MapSatellite.available) return _street();
    MapSatellite.load();
    return ValueListenableBuilder<bool>(
      valueListenable: MapSatellite.on,
      builder: (context, sat, _) => sat
          ? TileLayer(
              key: const ValueKey('satellite'),
              urlTemplate: MapSatellite.urlTemplate(MapSatellite.key),
              maxNativeZoom: 19,
              userAgentPackageName: MapTiles.userAgent,
              evictErrorTileStrategy: EvictErrorTileStrategy.notVisibleRespectMargin,
            )
          : _street(),
    );
  }

  Widget _street() {
    return ValueListenableBuilder<bool>(
      valueListenable: MapTiles.useBackup,
      builder: (context, backup, _) => TileLayer(
        key: ValueKey(backup),
        urlTemplate: backup ? MapTiles.backup : MapTiles.osm,
        subdomains: const ['a', 'b', 'c', 'd'],
        userAgentPackageName: MapTiles.userAgent,
        errorTileCallback: MapTiles.onTileError,
        // A part that failed is dropped once it leaves the screen, so it
        // loads again, and the visible ones are reloaded (see above).
        evictErrorTileStrategy: EvictErrorTileStrategy.notVisibleRespectMargin,
        reset: MapTiles.reloads,
      ),
    );
  }
}

/// Map credit line: OpenStreetMap, plus CARTO while its tiles are shown.
class AppMapAttribution extends StatelessWidget {
  final bool allowSatellite;
  const AppMapAttribution({super.key, this.allowSatellite = false});

  @override
  Widget build(BuildContext context) {
    if (!allowSatellite || !MapSatellite.available) return _street();
    return ValueListenableBuilder<bool>(
      valueListenable: MapSatellite.on,
      builder: (context, sat, _) => sat
          ? const RichAttributionWidget(
              key: ValueKey('satellite'),
              attributions: [TextSourceAttribution('© TomTom')],
            )
          : _street(),
    );
  }

  Widget _street() {
    return ValueListenableBuilder<bool>(
      valueListenable: MapTiles.useBackup,
      builder: (context, backup, _) => RichAttributionWidget(
        key: ValueKey(backup),
        attributions: [
          const TextSourceAttribution('OpenStreetMap contributors'),
          if (backup) const TextSourceAttribution('CARTO'),
        ],
      ),
    );
  }
}

/// "Xəritə | Peyk": the round button over the place button on the Xəritə
/// maps (the same 50 pt circle). Nothing when the build has no key.
class MapSatelliteButton extends StatelessWidget {
  final String satelliteTooltip, mapTooltip;
  const MapSatelliteButton({super.key, required this.satelliteTooltip, required this.mapTooltip});

  @override
  Widget build(BuildContext context) {
    if (!MapSatellite.available) return const SizedBox.shrink();
    MapSatellite.load();
    return ValueListenableBuilder<bool>(
      valueListenable: MapSatellite.on,
      builder: (context, sat, _) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: AppColors.card,
          shape: CircleBorder(side: BorderSide(color: AppColors.line)),
          child: InkWell(
            key: const ValueKey('map-satellite'),
            customBorder: const CircleBorder(),
            onTap: MapSatellite.toggle,
            child: Tooltip(
              // Shows what a tap switches to.
              message: sat ? mapTooltip : satelliteTooltip,
              child: SizedBox(
                width: 50,
                height: 50,
                child: Icon(sat ? Icons.map_outlined : Icons.satellite_alt, color: sat ? AppColors.accent : AppColors.text, size: 24),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
