// Admin → Loqolar (owner, 15.11.2026, SQL 0124): the Baş admin uploads and
// frames a logo for three places — the phone icon, the logo left of
// "TırLink" (Yüklər, sidebar, login) and the start-up screen — and the site
// follows: the header at once, the icon links at once, the start-up logo
// from the next start (the device's last copy, read before the app loads).
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/brand/site_logos.dart';
import 'package:freightlink/core/widgets/framed_image.dart';
import 'package:freightlink/core/widgets/tirlink_wordmark.dart';
import 'package:freightlink/features/admin/data/rpc_migrations.dart';
import 'package:freightlink/core/utils/light_image.dart' show LightNetworkImage;

String src(String p) => File(p).readAsStringSync();

void main() {
  tearDown(() => SiteLogos.homeLogo.value = null);

  test('the editor\'s framing lands in the square the same way (cover, zoom, place)', () {
    const img = Size(200, 100);
    expect(framedRect(img, 100, ImageFraming.centre), const Rect.fromLTWH(-50, 0, 200, 100));
    expect(framedRect(img, 100, const ImageFraming(ax: -1)), const Rect.fromLTWH(0, 0, 200, 100), reason: 'left edge');
    expect(framedRect(img, 100, const ImageFraming(ax: 1)), const Rect.fromLTWH(-100, 0, 200, 100),
        reason: 'right edge');
    final z = framedRect(img, 100, const ImageFraming(z: 2));
    expect(z.size, const Size(400, 200));
    expect(z.center, const Offset(50, 50), reason: 'zoom keeps the centre');
  });

  testWidgets('the phone icon is a square PNG without transparency', (t) async {
    await t.runAsync(() async {
      // A 4×2 transparent picture: the icon must still be filled.
      final rec = ui.PictureRecorder();
      Canvas(rec).drawRect(const Rect.fromLTWH(1, 0, 2, 2), Paint()..color = const Color(0xFFFF6600));
      final srcImg = await rec.endRecording().toImage(4, 2);
      final srcPng = (await srcImg.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      final png = await renderFramedSquare(srcPng, ImageFraming.centre, 64, background: kAppIconGround);
      final b = ByteData.sublistView(png);
      expect(b.getUint32(0), 0x89504E47, reason: 'PNG');
      expect((b.getUint32(16), b.getUint32(20)), (64, 64));
      final out = (await (await ui.instantiateImageCodec(png)).getNextFrame()).image;
      final px = (await out.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      expect(px.getUint8(3), 255, reason: 'corner not transparent');
    });
  });

  testWidgets('logo upload rounds the four corners while preserving the center', (t) async {
    await t.runAsync(() async {
      final rec = ui.PictureRecorder();
      Canvas(rec).drawColor(const Color(0xFFFF6600), BlendMode.src);
      final source = await rec.endRecording().toImage(64, 64);
      final original = (await source.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      final png = await renderFramedSquare(original, ImageFraming.centre, 64, roundCorners: true);
      final result = (await (await ui.instantiateImageCodec(png)).getNextFrame()).image;
      final pixels = (await result.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      for (final (x, y) in [(0, 0), (63, 0), (0, 63), (63, 63)]) {
        expect(pixels.getUint8((y * 64 + x) * 4 + 3), 0);
      }
      expect(pixels.getUint32((32 * 64 + 32) * 4), 0xFF6600FF);
    });
  });

  testWidgets('the header follows the Baş admin\'s logo, else the built-in one', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: TirLinkWordmark(size: 18, showLogo: true))));
    DecorationImage img() =>
        ((t.widget<DecoratedBox>(find.byKey(const ValueKey('tirlink-logo'))).decoration as BoxDecoration).image)!;
    expect(img().image, isA<AssetImage>());
    SiteLogos.homeLogo.value = 'https://x.supabase.co/storage/v1/object/public/market-photos/a/logo.png';
    await t.pump();
    expect(img().image, isA<LightNetworkImage>(), reason: 'the light copy at its size (15.12.2026)');
  });

  test('wired everywhere: start-up page, icon links, app start, admin, login', () {
    final html = src('web/index.html');
    final script = html.indexOf('<script id="site-logos">');
    expect(script, greaterThan(html.indexOf('<div id="app-loading">')), reason: 'after the start-up logo');
    // Rounded like the app icon, never a hard square (owner, 25.11.2026).
    final imgRule = html.substring(html.indexOf('#app-loading img {'), html.indexOf('#app-loading .spinner {'));
    expect(imgRule, contains('border-radius: 16px;'));
    expect(script, lessThan(html.indexOf('flutter_bootstrap.js')), reason: 'before the app');
    expect(html, contains("var KEY = 'fl_site_logos';"));
    expect(html, contains('window.flLogos = {'));
    expect(html, contains('link[rel="apple-touch-icon"], link[rel="icon"]'));
    expect(src('lib/main.dart'), contains('final siteLogos = SiteLogos.load();\n  unawaited(siteLogos);'));
    expect(src('lib/features/admin/presentation/admin_shell.dart'), contains("AdminSection('logos', 'Loqolar'"));
    expect(src('lib/features/auth/presentation/login_screen.dart'), contains('showLogo: true'));
    expect(kRpcMigration['admin_site_logo_set'], '0124_site_logos.sql');
    final sql = src('supabase/migrations/0124_site_logos.sql');
    expect(sql, contains('if not public.is_chief_admin()'));
    expect(sql, contains("_admin_log('site_logo.set'"));
  });

  // Owner, 04.12.2026: the Baş admin's uploads (Admin → Loqolar) are what
  // Android and iPhone use — the built-in manifest icons are only the
  // fallback; the start-up picture is shown as it is.
  test('admin icon → apple-touch + Android manifest; start-up picture as it is', () {
    final html = src('web/index.html');
    final js = html.substring(html.indexOf('<script id="site-logos">'), html.indexOf('window.flLogos = {'));
    // iPhone: the uploaded square itself.
    expect(js, contains("links('link[rel=\"apple-touch-icon\"]').forEach(function (l) { l.setAttribute('href', url); });"));
    // Android: maskable from the upload, its logo's visual centre, inside the
    // safe circle, its own ground; splash ground = that ground.
    expect(js, contains('iconFit(image, ground)'));
    // Small on Android's launch screen like the iPhone's (owner, 10.12.2026, A).
    expect(js, contains('Math.min(1, 0.155 / fit.reach)'));
    // The fade ends inside the smaller picture's own edge: no tile square.
    expect(js, contains('var edge = Math.min(size / 2, size / 2 - x, x + w - size / 2, size / 2 - y, y + h - size / 2);'));
    expect(js, contains('if (ground) m.background_color = ground.hex;'));
    expect(js, contains("purpose: 'maskable'"));
    // A device that never ran the app reads the public row itself.
    expect(js, contains('/rest/v1/site_logos?select=slot,url'));
    expect(js, contains("box.classList.add('logos-pending')"));
    // The start-up picture: no rounding, no spinner beside it.
    expect(html, contains('#app-loading[data-custom-splash] img { border-radius: 0; overflow: visible; }'));
    expect(html, contains('#app-loading[data-custom-splash] .spinner,'));
    // Night: the page's dark ground to the edges, only the logo (57 pt wide)
    // in the middle — a tile / white corners of the picture never show
    // (owner's picture, 04.12.2026: "Yüklənmə səhifəsi belə görünməlidir").
    expect(js, contains('var SPLASH_LOGO_PT = 57;'));
    expect(js, contains('try { cut = splashCut(image); } catch (e) {}'));
    expect(js, contains("box.classList.add('splash-pending');"));
    expect(js, contains('setTimeout(function () { show(url); }, 1500);'));
    expect(html, contains('#app-loading.splash-pending picture,'));
  });

  // Owner, 04.12.2026 ("kənarında ağlar olmasın"): a rounded logo saved on a
  // white square becomes a phone icon with no white corners; the white logo
  // inside stays white.
  testWidgets('phone icon: white corners outside a rounded logo take its ground', (t) async {
    await t.runAsync(() async {
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      c.drawColor(const Color(0xFFFFFFFF), BlendMode.src);
      c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 200, 200), const Radius.circular(44)),
          Paint()..color = const Color(0xFF141414));
      c.drawCircle(const Offset(100, 100), 30, Paint()..color = const Color(0xFFFFFFFF));
      final srcPng = (await (await rec.endRecording().toImage(200, 200)).toByteData(format: ui.ImageByteFormat.png))!
          .buffer
          .asUint8List();
      final png = await renderFramedSquare(srcPng, ImageFraming.centre, 128, background: kAppIconGround);
      final out = (await (await ui.instantiateImageCodec(png)).getNextFrame()).image;
      final px = (await out.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      int lum(int x, int y) => px.getUint8((y * 128 + x) * 4) + px.getUint8((y * 128 + x) * 4 + 1);
      for (final (x, y) in [(0, 0), (127, 0), (0, 127), (127, 127), (3, 3), (8, 2)]) {
        expect(lum(x, y), lessThan(80), reason: 'corner ($x, $y) not white');
      }
      expect(lum(64, 64), greaterThan(480), reason: 'the logo stays white');
    });
  });

  // Owner, 04.12.2026: iPhone's own launch screen (before the page loads)
  // shows the Baş admin's phone icon, the same in day and night, where the
  // start-up logo stands; black ground at night, white by day.
  test('iPhone launch screen: admin icon, black / white ground, start-up logo place', () {
    final html = src('web/index.html');
    final js = html.substring(html.indexOf('<script id="site-logos">'), html.indexOf('window.flLogos = {'));
    expect(js, contains("link.rel = 'apple-touch-startup-image';"));
    expect(js, contains("ctx.fillStyle = day ? '#FFFFFF' : '#000000';"));
    expect(js, contains('var cy = bar + (h - bar) / 2 - (customSplash ? 0 : 24);'));
    expect(js, contains('applyStartupImage(saved.app_icon, !!saved.splash);'));
    expect(html, contains('applyStartupImage(o.app_icon, !!o.splash);'));
  });
}
