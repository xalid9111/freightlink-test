import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'package:supabase_flutter/supabase_flutter.dart' show FileOptions;

import '../config/supabase_config.dart';
import '../widgets/framed_image.dart';
import 'site_logos_js_stub.dart' if (dart.library.js_interop) 'site_logos_js_web.dart' as js;

/// The site's logos (owner, 15.11.2026, SQL 0124): the Baş admin changes them
/// in Admin → Loqolar. Three places:
///   * [appIcon]  — Home Screen / tab icon (square, not transparent);
///   * [homeLogo] — left of "TırLink" (Yüklər, computer sidebar, login page);
///   * [splash]   — the dark start-up screen;
///   * [splashDay] — the white (day mode) start-up screen (owner, 21.12.2026,
///     SQL 0159; null = the app's built-in day logo).
/// null = the app's built-in logo. Read once after start (visitors too);
/// the start-up page and the icon links read the device's last copy
/// (web/site_logos.js) before the app is loaded.
class SiteLogos {
  SiteLogos._();

  static const slots = ['app_icon', 'home_logo', 'splash', 'splash_day'];

  static final ValueNotifier<String?> homeLogo = ValueNotifier<String?>(null);
  static final ValueNotifier<String?> appIcon = ValueNotifier<String?>(null);
  static final ValueNotifier<String?> splash = ValueNotifier<String?>(null);
  static final ValueNotifier<String?> splashDay = ValueNotifier<String?>(null);

  static ValueNotifier<String?> of(String slot) => switch (slot) {
        'app_icon' => appIcon,
        'home_logo' => homeLogo,
        'splash_day' => splashDay,
        _ => splash,
      };

  /// Fills the notifiers from rows {slot, url} and updates the page.
  static void applyRows(Iterable<Map<String, dynamic>> rows) {
    for (final r in rows) {
      final slot = '${r['slot']}';
      if (!slots.contains(slot)) continue;
      final url = r['url'];
      of(slot).value = url is String && url.isNotEmpty ? url : null;
    }
    js.applyLogosToPage(jsonEncode({for (final s in slots) s: of(s).value}));
  }

  /// After start: the saved logos (a missing table = the built-in ones).
  static Future<void> load() async {
    try {
      final rows =
          await SupabaseConfig.client.from('site_logos').select('slot,url').timeout(const Duration(seconds: 10));
      applyRows([for (final r in rows as List) Map<String, dynamic>.from(r as Map)]);
    } catch (_) {}
  }

  /// Baş admin: uploads a framed picture and saves it for [slot].
  static Future<String> save(String slot, Uint8List png) async {
    final c = SupabaseConfig.client;
    final path = '${c.auth.currentUser!.id}/logo_${slot}_${DateTime.now().microsecondsSinceEpoch}.png';
    await c.storage
        .from('market-photos')
        .uploadBinary(path, png, fileOptions: const FileOptions(contentType: 'image/png'))
        .timeout(const Duration(minutes: 2));
    final url = c.storage.from('market-photos').getPublicUrl(path);
    await c.rpc('admin_site_logo_set', params: {'p_slot': slot, 'p_url': url});
    applyRows([
      {'slot': slot, 'url': url}
    ]);
    return url;
  }

  /// Baş admin: back to the built-in logo.
  static Future<void> reset(String slot) async {
    await SupabaseConfig.client.rpc('admin_site_logo_set', params: {'p_slot': slot, 'p_url': null});
    applyRows([
      {'slot': slot, 'url': null}
    ]);
  }
}

/// Corner radius as a fraction of the square logo's side.
const double kLogoCornerFraction = 20 / 88;

/// The ground of the phone icon and the start-up page (#02050C, the same as
/// manifest.json's background / theme colour) — the icon must not be
/// transparent.
const Color kAppIconGround = Color(0xFF02050C);

/// The day start-up page's ground (#FFF, web/index.html html.day) — the
/// day logo's preview in Admin → Loqolar stands on it (SQL 0159).
const Color kDaySplashGround = Color(0xFFFFFFFF);

/// The picture as it is framed in the editor (move / zoom, square), drawn
/// into a [size]×[size] PNG. [background] fills first (the app icon must
/// not be transparent).
Future<Uint8List> renderFramedSquare(Uint8List source, ImageFraming f, int size, {Color? background, bool roundCorners = false}) async {
  final codec = await ui.instantiateImageCodec(source);
  final img = (await codec.getNextFrame()).image;
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  final s = size.toDouble();
  final bounds = Rect.fromLTWH(0, 0, s, s);
  if (roundCorners) {
    canvas.clipRRect(RRect.fromRectAndRadius(bounds, Radius.circular(s * kLogoCornerFraction)));
  }
  if (background != null) canvas.drawRect(bounds, Paint()..color = background);
  final r = framedRect(Size(img.width.toDouble(), img.height.toDouble()), s, f);
  canvas.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), r,
      Paint()..filterQuality = FilterQuality.high);
  final out = await rec.endRecording().toImage(size, size);
  if (background != null) {
    // The phone icon (owner, 04.12.2026: "kənarında ağlar olmasın"): a
    // rounded picture saved on a white square keeps no white corners.
    final raw = (await out.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
    if (cleanLightCorners(raw, size, size)) {
      final buf = await ui.ImmutableBuffer.fromUint8List(raw);
      final desc = ui.ImageDescriptor.raw(buf, width: size, height: size, pixelFormat: ui.PixelFormat.rgba8888);
      final cleaned = (await (await desc.instantiateCodec()).getNextFrame()).image;
      final bytes = await cleaned.toByteData(format: ui.ImageByteFormat.png);
      return bytes!.buffer.asUint8List();
    }
  }
  final bytes = await out.toByteData(format: ui.ImageByteFormat.png);
  return bytes!.buffer.asUint8List();
}

/// The light, neutral corners outside a rounded picture (filled from the
/// four corners, plus the soft rim next to them) take the colour of the
/// picture right next to them. The same rule as cleanCorners in
/// web/index.html. [rgba] is changed in place; false = nothing to clean.
@visibleForTesting
bool cleanLightCorners(Uint8List rgba, int w, int h) {
  final n = w * h;
  bool light(int i) {
    final r = rgba[i * 4], g = rgba[i * 4 + 1], b = rgba[i * 4 + 2];
    final lo = r < g ? (r < b ? r : b) : (g < b ? g : b);
    final hi = r > g ? (r > b ? r : b) : (g > b ? g : b);
    return rgba[i * 4 + 3] < 128 || (lo >= 110 && hi - lo <= 40);
  }

  var mask = Uint8List(n);
  final stack = <int>[];
  for (final i in [0, w - 1, (h - 1) * w, n - 1]) {
    if (light(i) && mask[i] == 0) {
      mask[i] = 1;
      stack.add(i);
    }
  }
  if (stack.isEmpty) return false;
  while (stack.isNotEmpty) {
    final i = stack.removeLast();
    final x = i % w, y = i ~/ w;
    for (final (qx, qy) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)]) {
      if (qx < 0 || qy < 0 || qx >= w || qy >= h) continue;
      final j = qy * w + qx;
      if (mask[j] == 0 && light(j)) {
        mask[j] = 1;
        stack.add(j);
      }
    }
  }
  Uint8List grow(Uint8List m, int steps) {
    for (var s = 0; s < steps; s++) {
      final next = Uint8List.fromList(m);
      for (var i = 0; i < n; i++) {
        if (m[i] == 1) continue;
        final x = i % w, y = i ~/ w;
        if ((x > 0 && m[i - 1] == 1) || (x < w - 1 && m[i + 1] == 1) || (y > 0 && m[i - w] == 1) || (y < h - 1 && m[i + w] == 1)) {
          next[i] = 1;
        }
      }
      m = next;
    }
    return m;
  }

  final rim = (w / 128).round() < 2 ? 2 : (w / 128).round();
  mask = grow(mask, rim);
  final near = grow(mask, rim + 2);
  final r = <int>[], g = <int>[], b = <int>[];
  for (var i = 0; i < n; i++) {
    if (near[i] == 1 && mask[i] == 0) {
      r.add(rgba[i * 4]);
      g.add(rgba[i * 4 + 1]);
      b.add(rgba[i * 4 + 2]);
    }
  }
  if (r.isEmpty) return false;
  int med(List<int> a) => (a..sort())[a.length >> 1];
  final cr = med(r), cg = med(g), cb = med(b);
  for (var i = 0; i < n; i++) {
    if (mask[i] == 0) continue;
    rgba[i * 4] = cr;
    rgba[i * 4 + 1] = cg;
    rgba[i * 4 + 2] = cb;
    rgba[i * 4 + 3] = 255;
  }
  return true;
}

/// Where the picture lands in a square frame of side [s]: like BoxFit.cover,
/// zoomed f.z×, placed by f's alignment (the editor's own rule).
@visibleForTesting
Rect framedRect(Size image, double s, ImageFraming f) {
  final cover = (s / image.width) > (s / image.height) ? s / image.width : s / image.height;
  final w = image.width * cover * f.z, h = image.height * cover * f.z;
  final left = (s - w) * (f.ax + 1) / 2;
  final top = (s - h) * (f.ay + 1) / 2;
  return Rect.fromLTWH(left, top, w, h);
}
