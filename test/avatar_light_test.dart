// Yüklər rows (owner, 13.12.2026: stops while scrolling): the poster's
// profile photo was the full 1024 px upload, shrunk again on the phone's
// main thread for every row. It now comes from the image service at its
// drawn size (WebP); the original address is the fallback; every other
// avatar in the app is unchanged.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/utils/light_image.dart';
import 'package:freightlink/core/widgets/user_avatar.dart';

String src(String p) => File(p).readAsStringSync();

const host = 'https://jqdqtfmxnqezlsetelpi.supabase.co';
const photo = '$host/storage/v1/object/public/avatars/u1/avatar?v=1765000000000';

void main() {
  test('an avatar gets the light address with its cache-buster', () {
    expect(avatarLightUrl(photo, 93),
        '$host/storage/v1/render/image/public/avatars/u1/avatar?width=96&resize=contain&quality=80&v=1765000000000');
  });

  test('frame values stay off the light address; the frame is drawn in the app', () {
    final u = avatarLightUrl('$host/storage/v1/object/public/avatars/u1/avatar?v=7&ax=0.200&ay=-0.100&z=2.000', 186)!;
    expect(u, '$host/storage/v1/render/image/public/avatars/u1/avatar?width=192&resize=contain&quality=80&v=7');
  });

  test('widths: rounded up to 32, between 32 and 1600', () {
    expect(avatarLightUrl(photo, 1), contains('width=32&'));
    expect(avatarLightUrl(photo, 5000), contains('width=1600&'));
  });

  test('anything that is not an avatar upload stays as it was', () {
    for (final u in [
      'https://lh3.googleusercontent.com/a/abc=s96-c',
      '$host/storage/v1/object/public/market-photos/u1/1.jpg',
      '$host/storage/v1/object/public/avatars/u1/anim.gif',
      '$host/storage/v1/render/image/public/avatars/u1/avatar?width=96',
    ]) {
      expect(avatarLightUrl(u, 96), isNull, reason: u);
    }
  });

  testWidgets('light: the photo is asked for at its drawn size, not shrunk again', (t) async {
    await t.pumpWidget(const MaterialApp(home: UserAvatar(imageUrl: photo, initials: 'AB', radius: 15.5, light: true)));
    final img = t.widget<CircleAvatar>(find.byType(CircleAvatar)).foregroundImage;
    expect(img, isA<NetworkImage>());
    expect((img! as NetworkImage).url, contains('/render/image/public/avatars/u1/avatar?width=96&'));
    expect((img as NetworkImage).headers, kLightImageHeaders);
  });

  testWidgets('default since 15.12.2026: every avatar is light too', (t) async {
    await t.pumpWidget(const MaterialApp(home: UserAvatar(imageUrl: photo, initials: 'AB', radius: 15.5)));
    final img = t.widget<CircleAvatar>(find.byType(CircleAvatar)).foregroundImage;
    expect((img! as NetworkImage).url, contains('/render/image/public/avatars/u1/avatar?width=96&'));
  });

  testWidgets('light: false still gives the original, shrunk as before', (t) async {
    await t.pumpWidget(const MaterialApp(home: UserAvatar(imageUrl: photo, initials: 'AB', radius: 15.5, light: false)));
    final img = t.widget<CircleAvatar>(find.byType(CircleAvatar)).foregroundImage;
    expect(img, isA<ResizeImage>());
    expect(((img! as ResizeImage).imageProvider as NetworkImage).url, photo);
  });

  test('the Yüklər row asks for the light avatar', () {
    final s = src('lib/features/cargo/presentation/widgets/cargo_card.dart');
    final row = s.substring(s.indexOf('class CargoListRow'));
    expect(row.substring(row.indexOf("ValueKey('row-poster')"), row.indexOf("ValueKey('row-poster')") + 600),
        contains('light: true'));
  });
}
