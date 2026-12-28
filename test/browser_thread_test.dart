// The inside of a chat on a page the phone's own browser scrolls (owner,
// 28.12.2026): an admin's trial behind the same switch as Yüklər.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/features/cargo/presentation/browser_loads/browser_view_stub.dart';
import 'package:freightlink/features/chat/presentation/browser_thread/browser_thread_html.dart';
import 'package:freightlink/features/chat/presentation/browser_thread/browser_thread_page.dart';
import 'package:freightlink/features/chat/presentation/browser_thread/browser_thread_part.dart';
import 'package:freightlink/features/chat/presentation/providers/chat_providers.dart';
import 'package:freightlink/models/message_model.dart';
import 'package:freightlink/repositories/profile_repository.dart';

String src(String p) => File(p).readAsStringSync();
final az = AppStrings(Map<String, String>.from(jsonDecode(src('assets/i18n/az.json')) as Map));
final t0 = DateTime(2026, 12, 28, 14, 5);

ThreadMessage msg(String id, {String? text, bool mine = false, bool deleted = false, bool read = false, String? type, bool sender = false}) => ThreadMessage(
      MessageModel(
        id: id,
        conversationId: 'c',
        senderId: mine ? 'me' : 'u1',
        receiverId: '',
        message: text,
        createdAt: t0,
        readAt: read ? t0 : null,
        attachmentPath: type == null ? null : 'x/$id',
        attachmentType: type,
        attachmentName: type == null ? null : 'Sənəd <b>.pdf',
        attachmentSize: 1258291,
        audioDurationMs: 65000,
      ),
      mine: mine,
      deleted: deleted,
      showSender: sender,
    );

Future<BrowserPageView> show(WidgetTester t, List<ThreadRow> rows,
    {bool group = false, bool hasOlder = false, List<String> incoming = const [], List<String>? log}) async {
  await t.pumpWidget(ProviderScope(
    overrides: [
      publicProfileProvider.overrideWith((ref, id) async => PublicProfile(id: id, fullName: 'Əli <i>')),
      attachmentUrlProvider.overrideWith((ref, path) async => path.contains('bad') ? throw StateError('x') : 'https://x.supabase.co/s/$path?token=a&b=1'),
    ],
    child: MaterialApp(
      home: BrowserThreadPage(
        strings: az,
        rows: rows,
        group: group,
        hasOlder: hasOlder,
        onOlder: () => log?.add('older'),
        incoming: incoming,
        onTopic: (id) => log?.add('topic $id'),
        onHold: (r) => log?.add('hold ${r.message.id}'),
      ),
    ),
  ));
  await t.pump();
  return t.widget<BrowserPageView>(find.byType(BrowserPageView));
}

BrowserPageView view(WidgetTester t) => t.widget<BrowserPageView>(find.byType(BrowserPageView));

void main() {
  testWidgets('words are only words; links, time, ticks and a deleted message as in the classic chat', (t) async {
    final v = await show(t, [
      ThreadDay(t0),
      const ThreadTopic(id: 'c1', label: 'Bakı <b>', isLoad: true, selected: true),
      msg('a', text: '<img src=x onerror=alert(1)>'),
      msg('b', text: 'Bax: https://tirlink.app/#/cargo/12.', mine: true, read: true),
      msg('c', text: 'gizli', mine: true, deleted: true),
      msg('d', text: 'ok', mine: true),
    ]);
    expect(v.blocks.map((b) => b.key), ['d-2026-12-28', 't-a', 'm-a', 'm-b', 'm-c', 'm-d']);
    final [_, topic, a, b, c, d] = [for (final x in v.blocks) x.html];
    expect(topic, allOf(contains('Bakı &lt;b&gt;'), contains(' on"'), contains('data-v="c1"')));
    expect(a, allOf(contains('&lt;img src=x'), isNot(contains('<img')), contains('14:05'), isNot(contains(' me'))));
    expect(b, allOf(contains('data-v="https://tirlink.app/#/cargo/12"'), contains('</u>.'), contains('var(--crt)'), contains('mb me')));
    expect(c, allOf(contains(az.t('chat_message_deleted')), isNot(contains('gizli')), isNot(contains('${Icons.done.codePoint}'))));
    expect(d, allOf(contains('${Icons.done.codePoint}'), isNot(contains('var(--crt)'))));
  });

  testWidgets('photo, voice, file and place; what cannot be read is a file row / words', (t) async {
    final v = await show(t, [
      msg('p', type: 'image'),
      msg('v', type: 'audio'),
      msg('f', type: 'file'),
      msg('bad1', type: 'image'),
      msg('bad2', type: 'audio'),
      msg('l', text: '📍 https://maps.google.com/?q=40.412300,49.812300'),
    ]);
    final [p, a, f, b1, b2, l] = [for (final x in v.blocks) x.html];
    expect(p, allOf(contains('src="https://x.supabase.co/s/x/p?token=a&amp;b=1"'), contains('Sənəd &lt;b&gt;.pdf')));
    expect(a, allOf(contains('data-a="voice"'), contains('1:05'), contains('data-fill="v"')));
    expect(f, allOf(contains('1.2 MB'), contains('data-a="file"')));
    expect(b1, allOf(contains('mfil'), isNot(contains('<img')), isNot(contains('data-a="file"'))));
    expect(b2, contains(az.t('chat_voice_message')));
    expect(l, allOf(contains('40.41230, 49.81230'), contains(az.t('chat_location')), isNot(contains('maps.google'))));
  });

  testWidgets('a group: the sender over his message, no ticks', (t) async {
    final v = await show(t, group: true, [msg('a', text: 'x', sender: true), msg('b', text: 'y', mine: true, read: true)]);
    expect(v.blocks[0].html, allOf(contains('Əli &lt;i&gt;'), contains('data-a="user" data-v="u1"')));
    expect(v.blocks[1].html, allOf(contains('mb me gr'), isNot(contains('${Icons.done_all.codePoint}'))));
  });

  testWidgets('the newest first, older ones as the top comes near: the loaded ones, then the archive', (t) async {
    final log = <String>[];
    final rows = [for (var i = 0; i < 90; i++) msg('$i', text: '$i')];
    var v = await show(t, rows, hasOlder: true, log: log);
    expect(v.blocks, hasLength(BrowserThreadPage.firstRows + 1));
    expect((v.blocks.first.key, v.blocks.last.key), ('older', 'm-89'));
    v.onNearEnd();
    await t.pump();
    v = view(t);
    expect(v.blocks, hasLength(91));
    expect(log, isEmpty);
    v.onNearEnd();
    expect(log, ['older']);
    v.onHold!('5');
    v.onTap('topic', 'c9');
    expect(log, ['older', 'hold 5', 'topic c9']);
  });

  testWidgets('the box stands ready while the messages are on their way', (t) async {
    await t.pumpWidget(ProviderScope(
      child: MaterialApp(
        home: BrowserThreadPage(strings: az, rows: const [], loading: true, hasOlder: false, onOlder: () {}, incoming: const [], onHold: (_) {}),
      ),
    ));
    expect(view(t).blocks.single.html, contains('mspin'));
  });

  testWidgets('⌄ counts what came in while reading further up', (t) async {
    var v = await show(t, [msg('a', text: 'x')], incoming: ['a']);
    v.onPast!(true);
    await t.pump();
    v = await show(t, [msg('a', text: 'x'), msg('b', text: 'y')], incoming: ['a', 'b']);
    expect(v.floating, contains('<b>1</b>'));
    v.onPast!(false);
    await t.pump();
    expect(view(t).floating, isNot(contains('<b>')));
  });

  test('only with the admin\'s switch and only on the phone; the classic lists stay', () {
    for (final f in ['conversation_thread_screen', 'group_thread_screen']) {
      final s = src('lib/features/chat/presentation/$f.dart');
      expect(s, contains('!isDesktopLayout(context) && ref.watch(browserLoadsOnProvider)'));
      expect(s, allOf(contains('ListView.builder('), contains('ChatJumpToLatest('), contains('reverse: true')));
    }
    expect(src('lib/features/chat/presentation/browser_thread/browser_thread_part.dart'), contains("'browser_thread_page.dart' deferred as browser"));
  });

  test('its class names are its own; anchored to the newest message', () {
    final shared = src('lib/features/cargo/presentation/browser_loads/browser_loads_html.dart');
    for (final m in RegExp(r'\.thr \.(\w+)').allMatches(threadPageCss)) {
      final c = m.group(1)!;
      if (const {'dayroad', 'road', 'sky', 'pull', 'guard', 'scr', 'in', 'float'}.contains(c)) continue;
      expect(shared, isNot(contains('.blp .$c{')), reason: c);
    }
    expect(threadPageCss, contains('flex-direction:column-reverse'));
  });
}
