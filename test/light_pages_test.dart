// Faster pages, stage 2 (owner, 15.12.2026: another person's profile 3.6 MB,
// service page / parks 1.3–1.4 MB, "şəkillər orijinal ölçüdə", the ad's big
// photo black for seconds). Measured on the live site: the seller's avatar
// 990 KB on the ad page and the profile, the profile cover 1.3 MB, a service's
// photos 0.4–0.9 MB each, its cover 569 KB / logo 228 KB, a Noto Sans
// download (chips) — now the same pictures come at their shown size.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/theme/app_theme.dart';
import 'package:freightlink/core/utils/light_image.dart';

const host = 'https://jqdqtfmxnqezlsetelpi.supabase.co';
String src(String p) => File(p).readAsStringSync();

void main() {
  test('any public storage picture gets its light address; v kept, frame values not sent', () {
    expect(storageLightUrl('$host/storage/v1/object/public/profile-media/u1/covers/shop.png?v=9&ax=0.1&ay=0&z=1.5', 1170),
        '$host/storage/v1/render/image/public/profile-media/u1/covers/shop.png?width=1280&resize=contain&quality=80&v=9');
    expect(storageLightUrl('$host/storage/v1/object/public/service-photos/s1/1.webp', 780),
        '$host/storage/v1/render/image/public/service-photos/s1/1.webp?width=960&resize=contain&quality=80');
  });

  test('GIFs, other sites and already-light addresses stay as they were', () {
    for (final u in [
      '$host/storage/v1/object/public/market-photos/u1/a.GIF',
      'https://lh3.googleusercontent.com/a/abc=s96-c',
      '$host/storage/v1/render/image/public/avatars/u1/avatar?width=96',
    ]) {
      expect(storageLightUrl(u, 400), isNull, reason: u);
    }
    expect(const LightNetworkImage('https://example.com/a.png', 300).firstAddress, 'https://example.com/a.png');
  });

  test('one cache entry per width step', () {
    const a = LightNetworkImage('$host/storage/v1/object/public/x/1.jpg', 700);
    const b = LightNetworkImage('$host/storage/v1/object/public/x/1.jpg', 900);
    const c = LightNetworkImage('$host/storage/v1/object/public/x/1.jpg', 1000);
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a == c, isFalse);
  });

  test('wired: covers, logos, service photos, the ad page preview and thumbnails', () {
    expect(src('lib/features/ads/presentation/public_profile_screen.dart'), contains('image: LightNetworkImage(details!.coverUrl!'));
    expect(src('lib/features/auth/presentation/profile_screen.dart'), contains('image: LightNetworkImage(cover!'));
    final covers = src('lib/features/covers/profile_covers.dart');
    expect(covers, contains('image: LightNetworkImage(coverUrl!'));
    expect(covers, contains('image: LightNetworkImage(url!'));
    expect(src('lib/features/services/presentation/service_detail_screen.dart'), contains('image: LightNetworkImage(urls[i]'));
    final card = src('lib/features/market/presentation/market_card.dart');
    expect(card, contains('lightImageUrl(src, kMarketPreviewWidth, photo: true)'));
    expect(card, contains('p == null ? child : waiting'));
    expect(src('lib/features/market/presentation/market_detail_screen.dart'),
        contains('MarketPhoto(url: l.photos[i], light: true)'));
    expect(src('lib/core/widgets/user_avatar.dart'), contains('this.light = true});'));
  });

  test('chips carry the app font list (no Noto Sans from Google)', () {
    final t = AppTheme.current;
    expect(t.chipTheme.labelStyle!.fontFamilyFallback, AppFonts.buttonFallback);
  });

  testWidgets('a light picture that cannot be had falls back to the original (never lost)', (t) async {
    // In tests every network load fails: the provider must report an error,
    // not hang, after trying both addresses.
    const p = LightNetworkImage('$host/storage/v1/object/public/x/1.jpg', 300);
    Object? error;
    await t.runAsync(() async {
      final stream = p.resolve(ImageConfiguration.empty);
      final done = Completer<void>();
      stream.addListener(ImageStreamListener((_, __) => done.complete(), onError: (e, _) {
        error = e;
        if (!done.isCompleted) done.complete();
      }));
      await done.future.timeout(const Duration(seconds: 10));
    });
    expect(error, isNotNull);
  });
}
