// Mesajlar's list on a page the phone's own browser scrolls (owner,
// 28.12.2026): an admin's trial behind the same switch as Yüklər.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/core/presence/online_users.dart';
import 'package:freightlink/features/cargo/presentation/browser_loads/browser_view_stub.dart';
import 'package:freightlink/features/chat/data/user_blocks.dart';
import 'package:freightlink/features/chat/presentation/browser_chats/browser_chats_html.dart';
import 'package:freightlink/features/chat/presentation/browser_chats/browser_chats_page.dart';
import 'package:freightlink/models/group_models.dart';
import 'package:freightlink/repositories/profile_repository.dart';

String src(String p) => File(p).readAsStringSync();
final az = AppStrings(Map<String, String>.from(jsonDecode(src('assets/i18n/az.json')) as Map));

const photo = 'https://x.supabase.co/storage/v1/object/public/avatars/u/a.jpg';

BrowserChatRow chat(String id, {int unread = 0, bool fav = false}) => BrowserChatRow(
    targetId: id, kind: 'direct', path: '/messages/with/$id', title: 'Şəxsi söhbət', line: 'Bakı → Gəncə <b>', unread: unread, favorite: fav);
const group = BrowserChatRow(targetId: 'g1', kind: 'group', path: '/messages/group/g1', title: 'Qrup <i>', line: 'Qrup', unread: 0);

Future<BrowserPageView> show(
  WidgetTester t, {
  List<BrowserChatRow> rows = const [],
  bool ready = true,
  bool failed = false,
  bool searching = false,
  AsyncValue<List<UserHit>>? people,
  String? opening,
  List<String>? log,
}) async {
  await t.pumpWidget(ProviderScope(
    overrides: [
      publicProfileProvider.overrideWith((ref, id) async => id == 'nobody'
          ? null
          : PublicProfile(id: id, fullName: id == 'u1' ? '<img src=x onerror=alert(1)>' : 'Əli Vəliyev', avatarUrl: photo, isVerified: id == 'u1')),
      blockedMeIdsProvider.overrideWith((ref) async => {'u2'}),
      isUserOnlineProvider.overrideWith((ref, id) => id != 'u3'),
    ],
    child: MaterialApp(
      home: BrowserChatsPage(
        strings: az,
        rows: rows,
        ready: ready,
        failed: failed,
        searching: searching,
        people: people,
        opening: opening,
        onPerson: (u) => log?.add('person ${u.id}'),
        onDelete: (r) async => log?.add('delete ${r.kind} ${r.targetId}'),
        onHold: (r) async => log?.add('hold ${r.kind} ${r.targetId}'),
        onRefresh: () async => log?.add('refresh'),
      ),
    ),
  ));
  await t.pump();
  return t.widget<BrowserPageView>(find.byType(BrowserPageView));
}

void main() {
  testWidgets('the rows: the same order, names, marks and counts; typed text is only text', (t) async {
    final v = await show(t, rows: [chat('u1', unread: 120, fav: true), group, chat('u2', unread: 3), chat('u3'), chat('nobody')]);
    expect(v.blocks.map((b) => b.key), ['row-direct-u1', 'row-group-g1', 'row-direct-u2', 'row-direct-u3', 'row-direct-nobody']);
    final [a, g, b, c, n] = [for (final x in v.blocks) x.html];
    expect(a, allOf(contains('&lt;img src=x'), isNot(contains('<img src=x')), contains('Gəncə &lt;b&gt;'), contains('>99+<')));
    expect(a, allOf(contains('var(--bl)'), contains('${Icons.favorite.codePoint}'), contains('cdot yes'), contains('avatars/u/a.jpg')));
    expect(g, allOf(contains('Qrup &lt;i&gt;'), contains('cgrp'), isNot(contains('cface')), isNot(contains('cbd'))));
    // Blocked by him (0136): no picture, no presence.
    expect(b, allOf(contains('>3<'), isNot(contains('avatars/')), isNot(contains('cdot yes'))));
    expect(c, allOf(isNot(contains('cbd')), contains('avatars/'), isNot(contains('cdot yes'))));
    expect(n, contains('Şəxsi söhbət'));
  });

  testWidgets('pulled aside / held asks about that very chat; a refresh is there', (t) async {
    final log = <String>[];
    final v = await show(t, rows: [chat('u1'), group], log: log);
    await v.onSwipe!('group-g1');
    v.onHold!('direct-u1');
    await v.onSwipe!('direct-gone');
    await v.onRefresh!();
    expect(log, ['delete group g1', 'hold direct u1', 'refresh']);
    for (final b in v.blocks) {
      expect(b.html, contains('data-sw="${b.key.substring(4)}"'));
    }
  });

  testWidgets('waiting, nothing, an error, the people search', (t) async {
    var v = await show(t, ready: false);
    expect(v.blocks.single.key, 'wait');
    v = await show(t);
    expect(v.blocks.single.html, contains(az.t('messages_empty_title')));
    v = await show(t, failed: true);
    expect(v.blocks.single.html, contains(az.t('home_error_loading')));
    final log = <String>[];
    const hits = [UserHit(id: 'p1', fullName: 'A <u>', role: 'carrier'), UserHit(id: 'p2', fullName: 'B')];
    v = await show(t, searching: true, people: const AsyncData(hits), opening: 'p2', log: log);
    expect(v.blocks.map((b) => b.key), ['people', 'p-p1', 'p-p2']);
    expect(v.blocks[1].html, allOf(contains('A &lt;u&gt;'), contains(az.t('role_label_carrier')), isNot(contains('cspin'))));
    expect(v.blocks[2].html, allOf(contains('cspin'), contains(' one')));
    v.onTap('person', 'p1');
    expect(log, ['person p1']);
    v = await show(t, searching: true, people: const AsyncData([]));
    expect(v.blocks.last.html, contains(az.t('chat_search_nobody')));
  });

  test('only with the admin\'s switch and only on the phone; the classic list stays', () {
    final s = src('lib/features/chat/presentation/conversations_screen.dart');
    expect(s, contains('!isDesktopLayout(context) && ref.watch(browserLoadsOnProvider)'));
    expect(s, contains("import 'browser_chats/browser_chats_page.dart' deferred as browser;"));
    expect(s, allOf(contains(': RefreshIndicator('), contains('_LazyList('), contains('Dismissible(')));
  });

  test('its class names are its own (the shared look also has short ones)', () {
    final shared = src('lib/features/cargo/presentation/browser_loads/browser_loads_html.dart');
    for (final m in RegExp(r'\.cht \.(\w+)').allMatches(chatsPageCss)) {
      final c = m.group(1)!;
      if (const {'dayroad', 'road', 'sky', 'in', 'av', 'ic', 'wait'}.contains(c)) continue;
      expect(shared, isNot(contains('.blp .$c{')), reason: c);
    }
  });
}
