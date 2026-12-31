// Elanlarım, a person's page, a service / shop page and a TIR park page on
// pages the phone's own browser scrolls (owner, 28.12.2026): an admin's trial
// behind the same switch as Yüklər.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/core/router/guest_access.dart';
import 'package:freightlink/features/browser_pages/pages.dart';
import 'package:freightlink/features/cargo/presentation/browser_loads/browser_view_stub.dart';
import 'package:freightlink/features/covers/profile_covers.dart';
import 'package:freightlink/features/market/domain/market_models.dart';
import 'package:freightlink/features/tirpark/domain/tir_park.dart';
import 'package:shared_preferences/shared_preferences.dart';

String src(String p) => File(p).readAsStringSync();
final az = AppStrings(Map<String, String>.from(jsonDecode(src('assets/i18n/az.json')) as Map));
const bad = '<img src=x onerror=alert(1)>"\'';

MarketListing ad(String id, String status, {String? brand = 'Volvo'}) => MarketListing.fromJson({
      'id': id,
      'owner_id': 'me',
      'brand': brand,
      'model': 'FH',
      'price': 45000,
      'currency': 'EUR',
      'status': status,
      'views': 7,
      'created_at': '2026-12-01T00:00:00Z',
    });

TirPark park({String? phone, String? note, String status = 'approved', List<String> photos = const []}) => TirPark.fromJson({
      'id': 'p1',
      'name': 'Park $bad',
      'lat': 40.4,
      'lng': 49.8,
      'status': status,
      'phone': phone,
      'note': note,
      'photo_urls': photos,
      'amenities': const ['wc'],
    });

Future<BrowserPageView> show(WidgetTester t, Widget page) async {
  await t.pumpWidget(ProviderScope(
    overrides: [placeMediaProvider.overrideWith((ref, _) async => const PlaceMedia())],
    child: MaterialApp(home: page),
  ));
  await t.pump();
  return t.widget<BrowserPageView>(find.byType(BrowserPageView));
}

Widget parkPage(TirPark p, List<String> log, {bool canEdit = false, bool busy = false, List<TirParkReview> reviews = const [], String? me}) =>
    BrowserParkPage(
      strings: az,
      park: p,
      here: null,
      canEdit: canEdit,
      busy: busy,
      manager: false,
      isAdmin: false,
      me: me,
      reviews: AsyncValue.data(reviews),
      onWrite: () => log.add('write'),
      onAddPhoto: () => log.add('add'),
      onPhotoMenu: (i) => log.add('menu $i'),
      onDelete: (r) => log.add('delete ${r.id}'),
    );

String html(BrowserPageView v) => v.blocks.map((b) => b.html).join('\n');

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Elanlarım: a sold ad has no pencil; what users wrote is never HTML', (t) async {
    final log = <String>[];
    final v = await show(
        t,
        BrowserMyAds(
          strings: az,
          ads: AsyncValue.data([ad('a1', 'active', brand: bad), ad('a2', 'sold')]),
          onNew: () => log.add('new'),
          onRefresh: () async => log.add('refresh'),
        ));
    expect(html(v), isNot(contains('<img src=x')));
    expect(html(v), contains('&lt;img src=x'));
    expect(v.blocks, hasLength(2));
    expect(v.blocks.first.html, contains('data-a="edit"'));
    expect(v.blocks.last.html, isNot(contains('data-a="edit"')));
    expect(v.floating, contains('data-a="new"'));
    v.onTap('new', '');
    await v.onRefresh!();
    expect(log, ['new', 'refresh']);
  });

  testWidgets('Elanlarım: empty, error and waiting', (t) async {
    Future<String> of(AsyncValue<List<MarketListing>> a) async =>
        html(await show(t, BrowserMyAds(strings: az, ads: a, onNew: () {}, onRefresh: () async {})));
    expect(await of(const AsyncValue.data([])), contains(az.t('mk_my_empty')));
    expect(await of(AsyncValue.error('x', StackTrace.empty)), contains(az.t('home_error_loading')));
    expect(await of(const AsyncValue.loading()), contains('wait'));
  });

  testWidgets('TIR park: what was typed about it is never read as code', (t) async {
    final v = await show(t, parkPage(park(phone: '+994 50 $bad', note: bad), []));
    expect(html(v), contains('&lt;img src=x'));
    expect(html(v), isNot(contains('<img src=x')));
  });

  testWidgets('a visitor gets no phone number, only the sign-in button', (t) async {
    debugSignedOut = () => true;
    addTearDown(() => debugSignedOut = null);
    final v = await show(t, parkPage(park(phone: '+994 50 111 22 33'), []));
    expect(html(v), isNot(contains('111 22 33')));
    expect(html(v), contains('data-a="signin"'));
    final pages = src('lib/features/browser_pages/pages.dart');
    final service = pages.substring(pages.indexOf('String _infoRows('), pages.indexOf("s.t('svc_phone')"));
    expect(service, contains('if (isSignedOut()) ...['));
  });

  testWidgets('TIR park: pictures are changed only by those who may, never while busy; own comment only', (t) async {
    const urls = ['https://x.supabase.co/storage/v1/object/public/market-photos/a.jpg'];
    final log = <String>[];
    var v = await show(t, parkPage(park(photos: urls), log));
    expect(html(v), contains('data-a="view"'));
    expect(html(v), isNot(contains('photo-add')));
    v = await show(t, parkPage(park(photos: urls), log, canEdit: true));
    expect(html(v), contains('data-a="photo-menu"'));
    expect(html(v), contains('data-a="photo-add"'));
    v.onTap('photo-menu', '0');
    v.onTap('photo-add', '');
    v = await show(t, parkPage(park(photos: urls), log, canEdit: true, busy: true));
    expect(html(v), isNot(contains('data-a="photo-add"')));
    expect(html(v), isNot(contains('data-a="photo-menu"')));

    final reviews = [
      for (final u in ['me', 'other']) TirParkReview.fromJson({'id': 'r-$u', 'user_id': u, 'rating': 4, 'comment': bad, 'name': bad})
    ];
    v = await show(t, parkPage(park(), log, reviews: reviews, me: 'me'));
    expect(html(v), contains('data-a="report"'));
    expect('data-a="review-delete"'.allMatches(html(v)), hasLength(1));
    expect(html(v), isNot(contains('<img src=x')));
    v.onTap('review-delete', 'r-me');
    v.onTap('write', '');
    expect(log, ['menu 0', 'add', 'delete r-me', 'write']);
  });

  testWidgets('TIR park: no comment button before the approval', (t) async {
    final v = await show(t, parkPage(park(status: 'pending'), []));
    expect(html(v), contains(az.t('tp_pending')));
    expect(html(v), isNot(contains('data-a="write"')));
  });

  test('only behind the switch, on the phone; one importer; the classic pages stay', () {
    final part = src('lib/features/browser_pages/pages_part.dart');
    expect(part, contains('!isDesktopLayout(context) && ref.watch(browserLoadsOnProvider)'));
    expect(part, contains("import 'pages.dart' deferred as browser;"));
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      if (f.path.endsWith('browser_pages/pages_part.dart')) continue;
      expect(f.readAsStringSync(), isNot(contains("browser_pages/pages.dart'")), reason: f.path);
    }
    for (final (file, call, classic) in [
      ('lib/features/market/presentation/market_lists_screens.dart', 'browserMyAds(', 'RefreshIndicator('),
      ('lib/features/ads/presentation/public_profile_screen.dart', 'browserUserPage(', 'RefreshIndicator('),
      ('lib/features/services/presentation/service_detail_screen.dart', 'browserServicePage(', 'RefreshIndicator('),
      ('lib/features/tirpark/presentation/tir_park_detail_screen.dart', 'browserParkPage(', ': ListView('),
    ]) {
      final s = src(file);
      expect('browserPagesOn(context, ref)'.allMatches(s), hasLength(1), reason: file);
      expect(s, contains(call), reason: file);
      expect(s, contains(classic), reason: file);
    }
    final pages = src('lib/features/browser_pages/pages.dart');
    // The empty page a blocked user sees gets nothing but the name.
    final empty = pages.substring(pages.indexOf('if (d.emptyForMe) {'), pages.indexOf('final url = (d.details?.coverUrl'));
    expect(empty, isNot(contains('avatarUrl')));
    expect(empty, isNot(contains('isVerified')));
  });
}
