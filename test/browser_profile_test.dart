// Profil and "Mənim fəaliyyətim" on a page the phone's own browser scrolls
// (owner, 28.12.2026): an admin's trial behind the same switch as Yüklər.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/core/theme/ui_scale.dart';
import 'package:freightlink/features/auth/data/activities_repository.dart';
import 'package:freightlink/features/auth/domain/activities.dart';
import 'package:freightlink/features/auth/presentation/browser_profile/browser_profile_data.dart';
import 'package:freightlink/features/auth/presentation/browser_profile/browser_profile_html.dart';
import 'package:freightlink/features/auth/presentation/browser_profile/browser_profile_page.dart';
import 'package:freightlink/features/cargo/presentation/browser_loads/browser_view_stub.dart';
import 'package:freightlink/features/notices/notices.dart';
import 'package:freightlink/features/verified/verified_account.dart' show VerifiedView;
import 'package:shared_preferences/shared_preferences.dart';

String src(String p) => File(p).readAsStringSync();
final az = AppStrings(Map<String, String>.from(jsonDecode(src('assets/i18n/az.json')) as Map));
const photo = 'https://x.supabase.co/storage/v1/object/public/avatars/u/a.jpg';

class _Acts implements ActivitiesRepository {
  final saved = <Set<Activity>>[];
  @override
  Future<Set<Activity>> save(Set<Activity> a) async {
    saved.add(a);
    return a;
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

ProfileRowView row(String t, List<String> log, {int badge = 0}) => ProfileRowView(
    icon: Icons.person, iconColor: Colors.red, title: t, subtitle: 'alt <b>', badge: badge, onTap: () => log.add(t));

Future<BrowserPageView> show(WidgetTester t, List<String> log,
    {bool verified = true, String? offer, bool uploading = false, bool admin = true, String? avatar = photo, int unread = 0}) async {
  SharedPreferences.setMockInitialValues({});
  await t.pumpWidget(ProviderScope(
    key: UniqueKey(),
    overrides: [unreadNoticesProvider.overrideWithValue(unread)],
    child: MaterialApp(
      home: BrowserProfilePage(
        strings: az,
        card: ProfileCardView(
          name: '<img src=x onerror=alert(1)>',
          initials: 'X',
          role: 'Daşıyıcı',
          country: 'Azərbaycan',
          avatarUrl: avatar,
          coverUrl: avatar == null ? null : '$photo?ax=0.5&ay=-1&z=2',
          early: true,
          uploading: uploading,
          onPhoto: () => log.add('photo'),
          onCover: (a) => log.add('cover ${a.toStringAsFixed(2)}'),
        ),
        verified: VerifiedView(verified: verified, busy: false, offer: offer, activate: () => log.add('activate')),
        entries: [
          [row('Şəxsi', log)],
          [row('Fəaliyyət', log)],
        ],
        adbiz: admin ? (name: 'UTEP <i>', rows: [row('Dəftər', log)]) : null,
        admin: admin ? (title: 'Admin', pill: 'Yalnız', rows: [row('Maliyyə', log), row('Bildirişlər', log, badge: 3)]) : null,
        account: [row('Çıxış', log)],
      ),
    ),
  ));
  await t.pump();
  return t.widget<BrowserPageView>(find.byType(BrowserPageView));
}

String all(BrowserPageView v) => v.blocks.map((b) => b.html).join('\n');

void main() {
  testWidgets('the card: everything typed is escaped, light pictures, the owner\'s framing', (t) async {
    final v = await show(t, []);
    final html = all(v);
    expect(html, isNot(contains('<img src=x')));
    expect(html, contains('&lt;img src=x onerror=alert(1)&gt;'));
    expect(html, contains('UTEP &lt;i&gt;'));
    expect(html, contains('alt &lt;b&gt;'));
    expect(html, contains('/render/image/public/avatars/u/a.jpg'), reason: 'the light copy');
    expect(html, contains('object-position:75.00% 0.00%;transform:scale(2.0)'));
    expect([for (final b in v.blocks) b.key], ['top', 'card', 'e0', 'e1', 'adbiz', 'admin', 'account']);
  });

  testWidgets('every row does its own work, a count shows', (t) async {
    final log = <String>[];
    final v = await show(t, log, unread: 120);
    for (final r in ['e0/0', 'e1/0', 'adbiz/0', 'admin/0', 'admin/1', 'account/0', 'account/9', 'none/0', 'x']) {
      v.onTap('row', r);
    }
    expect(log, ['Şəxsi', 'Fəaliyyət', 'Dəftər', 'Maliyyə', 'Bildirişlər', 'Çıxış']);
    expect(all(v), contains('<em class="pfn">3</em>'));
    expect(all(v), contains('<em>99+</em>'));
  });

  testWidgets('photo, cover, the offer; none of them while uploading / verified', (t) async {
    final log = <String>[];
    var v = await show(t, log, verified: false, offer: 'Ayda 20 AZN · Aktiv et', admin: false);
    v.onTap('photo', '');
    v.onTap('cover', '');
    v.onTap('verify', '');
    expect(log, ['photo', 'cover ${((800 - 34) / 120).toStringAsFixed(2)}', 'activate']);
    expect(all(v), contains('Ayda 20 AZN · Aktiv et'));
    expect([for (final b in v.blocks) b.key], ['top', 'card', 'e0', 'e1', 'account']);
    v = await show(t, log, verified: false);
    expect(all(v), isNot(contains('data-a="verify"')), reason: 'no price from the server: no button');
    v = await show(t, log, uploading: true, avatar: null);
    expect(all(v), isNot(contains('data-a="photo"')));
    expect(all(v), isNot(contains('data-a="verify"')));
    expect(all(v), contains('<i class="pgr"></i>'), reason: 'no cover yet: its ground');
  });

  testWidgets('the text size is chosen on the page', (t) async {
    final v = await show(t, []);
    final c = ProviderScope.containerOf(t.element(find.byType(BrowserPageView)));
    expect(c.read(uiScaleProvider), AppUiScale.normal);
    v.onTap('text-size', '9');
    expect(c.read(uiScaleProvider), AppUiScale.normal);
    v.onTap('text-size', '5');
    expect(c.read(uiScaleProvider), AppUiScale.xlarge);
    await t.pump();
    expect(all(t.widget<BrowserPageView>(find.byType(BrowserPageView))), contains('class="tap me" aria-label="5"'));
  });

  testWidgets('Mənim fəaliyyətim: the roles and the rows', (t) async {
    final log = <String>[], repo = _Acts();
    await t.pumpWidget(ProviderScope(
      overrides: [myActivitiesProvider.overrideWith((ref) => MyActivitiesController(repo, null))],
      child: MaterialApp(home: Scaffold(body: BrowserActivityPage(strings: az, rows: [row('Yüklərim', log)]))),
    ));
    await t.pump();
    final v = t.widget<BrowserPageView>(find.byType(BrowserPageView));
    expect('data-a="activity"'.allMatches(all(v)).length, Activity.values.length);
    v.onTap('row', 'rows/0');
    expect(log, ['Yüklərim']);
  });

  test('the cover: a dangerous address is no picture', () {
    expect(profileCoverHtml(url: 'javascript:alert(1)', light: null), '<i class="pgr"></i>');
  });

  test('wired: only behind the admin\'s switch on the phone, the classic page stays', () {
    final s = src('lib/features/auth/presentation/profile_screen.dart');
    expect(s, contains('!isDesktopLayout(context) && ref.watch(browserLoadsOnProvider)'));
    expect(s, contains("browser_profile_page.dart' deferred as browser"));
    expect(s, contains('child: browserPage ? _browserBody(context, ref, strings, user) : SafeArea('));
    expect(s, contains('cacheExtent: kProfileCacheExtent'));
    expect(src('lib/features/cargo/presentation/cargo_marketplace_screen.dart'), contains('warmBrowserProfilePage();'));
  });
}
