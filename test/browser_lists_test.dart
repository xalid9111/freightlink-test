// Bildirişlər and Bəyəndiklərim on pages the phone's own browser scrolls
// (owner, 28.12.2026): an admin's trial behind the same switch as Yüklər.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/core/localization/locale_controller.dart';
import 'package:freightlink/features/cargo/presentation/browser_loads/browser_view_stub.dart';
import 'package:freightlink/features/favorites/browser_lists/browser_lists_html.dart';
import 'package:freightlink/features/favorites/browser_lists/browser_lists_page.dart';
import 'package:freightlink/features/favorites/favorites.dart';
import 'package:freightlink/features/notices/notices.dart';
import 'package:freightlink/repositories/profile_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

String src(String p) => File(p).readAsStringSync();
final az = AppStrings(Map<String, String>.from(jsonDecode(src('assets/i18n/az.json')) as Map));

class _Repo extends FavoritesRepository {
  final calls = <String>[];
  bool fail = false;
  final rows = <FavKey>[(FavKind.chat, 'u1'), (FavKind.chat, 'u2')];
  @override
  Future<List<FavKey>> list() async => [...rows];
  @override
  Future<bool> set(FavKind kind, String id, bool on) async {
    calls.add('${kind.name}:$id:$on');
    if (fail) throw Exception('x');
    if (!on) rows.remove((kind, id));
    return on;
  }
}

AppNotice notice(String id, String type, {String title = 't', String body = '', Map<String, dynamic> data = const {}}) =>
    AppNotice(id: id, type: type, title: title, body: body, data: data, createdAt: DateTime(2026, 12, 28, 9, 5));

Future<BrowserPageView> showNotices(WidgetTester t, AsyncValue<List<AppNotice>> notices, List<String> log, {Set<String> answering = const {}}) async {
  await t.pumpWidget(MaterialApp(
    home: BrowserNoticesList(
      strings: az,
      lang: 'az',
      notices: notices,
      answering: answering,
      onOpen: (n) => log.add('open ${n.id}'),
      onAnswer: (n, yes) => log.add('answer ${n.id} $yes'),
    ),
  ));
  return t.widget<BrowserPageView>(find.byType(BrowserPageView));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('what users wrote never becomes HTML', () {
    const bad = '<img src=x onerror=alert(1)>"\'';
    final all = [
      noticeHtml(id: bad, icon: 1, title: bad, lines: [bad], isNew: true, dot: 2, answer: (accept: bad, decline: bad)),
      favoriteLoadHtml(
          id: bad, route: bad, meta: bad, price: bad, currency: bad, liked: true, likeLabel: bad, icons: (heart: 1, empty: 2, tick: 3, chevron: 4), owner: (name: bad, verified: true)),
      favoriteRowHtml(id: bad, leading: '', title: bad, line: bad, chevron: 1, heart: (on: true, icon: 1, label: bad)),
      favoritePhotoHtml(url: 'javascript:alert(1)', lightUrl: null, icon: 1),
      listSayHtml(bad),
    ].join();
    expect(all, isNot(contains('<img src=x')));
    expect(all, isNot(contains('javascript:')));
    expect(all, contains('&lt;img src=x'));
  });

  testWidgets('Bildirişlər: the lines, the signs, a tap, the driver\'s yes / no', (t) async {
    final log = <String>[];
    final list = [
      notice('1', 'cargo_offer_new', body: 'Bakı → İstanbul', data: {'amount': 6000, 'currency': 'USD'}),
      notice('2', 'fleet_driver_invite', body: 'Volvo', data: {'owner': 'Əli', 'invite_id': 'i'}),
      notice('3', 'x', title: 'Başlıq', body: 'bir\niki'),
    ];
    final v = await showNotices(t, AsyncData(list), log, answering: {'2'});
    expect([for (final b in v.blocks) b.key], ['n-1', 'n-2', 'n-3']);
    expect(v.blocks[0].html, contains('Bakı → İstanbul<br>28.12.2026 09:05'));
    expect(v.blocks[0].html, contains(' new l3"'));
    expect(v.blocks[1].html, contains('disabled data-a="accept" data-v="2"'));
    expect(v.blocks[2].html, contains('bir<br>iki<br>'));
    v.onTap('open', '1');
    v.onTap('accept', '2');
    v.onTap('decline', '2');
    v.onTap('open', 'none');
    expect(log, ['open 1', 'answer 2 true', 'answer 2 false']);
  });

  testWidgets('Bildirişlər: on its way, an error, nothing yet', (t) async {
    expect((await showNotices(t, const AsyncLoading(), [])).blocks.single.html, listWaitHtml);
    expect((await showNotices(t, const AsyncError('x', StackTrace.empty), [])).blocks.single.html, contains(az.t('home_error_loading')));
    expect((await showNotices(t, const AsyncData([]), [])).blocks.single.html, contains(az.t('ntf_empty')));
  });

  testWidgets('Bəyəndiklərim: a heart goes off at once; refused = it comes back with a word', (t) async {
    final repo = _Repo();
    await t.pumpWidget(ProviderScope(
      overrides: [
        stringsProvider.overrideWithValue(az),
        favoritesRepositoryProvider.overrideWithValue(repo),
        userFavoritesProvider.overrideWith((ref) => repo.list()),
        publicProfileProvider.overrideWith((ref, id) async => null),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: Consumer(
            builder: (_, ref, __) =>
                BrowserFavoritesTab(strings: az, tab: FavTab.chats, items: ref.watch(userFavoritesProvider).valueOrNull ?? const []),
          ),
        ),
      ),
    ));
    await t.pump();
    BrowserPageView v() => t.widget<BrowserPageView>(find.byType(BrowserPageView));
    expect([for (final b in v().blocks) b.key], ['p-chat/u1', 'p-chat/u2']);
    expect(v().blocks.first.html, contains('aria-pressed="true"'));

    repo.fail = true;
    v().onTap('like', 'chat/u1');
    await t.pump();
    await t.pump();
    expect(repo.calls, ['chat:u1:false']);
    expect(v().blocks.first.html, contains('aria-pressed="true"'));
    expect(find.text(az.t('fav_failed')), findsOneWidget);

    repo.fail = false;
    v().onTap('like', 'chat/u1');
    await t.pump();
    await t.pump();
    await t.pump();
    expect([for (final b in v().blocks) b.key], ['p-chat/u2']);
  });

  test('where a liked one opens; the part is loaded by one file only', () {
    expect(favoriteRoute((FavKind.chat, 'a')), '/messages/with/a');
    expect(favoriteRoute((FavKind.user, 'a')), '/user/a');
    expect(favoriteRoute((FavKind.service, 'a')), '/service/a');
    expect(favoriteRoute((FavKind.park, 'a')), '/tirpark/p/a');
    // A deferred part counts as loaded only for the file that loaded it: a
    // second importer showed a grey page after the first had read it ahead.
    final by = [
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart') && f.readAsStringSync().contains("browser_lists_page.dart'")) f.path.split('/').last,
    ];
    expect(by, ['browser_lists_part.dart']);
    for (final f in ['favorites/favorites.dart', 'notices/notices.dart']) {
      expect(src('lib/features/$f'), contains('browserListsOn(context, ref)'));
    }
    expect(src('lib/features/favorites/browser_lists/browser_lists_part.dart'), contains('!isDesktopLayout(context) && ref.watch(browserLoadsOnProvider)'));
  });
}
