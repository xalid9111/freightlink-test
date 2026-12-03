// Smooth scrolling of the ads (owner, 04.12.2026: "elanları sürüşdürərkən
// elanlarda takılma olur … ilişməsin, axıcı olsun"). Every load row (and
// carrier card, chat) shows its poster's profile picture at ~31 pt, but the
// stored picture is up to 1024 px and the iPhone shrank it on the main thread
// each time a new poster's row came in. Profile pictures are now asked from
// the image service at about their shown size (as the card pictures since
// 16.11.2026); the stored file stays the fallback. The TIR Bazarı page no
// longer rebuilds itself when its "Filtrlər" pill comes and goes mid-scroll.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/utils/light_image.dart';
import 'package:freightlink/core/widgets/user_avatar.dart';

void main() {
  const host = 'https://jqdqtfmxnqezlsetelpi.supabase.co';
  const avatar = '$host/storage/v1/object/public/avatars/u-1/avatar?v=1733';

  test('a profile picture is asked for at about its shown size', () {
    expect(lightAvatarUrl(avatar, 93),
        '$host/storage/v1/render/image/public/avatars/u-1/avatar?width=96&resize=contain&quality=80&v=1733');
    expect(lightAvatarUrl(avatar, 150), contains('width=160&'));
    expect(lightAvatarUrl(avatar, 300), contains('width=480&'));
    // The framing in the link is not sent to the service (the app frames it).
    expect(lightAvatarUrl('$avatar&ax=0.100&ay=0.000&z=1.500', 93), endsWith('quality=80&v=1733'));
  });

  test('anything else is left as it is', () {
    for (final u in [
      '$host/storage/v1/object/public/market-photos/u-1/a.jpg',
      'https://lh3.googleusercontent.com/a/abc=s96-c',
      '$host/storage/v1/object/public/avatars/u-1/anim.gif?v=1',
    ]) {
      expect(lightAvatarUrl(u, 93), u, reason: u);
    }
    // A big zoomed picture on a profile page keeps the stored file.
    expect(lightAvatarUrl(avatar, 900), avatar);
  });

  testWidgets('UserAvatar asks the light picture; the stored one if the service fails', (t) async {
    await t.pumpWidget(const MaterialApp(home: Center(child: UserAvatar(imageUrl: avatar, initials: 'AB', radius: 15.5))));
    final avatarImage = t.widget<CircleAvatar>(find.byType(CircleAvatar)).foregroundImage;
    expect(avatarImage, isA<NetworkImage>());
    expect((avatarImage! as NetworkImage).url, contains('/render/image/public/avatars/u-1/avatar?width=96'));
    // The light picture failed → the stored file, shrunk on the device.
    t.widget<CircleAvatar>(find.byType(CircleAvatar)).onForegroundImageError!(Exception('x'), null);
    await t.pump();
    final after = t.widget<CircleAvatar>(find.byType(CircleAvatar)).foregroundImage;
    expect(after, isA<ResizeImage>());
    expect(((after! as ResizeImage).imageProvider as NetworkImage).url, avatar);
    // Network errors in the test binding are expected; nothing else broke.
    t.takeException();
  });

  testWidgets('a picture from elsewhere (Google) is shown as before', (t) async {
    const g = 'https://lh3.googleusercontent.com/a/abc=s96-c';
    await t.pumpWidget(const MaterialApp(home: Center(child: UserAvatar(imageUrl: g, initials: 'AB'))));
    final img = t.widget<CircleAvatar>(find.byType(CircleAvatar)).foregroundImage;
    expect(img, isA<ResizeImage>());
    t.takeException();
  });

  test('TIR Bazarı: the "Filtrlər" pill has its own notifier, the page is not rebuilt mid-scroll', () {
    final src = File('lib/features/market/presentation/market_home_screen.dart').readAsStringSync();
    expect(src, contains('final _floatFilters = ValueNotifier<bool>(false);'));
    expect(src, contains('_floatFilters.value = away;'));
    expect(src, isNot(contains('setState(() => _floatFilters')));
  });
}
