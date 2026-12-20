// "Konum üçün icazə ver" on the Xəritə section (owner, 20.12.2026: "Xəritə
// bölməsinə girəndə Konum üçün icazə ver yazısı çıxsın və konumu aktiv
// etdikdə konum düzgün göstərsin"). Used by Parklar (TirParkScreen) and
// Servislər / Mağazalar (ServicesMapScreen).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/localization/locale_controller.dart';
import '../../../core/theme/app_theme.dart';
import 'services_providers.dart';

/// Asked once per visit when the section opens; the map's place button
/// asks again whenever the location is still not allowed.
bool _askedThisVisit = false;

@visibleForTesting
void resetMapLocationAsk() => _askedThisVisit = false;

/// The browser's permission as the app reads it (replaced in tests).
@visibleForTesting
Future<LocationPermission> Function() mapPermissionCheck = Geolocator.checkPermission;

bool _granted(LocationPermission p) => p == LocationPermission.whileInUse || p == LocationPermission.always;

/// The user's real place for a map. [entering] = the page just opened (not
/// the place button). Not allowed yet → "Konum üçün icazə ver" first; only
/// a real GPS / browser position is used (no city guess from the internet
/// connection drawn as "my place").
Future<LatLng?> mapLocate(BuildContext context, WidgetRef ref, {required bool entering}) async {
  LocationPermission perm;
  try {
    perm = await mapPermissionCheck();
  } catch (_) {
    perm = LocationPermission.unableToDetermine;
  }
  if (!context.mounted) return null;
  final granted = _granted(perm);
  if (!granted) {
    if (entering && _askedThisVisit) return null;
    _askedThisVisit = true;
    final go = await showMapLocationAsk(context, ref, blocked: perm == LocationPermission.deniedForever);
    if (go != true || !context.mounted) return null;
  }
  final p = await ref.read(userLocationProvider.notifier).locate(allowApprox: false);
  if (p == null && context.mounted && !(entering && granted)) {
    // Say why (blocked / location off on the phone / not found).
    final why = gpsMessageKey(ref.read(userLocationProvider).state) ?? 'svc_gps_failed';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ref.read(stringsProvider).t(why))));
  }
  return p;
}

/// The window itself: true = "İcazə ver" (or "Yenidən" when the browser
/// has blocked the site and only its settings can open it again).
Future<bool?> showMapLocationAsk(BuildContext context, WidgetRef ref, {required bool blocked}) {
  final s = ref.read(stringsProvider);
  return showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      key: const ValueKey('map-loc-ask'),
      icon: Icon(Icons.my_location, color: AppColors.accent, size: 32),
      title: Text(s.t('map_loc_title')),
      content: Text(s.t(blocked ? 'map_loc_blocked' : 'map_loc_body')),
      actions: [
        TextButton(
          key: const ValueKey('map-loc-later'),
          onPressed: () => Navigator.pop(c, false),
          child: Text(s.t('map_loc_later')),
        ),
        FilledButton(
          key: const ValueKey('map-loc-allow'),
          style: FilledButton.styleFrom(backgroundColor: AppColors.accent),
          onPressed: () => Navigator.pop(c, true),
          child: Text(s.t(blocked ? 'svc_gps_retry' : 'map_loc_allow')),
        ),
      ],
    ),
  );
}
