import 'package:flutter/services.dart';
// Mesajlar on the phone's design (owner's picture, 14.12.2026): the tabs
// Şəxsi · TIR Bazarı · Mağaza/Servis · Yüklər (a red count on a tab with
// unread messages), every chat as a round picture over a capsule; an ad's
// chat (0155) goes to TIR Bazarı, a page's chat (0100) to Mağaza/Servis, a
// load's chat to Yüklər, the rest (and groups) to Şəxsi.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/features/chat/presentation/chat_list_logic.dart';
import 'package:freightlink/features/chat/presentation/conversations_design.dart';
import 'package:freightlink/models/message_model.dart';

String src(String p) => File(p).readAsStringSync();
AppStrings lang(String l) => AppStrings(Map<String, String>.from(jsonDecode(src('assets/i18n/$l.json')) as Map));

void main() {
  test('which tab a chat goes to', () {
    expect(chatTabOf(market: true, servicePage: false, load: false), ChatTab.market);
    expect(chatTabOf(market: false, servicePage: true, load: false), ChatTab.service);
    expect(chatTabOf(market: false, servicePage: false, load: true), ChatTab.loads);
    expect(chatTabOf(market: false, servicePage: false, load: false), ChatTab.direct);
  });

  test('an ad chat (0155) is read from the server row', () {
    final c = ConversationModel.fromJson({
      'id': 'c1',
      'cargo_owner_id': 'a',
      'carrier_user_id': 'b',
      'market_listing_id': 'l1',
      'market_title': 'Volvo FH 500 — 2018',
    });
    expect(c.isMarketChat, isTrue);
    expect(c.isPageChat, isTrue);
    final d = ConversationModel.fromJson({'id': 'c2', 'cargo_owner_id': 'a', 'carrier_user_id': 'b'});
    expect(d.isMarketChat, isFalse);
    expect(d.isPageChat, isFalse);
  });

  for (final l in ['az', 'tr', 'en', 'ru', 'ka', 'zh']) {
    for (final scale in [1.0, 1.25]) {
      testWidgets('tabs + a chat row $l × $scale on 320 pt: no overflow', (t) async {
        final s = lang(l);
        ChatTab? picked;
        await t.pumpWidget(MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(size: const Size(320, 800), textScaler: TextScaler.linear(scale)),
            child: Scaffold(
              body: SizedBox(
                width: 296,
                child: Column(children: [
                  ChatTabsBar(s: s, tab: ChatTab.direct, unread: const {ChatTab.loads: 3}, onTab: (v) => picked = v),
                  const SizedBox(height: 20),
                  ChatDesignRow(
                    avatar: const CircleAvatar(radius: 27),
                    title: const Text('Teymur Manafov Teymur Manafov', maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: s.t('chat_direct'),
                    onTap: () {},
                  ),
                ]),
              ),
            ),
          ),
        ));
        expect(t.takeException(), isNull);
        expect(find.byKey(const ValueKey('msg-tab-count-loads')), findsOneWidget);
        expect(find.byKey(const ValueKey('msg-tab-count-direct')), findsNothing);
        await t.tap(find.byKey(const ValueKey('msg-tab-market')));
        expect(picked, ChatTab.market);
      });
    }
  }

  test('wired: the design only on the list page; ads open their own chat; old chats untouched', () {
    final screen = src('lib/features/chat/presentation/conversations_screen.dart');
    expect(screen, contains('final design = RailDesign.of(context) && rail > 0;'));
    expect(screen, contains('if (design && tab != _tab) continue;'));
    expect(screen, contains('if (design && _tab != ChatTab.direct) continue;'));
    // Mesajlar's list only (Profil joined later, 14.12.2026).
    expect(src('lib/core/router/side_rail_nav.dart'), contains("const Set<String> kRailDesignedPaths = {'/tirpark', '/services', '/messages', '/profile'};"));
    expect(src('lib/features/market/presentation/market_detail_screen.dart'), contains('openMarketAd(l.id, l.ownerId)'));
    final sql = src('supabase/migrations/0155_market_chat_context.sql');
    expect(sql, isNot(contains('drop table')));
    expect(sql, isNot(contains('delete from')));
    expect(sql, contains('and c.market_listing_id is null and c.market_title is null'));
  });

  // The owner's text sizes with the app's real font: the two lines of a row
  // never overflow (a preview showed a 2 pt overflow at normal size).
  for (final sc in [0.9, 1.0, 1.08, 1.15, 1.25]) {
    testWidgets('ChatDesignRow real font, text size $sc: no overflow', (t) async {
      final l = FontLoader('FreightLinkSans');
      l.addFont(Future.value(ByteData.view(File('assets/fonts/FreightLinkSans-Regular.ttf').readAsBytesSync().buffer)));
      await l.load();
      await t.pumpWidget(MaterialApp(
          theme: ThemeData(fontFamily: 'FreightLinkSans'),
          home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(sc)),
              child: Scaffold(
                  body: Center(
                      child: SizedBox(
                          width: 320,
                          child: ChatDesignRow(
                              avatar: const SizedBox(),
                              title: const Row(children: [Text('Teymur', style: TextStyle(fontSize: 17)), Icon(Icons.verified, size: 16)]),
                              subtitle: 'Şəxsi söhbət',
                              onTap: () {})))))));
      expect(t.takeException(), isNull);
    });
  }

  // Owner's iPhone, 14.12.2026: inside the swipe-to-delete (Dismissible with
  // a background = a Stack with a loose width) the row shrank to the picture
  // and the capsule with the name and the message was gone.
  testWidgets('a chat row inside swipe-to-delete keeps the whole width', (t) async {
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ListView(padding: const EdgeInsets.fromLTRB(70, 10, 14, 10), children: [
      Dismissible(
          key: const ValueKey('d'),
          direction: DismissDirection.endToStart,
          background: Container(color: Colors.red),
          child: ChatDesignRow(
              key: const ValueKey('row'),
              avatar: const CircleAvatar(radius: 27),
              title: const Text('Ad Soyad'),
              subtitle: 'Bakı → İstanbul',
              onTap: () {})),
    ]))));
    expect(t.takeException(), isNull);
    expect(t.getSize(find.byKey(const ValueKey('row'))).width, 800 - 70 - 14);
    expect(find.text('Ad Soyad').hitTestable(), findsOneWidget);
  });
}
