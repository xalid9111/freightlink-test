// TIR Link logo and app icons (owner, 14.11.2026): the new logo replaces the
// old orange chart icon left of "TırLink" (never taller than its capital T),
// on the Home Screen / manifest icons (square, not transparent, new file
// names so no cache keeps the old one) and on the dark start-up screen.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/theme/app_theme.dart';
import 'package:freightlink/core/widgets/tirlink_wordmark.dart';

String src(String p) => File(p).readAsStringSync();

/// Width, height and PNG colour type (2 = RGB, 6 = RGBA) from the IHDR chunk.
(int, int, int) png(String p) {
  final b = ByteData.sublistView(File(p).readAsBytesSync());
  expect(b.getUint32(0), 0x89504E47, reason: '$p is a PNG');
  return (b.getUint32(16), b.getUint32(20), b.getUint8(25));
}

void main() {
  tearDown(() => AppColors.use(AppPalette.dark));

  testWidgets('home header: logo left of TırLink, from its top to the bottom of the site line', (t) async {
    AppColors.use(AppPalette.dark);
    await t
        .pumpWidget(const MaterialApp(home: Scaffold(body: Center(child: TirLinkWordmark(size: 18, showLogo: true)))));
    final logo = t.getRect(find.byKey(const ValueKey('tirlink-logo')));
    final word = t.getRect(find.byKey(const ValueKey('tirlink-wordmark')));
    final site = t.getRect(find.byKey(const ValueKey('tirlink-site')));
    expect(logo.right, lessThanOrEqualTo(word.left), reason: 'logo on the left');
    // Owner, 15.11.2026: as tall as TırLink + www.tirlink.app together.
    expect(logo.top, closeTo(word.top, 0.5), reason: 'starts at the top of TırLink');
    expect(logo.bottom, closeTo(site.bottom, 0.5), reason: 'ends at the bottom of the site line');
    expect(site.top, greaterThanOrEqualTo(word.bottom - 0.5), reason: 'site right under the word');
    expect(site.left, closeTo(word.left, 0.5), reason: 'aligned with the word');
    final siteText = t.widget<Text>(find.byKey(const ValueKey('tirlink-site')));
    expect(siteText.style!.color, Colors.white);
  });

  testWidgets('the built-in header mark keeps contrast in both themes', (t) async {
    for (final (palette, asset) in [
      (AppPalette.dark, TirLinkWordmark.logoAsset),
      (AppPalette.light, TirLinkWordmark.dayLogoAsset),
    ]) {
      AppColors.use(palette);
      await t.pumpWidget(MaterialApp(
        key: ValueKey(asset),
        home: const Scaffold(body: Center(child: TirLinkWordmark(size: 18, showLogo: true))),
      ));
      final logo = t.widget<DecoratedBox>(find.byKey(const ValueKey('tirlink-logo')));
      final image = (logo.decoration as BoxDecoration).image!.image as AssetImage;
      expect(image.assetName, asset);
      expect(png(asset), (128, 128, 6));
    }
  });
  test('the old orange chart icon is gone from the header and the sidebar', () {
    for (final p in [
      'lib/features/cargo/presentation/cargo_marketplace_screen.dart',
      'lib/core/router/main_shell.dart'
    ]) {
      expect(src(p), isNot(contains('Icons.show_chart')), reason: p);
      expect(src(p), contains('showLogo: true'), reason: p);
    }
    // Slogan on its own line: "dünya üzrə" in the accent colour.
    final home = src('lib/features/cargo/presentation/cargo_marketplace_screen.dart');
    expect(home, contains("ValueKey('home-slogan')"));
    expect(home, contains("TextSpan(text: strings.t('home_hero_2'), style: TextStyle(color: AppColors.accent))"));
    expect(File(TirLinkWordmark.logoAsset).existsSync(), isTrue);
    expect(src('pubspec.yaml'), contains('- assets/images/brand/'));
  });

  test('manifest: rounded any icons and opaque maskable icons', () {
    final manifest = jsonDecode(src('web/manifest.json')) as Map<String, dynamic>;
    final icons = [for (final i in manifest['icons'] as List) i as Map<String, dynamic>];
    expect(icons.map((i) => i['src']), [
      'icons/tirlink-icon-v7-192.png',
      'icons/tirlink-icon-v7-512.png',
      'icons/tirlink-icon-v8-maskable-192.png',
      'icons/tirlink-icon-v8-maskable-512.png',
    ]);
    for (final i in icons) {
      final (w, h, type) = png('web/${i['src']}');
      expect('${w}x$h', i['sizes'], reason: '${i['src']}');
      expect(type, i['purpose'] == 'any' ? 6 : 2, reason: i['src'] as String);
    }
    final html = src('web/index.html');
    expect(html, contains('<link rel="apple-touch-icon" sizes="180x180" href="icons/tirlink-apple-touch-v5.png">'));
    expect(png('web/icons/tirlink-apple-touch-v5.png'), (180, 180, 2));
    // The new TırLink "t" icon (owner, 24.11.2026): every old icon file name
    // holds the new picture too, so no old icon stays as a fallback anywhere
    // (notifications use Icon-192.png).
    for (final (old, now) in [
      ('tirlink-icon-v3-192.png', 'tirlink-icon-v5-192.png'),
      ('tirlink-icon-v3-512.png', 'tirlink-icon-v5-512.png'),
      ('tirlink-icon-v3-maskable-192.png', 'tirlink-icon-v5-maskable-192.png'),
      ('tirlink-icon-v3-maskable-512.png', 'tirlink-icon-v5-maskable-512.png'),
      ('tirlink-apple-touch-v3.png', 'tirlink-apple-touch-v5.png'),
      ('apple-touch-icon.png', 'tirlink-apple-touch-v5.png'),
      ('Icon-192.png', 'tirlink-icon-v5-192.png'),
      ('Icon-512.png', 'tirlink-icon-v5-512.png'),
      ('Icon-maskable-192.png', 'tirlink-icon-v5-maskable-192.png'),
      ('Icon-maskable-512.png', 'tirlink-icon-v5-maskable-512.png'),
      ('tirlink-favicon-v3-48.png', 'tirlink-favicon-v5-48.png'),
    ]) {
      expect(File('web/icons/$old').readAsBytesSync(), File('web/icons/$now').readAsBytesSync(), reason: old);
    }
    expect(File('web/favicon.png').readAsBytesSync(), File('web/icons/tirlink-favicon-v5-32.png').readAsBytesSync());
    expect(File('web/favicon-v3.png').readAsBytesSync(), File('web/icons/tirlink-favicon-v5-32.png').readAsBytesSync());
    // Favicon uses transparent corners around a high-contrast rounded tile.
    expect(html, contains('<link rel="icon" href="favicon-v5.ico" sizes="16x16 32x32 48x48"/>'));
    for (final (file, size) in [
      ('icons/tirlink-favicon-v5-16.png', 16),
      ('icons/tirlink-favicon-v5-32.png', 32),
      ('icons/tirlink-favicon-v5-48.png', 48),
      ('icons/tirlink-favicon-v5-192.png', 192),
    ]) {
      expect(html, contains('sizes="${size}x$size" href="$file"'), reason: file);
      expect(png('web/$file'), (size, size, 6), reason: file);
    }
    expect(html, isNot(contains('href="favicon-v3.png"')));
    expect(html, isNot(contains('href="icons/tirlink-favicon-v3-48.png"')));
    // favicon.ico holds 16, 32 and 48 (ICO directory: count at 4, w / h per entry).
    final ico = File('web/favicon-v5.ico').readAsBytesSync();
    expect(ico.sublist(0, 4), [0, 0, 1, 0], reason: 'an ICO file');
    final n = ico[4] | (ico[5] << 8);
    final sizes = {for (var i = 0; i < n; i++) ico[6 + i * 16] == 0 ? 256 : ico[6 + i * 16]};
    expect(sizes, containsAll([16, 32, 48, 64, 96, 128, 256]));
    expect(html, isNot(contains('href="icons/apple-touch-icon.png"')));
    expect(html, isNot(contains('href="favicon.png"')));
  });

  test('Organization JSON-LD: valid, TırLink, the site and a logo file that exists', () {
    final html = src('web/index.html');
    final m = RegExp(r'<script type="application/ld\+json">([\s\S]*?)</script>').firstMatch(html);
    expect(m, isNotNull, reason: 'the JSON-LD block is in <head>');
    expect(html.indexOf('application/ld+json'), lessThan(html.indexOf('</head>')));
    final ld = jsonDecode(m!.group(1)!) as Map<String, dynamic>;
    expect(ld['@context'], 'https://schema.org');
    expect(ld['@type'], 'Organization');
    expect(ld['name'], 'TırLink');
    expect(ld['url'], 'https://tirlink.app/');
    expect(ld.containsKey('sameAs'), isFalse, reason: 'no made-up social links');
    final logo = ld['logo'] as String;
    expect(logo, startsWith('https://tirlink.app/'));
    final file = 'web/${logo.substring('https://tirlink.app/'.length)}';
    expect(File(file).existsSync(), isTrue, reason: '$file is published with the site');
    final (w, h, _) = png(file);
    expect((w, h), (512, 512), reason: 'square, at least 112 px');
  });

  test('start-up screen: the new logo (small WebP + PNG), dark ground and spinner unchanged', () {
    final html = src('web/index.html');
    expect(html, contains('<source srcset="icons/tirlink-splash-v5-144.webp" type="image/webp">'));
    expect(html, contains('<img src="icons/tirlink-splash-v5-144.png" alt="TırLink" width="72" height="72">'));
    expect(html, isNot(contains('<img src="icons/Icon-192.png"')));
    expect(html, contains('<div class="spinner"></div>'));
    expect(File('web/icons/tirlink-splash-v5-144.webp').lengthSync(), lessThan(20 * 1024),
        reason: 'light, no slower start');
    // No service worker is turned back on.
    expect(html, isNot(contains('serviceWorker.register(')));
  });

  // Owner, 15.11.2026: "kənarlarında qara xətt olmasın" — the icon fills the
  // square edge to edge. Since 24.11.2026 the icon is the new TırLink "t" on
  // its own dark ground (the owner's IMG_8528): edges and corners are that
  // ground — never the white corners of the rounded source picture, never a
  // frame of another colour.
  testWidgets('icons fill the square with their own ground (no white corners, no frame)', (t) async {
    await t.runAsync(() async {
      for (final p in [
        'web/icons/tirlink-apple-touch-v5.png',
        'web/icons/tirlink-icon-v7-512.png',
        'web/icons/tirlink-icon-v8-maskable-512.png'
      ]) {
        final codec = await ui.instantiateImageCodec(File(p).readAsBytesSync());
        final img = (await codec.getNextFrame()).image;
        final px = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        final n = img.width;
        int alpha(int x, int y) => px.getUint8((y * n + x) * 4 + 3);
        for (final (x, y) in [(0, 0), (0, n - 1), (n - 1, 0), (n - 1, n - 1)]) {
          expect(alpha(x, y), p.contains('icon-v7-512') ? 0 : 255, reason: p);
        }
        expect(alpha(n ~/ 2, n ~/ 2), 255, reason: p);

        int light(double fx, double fy) {
          final i = ((fy * (n - 1)).round() * n + (fx * (n - 1)).round()) * 4;
          return px.getUint8(i) + px.getUint8(i + 1) + px.getUint8(i + 2);
        }

        // Edge midpoints and points just inside the iOS corner curve.
        for (final (x, y) in [
          (0.0, 0.5),
          (1.0, 0.5),
          (0.5, 0.0),
          (0.5, 1.0),
          (0.08, 0.08),
          (0.92, 0.08),
          (0.08, 0.92),
          (0.92, 0.92)
        ]) {
          expect(light(x, y), lessThan(120), reason: '$p at ($x, $y): no white corner / frame');
        }
      }
    });
  });

  // Android (owner, 04.12.2026): the splash after a tap on the Home Screen
  // icon is the manifest background_color + a manifest icon — the icons'
  // ground must be exactly that colour (no square around the logo), and the
  // maskable icon keeps every logo pixel (arrow, dots) inside the 80 % safe
  // circle, centred, so circle / rounded masks never cut it.
  testWidgets('android: icon ground = background_color, logo centred in the safe circle', (t) async {
    final manifest = jsonDecode(src('web/manifest.json')) as Map<String, dynamic>;
    expect(manifest['background_color'], '#02050C');
    await t.runAsync(() async {
      for (final p in [
        'web/icons/tirlink-icon-v7-192.png',
        'web/icons/tirlink-icon-v7-512.png',
        'web/icons/tirlink-icon-v8-maskable-192.png',
        'web/icons/tirlink-icon-v8-maskable-512.png',
      ]) {
        final codec = await ui.instantiateImageCodec(File(p).readAsBytesSync());
        final img = (await codec.getNextFrame()).image;
        final px = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        final n = img.width;
        final maskable = p.contains('maskable');
        var sx = 0.0, sy = 0.0, sw = 0.0, far = 0.0;
        for (var y = 0; y < n; y++) {
          for (var x = 0; x < n; x++) {
            final i = (y * n + x) * 4;
            if (px.getUint8(i + 3) < 255) continue;
            final r = px.getUint8(i), g = px.getUint8(i + 1), b = px.getUint8(i + 2);
            final d = (r - 2).abs() + (g - 5).abs() + (b - 12).abs();
            if (d <= 3) continue; // the flat ground
            final w = d.toDouble();
            sx += x * w;
            sy += y * w;
            sw += w;
            if (d > 60) {
              final dx = (x + 0.5) / n - 0.5, dy = (y + 0.5) / n - 0.5;
              final r2 = dx * dx + dy * dy;
              if (r2 > far) far = r2;
            }
          }
        }
        // Ground pixels at the edges / inside the tile's corner curve.
        for (final (fx, fy) in [(0.12, 0.12), (0.88, 0.88), (0.5, 0.04), (0.04, 0.5)]) {
          final i = ((fy * (n - 1)).round() * n + (fx * (n - 1)).round()) * 4;
          expect([px.getUint8(i), px.getUint8(i + 1), px.getUint8(i + 2)], [2, 5, 12], reason: '$p ground');
        }
        if (maskable) expect(far, lessThan(0.4 * 0.4), reason: '$p logo inside the safe circle');
        // Android's launch screen is drawn from the maskable icon (the whole
        // picture ~240 dp): the logo small like the iPhone's 72 pt start-up
        // icon (owner, 10.12.2026, "A") — reach ≈ 15.5 % of the side.
        if (maskable) {
          expect(far, lessThan(0.17 * 0.17), reason: '$p small logo for the launch screen');
          expect(far, greaterThan(0.14 * 0.14), reason: '$p logo still readable');
        }
        // Optical centre: between the box centre and the mass centre.
        expect((sx / sw / n - 0.5).abs(), lessThan(0.08), reason: '$p x');
        expect((sy / sw / n - 0.5).abs(), lessThan(0.06), reason: '$p y');
      }
    });
  });
}
