// App Store / Google Play, stage 1 (owner, 26.12.2026): legal pages, consent
// at registration, "Şikayət et" on a person / message, the word filter
// (SQL 0160) and "Hesabı sil" erasing the content (SQL 0161).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/constants/app_constants.dart';
import 'package:freightlink/core/legal/legal_links.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/core/localization/locale_controller.dart';
import 'package:freightlink/features/auth/data/own_files_eraser.dart';
import 'package:freightlink/features/auth/presentation/register_screen.dart';
import 'package:freightlink/features/reports/report_user.dart';

const _langs = ['az', 'tr', 'en', 'ru', 'ka', 'zh'];
String _src(String p) => File(p).readAsStringSync();
AppStrings _s(String l) => AppStrings((jsonDecode(_src('assets/i18n/$l.json')) as Map).map((k, v) => MapEntry('$k', '$v')));

void main() {
  test('the three legal pages: all six languages, the store name, the address the app opens', () {
    for (final f in ['privacy', 'terms', 'delete-account']) {
      final html = _src('web/$f.html');
      for (final l in _langs) {
        expect(html, contains('<section id="$l" lang="$l">'), reason: '$f $l');
        expect(html, contains('href="#$l"'), reason: '$f $l');
      }
      expect('Tirlink)'.allMatches(html).length + 'Tirlink）'.allMatches(html).length, greaterThanOrEqualTo(6), reason: f);
      expect(html, contains('mailto:tirlink.az@gmail.com'));
      expect(html.contains('FreightLink'), isFalse);
      // Without JavaScript every language is simply shown.
      expect(html, contains('html.js section { display: none;'));
    }
    expect('${LegalPage.terms.uri('ru')}', 'https://tirlink.app/terms.html#ru');
    expect('${LegalPage.privacy.uri('az')}', 'https://tirlink.app/privacy.html#az');
  });

  test('texts in all six languages; both links in the sentences', () {
    for (final l in _langs) {
      final m = jsonDecode(_src('assets/i18n/$l.json')) as Map<String, dynamic>;
      for (final k in ['settings_terms', 'legal_agree_required', 'rpt_user', 'rpt_msg', 'rpt_sub', for (final r in kUserReportReasons) userReportReasonKey(r)]) {
        expect((m[k] as String?)?.isNotEmpty, isTrue, reason: '$l $k');
      }
      for (final k in ['legal_agree', 'legal_continue']) {
        expect(m[k], allOf(contains('{terms}'), contains('{privacy}')), reason: '$l $k');
      }
    }
  });

  testWidgets('registration is not sent until the terms are accepted; the box never overflows', (t) async {
    for (final l in _langs) {
      t.view.physicalSize = const Size(320, 1600);
      t.view.devicePixelRatio = 1;
      await t.pumpWidget(ProviderScope(
        key: ValueKey(l),
        overrides: [stringsProvider.overrideWithValue(_s(l))],
        child: MediaQuery(
          data: const MediaQueryData(size: Size(320, 1600), textScaler: TextScaler.linear(1.25)),
          child: MaterialApp(useInheritedMediaQuery: true, home: const RegisterScreen(role: AppConstants.roleCarrier)),
        ),
      ));
      await t.pump();
      expect(t.widget<Checkbox>(find.byKey(const ValueKey('register-agree'))).value, isFalse, reason: 'never ticked beforehand');
      await t.ensureVisible(find.byType(FilledButton).last);
      await t.tap(find.byType(FilledButton).last);
      await t.pump();
      expect(find.byKey(const ValueKey('register-agree-error')), findsOneWidget, reason: l);
      await t.ensureVisible(find.byKey(const ValueKey('register-agree')));
      await t.tap(find.byKey(const ValueKey('register-agree')));
      await t.pump();
      expect(find.byKey(const ValueKey('register-agree-error')), findsNothing);
      final links = <String>[];
      t.widget<Text>(find.descendant(of: find.byType(LegalText), matching: find.byType(Text))).textSpan!.visitChildren((x) {
        if (x is TextSpan && x.recognizer is TapGestureRecognizer) links.add(x.text!);
        return true;
      });
      expect(links, hasLength(2), reason: l);
      expect(t.takeException(), isNull, reason: l);
    }
    addTearDown(t.view.reset);
  });

  test('a complaint names the person; the message is quoted for the admin', () {
    expect(userReportRow(userId: 'u', reason: 'Spam'), {'target_type': 'user', 'target_id': 'u', 'reason': 'Spam', 'details': null});
    final r = userReportRow(userId: 'u', reason: 'x', details: ' pis ', messageId: 'm1', messageText: 'salam');
    expect(r['details'], 'pis\nMesaj: «salam»\nMesaj ID: m1');
    expect(userReportRow(userId: 'u', reason: 'x', messageId: 'm1')['details'], contains('(fayl / şəkil)'));
    expect('${userReportRow(userId: 'u', reason: 'x', messageId: 'm', messageText: 'a' * 4000)['details']}'.length, lessThan(560));
  });

  test('an ad is reported as its owner\'s with its link, a TIR park as itself (owner, 31.12.2026)', () {
    final ad = userReportRow(userId: 'u', reason: 'Spam', details: ' saxta ', about: reportAbout('Elan', 'Bakı → İstanbul', '/trucks/t1'));
    expect(ad['target_type'], 'user');
    expect(ad['target_id'], 'u');
    expect(ad['details'], 'saxta\nElan: Bakı → İstanbul\nhttps://tirlink.app/#/trucks/t1');
    final park = userReportRow(userId: 'p1', reason: 'x', targetType: 'other', about: reportAbout('TIR parkı', 'Utep', '/tirpark/p/p1'));
    expect(park['target_type'], 'other', reason: 'allowed by reports_target_type_check since 0012');
    expect(park['target_id'], 'p1');
    expect(park['details'], contains('https://tirlink.app/#/tirpark/p/p1'));
  });

  testWidgets('the complaint window: reasons, cancel sends nothing', (t) async {
    await t.pumpWidget(MaterialApp(
      home: Builder(
        builder: (c) => Scaffold(
          body: TextButton(onPressed: () => reportUser(context: c, strings: _s('az'), userId: 'u'), child: const Text('go')),
        ),
      ),
    ));
    await t.tap(find.text('go'));
    await t.pumpAndSettle();
    expect(find.text('Bu istifadəçi barədə şikayət'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('report-reason-fraud')));
    await t.pump();
    await t.tap(find.text(_s('az').t('common_cancel')));
    await t.pumpAndSettle(const Duration(seconds: 2));
    expect(find.byKey(const ValueKey('report-user-dialog')), findsNothing);
    expect(t.takeException(), isNull);
  });

  test('"Şikayət et" stands on profiles and on others\' messages, never on one\'s own', () {
    final p = _src('lib/features/ads/presentation/public_profile_screen.dart');
    expect("ValueKey('profile-report')".allMatches(p).length, 2, reason: 'the normal page and the empty one of a blocker');
    final m = _src('lib/features/chat/presentation/widgets/message_actions.dart');
    expect(m, contains("if (!isMine && !isDeleted && (senderId ?? '').isNotEmpty)"));
    for (final f in ['conversation_thread_screen', 'group_thread_screen']) {
      expect(_src('lib/features/chat/presentation/$f.dart'), contains('senderId: m.senderId,'), reason: f);
    }
  });

  test('"Hesabı sil" removes only his own pictures', () {
    expect(ownFileErasable('avatars', 'avatar'), isTrue);
    expect(ownFileErasable('profile-media', 'covers/x.jpg'), isTrue);
    expect(ownFileErasable('profile-media', 'tirpark/p1/1.jpg'), isFalse, reason: 'the park keeps its pictures');
    expect(ownFileErasable('market-photos', '123.jpg'), isTrue);
    expect(ownFileErasable('market-photos', 'logo_home_1.png'), isFalse, reason: 'the site\'s logo');
    expect(ownFileErasable('market-photos', 'hero_1.jpg'), isFalse, reason: 'a page banner');
    final d = _src('lib/features/auth/presentation/profile_screen.dart');
    expect(d.indexOf("rpc('delete_my_account'"), lessThan(d.indexOf('await eraseOwnFiles(')), reason: 'nothing is lost if the server refuses');
  });

  test('SQL 0160 / 0161: running them changes no row', () {
    final f = _src('supabase/migrations/0160_text_filter.sql').toLowerCase();
    for (final bad in ['drop table', 'truncate', 'delete from', 'update public.']) {
      expect(f.contains(bad), isFalse, reason: bad);
    }
    expect(f, contains('revoke all on public.blocked_words from public, anon, authenticated'));
    expect(f, contains('exception when others then'), reason: 'the filter never stops a message');
    final e = _src('supabase/migrations/0161_account_delete_erase.sql');
    final outside = e.replaceAll(RegExp(r'\$\$[\s\S]*?\$\$'), '').replaceAll(RegExp(r'--.*'), '').toLowerCase();
    for (final bad in ['delete from', 'update ', 'truncate', 'drop ']) {
      expect(outside.contains(bad), isFalse, reason: bad);
    }
    expect(RegExp(r'delete from (messages|conversations|users|group_messages)\b').hasMatch(e), isFalse);
    expect(e, contains('revoke all on function public._erase_user_content(uuid) from public, anon, authenticated'));
  });
}
