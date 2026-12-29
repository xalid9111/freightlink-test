// UTEP Reklam — "Hər gün əlavə" + "Bazar bonusu" (owner, 05.12.2026, approved
// mockup, SQL 0150): the account grows 13 → 16 → 19, stays in the kassa until
// the Baş admin presses "Ödənildi" (asked first); the Baş admin's page shows
// "Ümumi kassa" and "İşçi maaşları" on top; the worker sees "Mənim hesabım".
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/core/localization/locale_controller.dart';
import 'package:freightlink/features/adbiz/domain/adbiz_models.dart';
import 'package:freightlink/features/auth/presentation/providers/auth_providers.dart';
import 'package:freightlink/repositories/profile_repository.dart';
import 'package:freightlink/features/adbiz/presentation/adbiz_bonus_ribbon.dart';
import 'package:freightlink/features/adbiz/presentation/adbiz_kassa.dart';
import 'package:freightlink/features/adbiz/presentation/adbiz_providers.dart';
import 'package:freightlink/features/adbiz/presentation/adbiz_salary.dart';

const _s = AppStrings({});

final _bonus = AdbizBonus.fromJson({
  'user_id': 'w1', 'balance': 19, 'weekday': 20, 'sunday': 10, 'extra': 3, 'sunday_bonus': true,
  'salary_today': 20, 'salary_taken': true,
  'days': [
    {'date': '2026-12-06', 'extra': 3, 'sunday': 10},
    {'date': '2026-12-07', 'extra': 3, 'sunday': 0},
    {'date': '2026-12-08', 'extra': '3.00', 'sunday': 0},
  ],
  'last_payout': {'amount': 75, 'through': '2026-11-30', 'paid_at': '2026-11-30T18:00:00Z'},
});

final _kassa = AdbizKassa.fromJson({
  'rows': [
    {'user_id': 'w1', 'name': 'Elvin', 'cash': 100, 'expenses': 0, 'salary': 20, 'amount': 80, 'weekday': 20, 'sunday': 10,
     'extra': 3, 'sunday_bonus': true, 'bonus_balance': 16},
    // A rate saved before 0150: Sunday's own pay, nothing in the account.
    {'user_id': 'w2', 'name': 'Nicat', 'cash': 50, 'expenses': 0, 'salary': 20, 'amount': 30, 'weekday': 20, 'sunday': 10},
  ],
  'history': [],
});

Widget _host(Widget child, {List<Override> overrides = const []}) => ProviderScope(
      key: UniqueKey(),
      overrides: overrides,
      child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child))),
    );

String _text(WidgetTester t, String key) => t.widget<Text>(find.byKey(ValueKey(key))).data!;

void main() {
  test('the owner\'s example: 13 → 16 → 19, newest first', () {
    expect(_bonus.balance, 19);
    expect([for (final r in _bonus.running) r.$2], [19, 16, 13]);
    expect(_bonus.extraDays, 3);
    expect(_bonus.extraSum, 9);
    expect(_bonus.sundayDays, 1);
    expect(_bonus.sundaySum, 10);
    expect(_bonus.lastPaidAmount, 75);
  });

  test('a row without 0150 keys reads as nothing set', () {
    final r = _kassa.rows.last;
    expect(r.sundayBonus, isFalse);
    expect(r.extra, 0);
    expect(r.bonusBalance, 0);
    expect(_kassa.rows.first.bonusBalance, 16);
  });

  testWidgets('İşçi maaşları: daily, Sunday bonus, extra, the account; Ödənildi only with money', (t) async {
    await t.binding.setSurfaceSize(const Size(360, 1200));
    final edited = <String>[], paid = <String>[];
    await t.pumpWidget(_host(AdbizSalaryCard(
      s: _s,
      kassa: _kassa,
      company: 'Neuro Reklam',
      onEdit: (r) => edited.add(r.userId),
      onPay: (r) => paid.add(r.userId),
    )));
    expect(find.text('Neuro Reklam'), findsOneWidget);
    expect(_text(t, 'adb-bonus-balance-w1'), '16 AZN');
    expect(find.textContaining('+3 AZN', findRichText: true), findsOneWidget);
    expect(find.textContaining('+10 AZN', findRichText: true), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('adb-bonus-pay-w1')));
    await t.tap(find.byKey(const ValueKey('adb-bonus-pay-w2')));
    await t.tap(find.byKey(const ValueKey('adb-salary-edit-w2')));
    expect(paid, ['w1'], reason: 'nothing in the account = the button is off');
    expect(edited, ['w2']);
    expect(t.takeException(), isNull);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('Mənim hesabım: today, the big amount, the parts, the last days', (t) async {
    await t.binding.setSurfaceSize(const Size(360, 1400));
    await t.pumpWidget(ProviderScope(
      overrides: [stringsProvider.overrideWithValue(_s), adbizBonusProvider.overrideWith((ref, id) async => _bonus)],
      child: const MaterialApp(home: AdbizAccountScreen()),
    ));
    await t.pump();
    await t.pump();
    expect(_text(t, 'adb-account-amount'), '19 AZN');
    expect(_text(t, 'adb-account-taken'), 'adb_daily_taken');
    expect(find.text('06.12.2026'), findsOneWidget);
    expect(find.text('13 AZN'), findsOneWidget);
    expect(find.text('16 AZN'), findsOneWidget);
    expect(find.text('+10 +3'), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-account-last-paid')), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('the worker\'s own card (0151): name in capitals, Hesabda yığılıb = owed + account, bonus ribbon', (t) async {
    final me = [
      currentUserIdProvider.overrideWithValue('w1'),
      publicProfileProvider.overrideWith((ref, id) async => const PublicProfile(id: 'w1', fullName: 'Fəxri Abıyev')),
    ];
    final withBonus = AdbizBonus.fromJson({
      'balance': 19, 'sunday_bonus': true, 'days': [], 'admin_open': 100, 'admin_taken': 0,
    });
    await t.pumpWidget(_host(const AdbizMyAccountCard(s: _s), overrides: [
      ...me,
      adbizMyKassaProvider.overrideWith((ref) async => const AdbizMyKassa(amount: 50, salaryToday: 20, salaryTaken: false, owed: 40, owedDays: 2)),
      adbizBonusProvider.overrideWith((ref, id) async => withBonus),
    ]));
    await t.pump();
    await t.pump();
    expect(_text(t, 'adb-my-name'), 'Fəxri Abıyev'.toUpperCase());
    expect(_text(t, 'adb-my-bonus-amount'), '59', reason: '40 not taken + 19 account');
    expect(find.descendant(of: find.byKey(const ValueKey('adb-my-bonus-ribbon')), matching: find.text('100 AZN')), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-my-bonus-take')), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-my-photo')), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-my-warning')), findsOneWidget);

    // No bonus set: no ribbon, no "Bonusu götür"; before 0150 the account counts 0.
    await t.pumpWidget(_host(const AdbizMyAccountCard(s: _s), overrides: [
      ...me,
      adbizMyKassaProvider.overrideWith((ref) async => const AdbizMyKassa(amount: 50, salaryToday: 20, salaryTaken: false)),
      adbizBonusProvider.overrideWith((ref, id) async => null),
    ]));
    await t.pump();
    await t.pump();
    expect(find.byKey(const ValueKey('adb-my-bonus-ribbon')), findsNothing);
    expect(find.byKey(const ValueKey('adb-my-bonus-take')), findsNothing);
    expect(_text(t, 'adb-my-bonus-amount'), '0');

    // Before 0145: hidden.
    await t.pumpWidget(_host(const AdbizMyAccountCard(s: _s), overrides: [
      ...me,
      adbizMyKassaProvider.overrideWith((ref) async => null),
      adbizBonusProvider.overrideWith((ref, id) async => null),
    ]));
    await t.pump();
    expect(find.byKey(const ValueKey('adb-my-account-card')), findsNothing);
  });

  testWidgets('İşçi maaşları: 🎁 Bonus for every worker, "Bonusu sil" only for an open one', (t) async {
    final k = AdbizKassa.fromJson({
      'rows': [
        {'user_id': 'w1', 'name': 'Elvin', 'amount': 80, 'admin_open': 100},
        {'user_id': 'w2', 'name': 'Nicat', 'amount': 30},
      ],
      'history': [],
    });
    final hit = <String>[];
    await t.pumpWidget(_host(AdbizSalaryCard(
        s: _s,
        kassa: k,
        onEdit: (_) {},
        onPay: (_) {},
        onBonus: (r) => hit.add('set ${r.userId}'),
        onBonusRemove: (r) => hit.add('remove ${r.userId}'))));
    expect(find.byKey(const ValueKey('adb-admin-bonus-w1')), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-admin-bonus-w2')), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-admin-bonus-open-w1')), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-admin-bonus-remove-w2')), findsNothing);
    await t.tap(find.byKey(const ValueKey('adb-admin-bonus-remove-w1')));
    await t.tap(find.byKey(const ValueKey('adb-admin-bonus-w2')));
    expect(hit, ['remove w1', 'set w2']);
  });

  test('0151 keys read; old rows mean "no bonus"', () {
    expect(AdbizKassa.fromJson({'rows': [{'user_id': 'a', 'admin_open': '25.50'}], 'history': []}).rows.single.adminOpen, 25.5);
    expect(_kassa.rows.first.adminOpen, isNull);
    expect(_bonus.adminOpen, isNull);
    expect(_bonus.adminTaken, 0);
  });

  test('wired: the Baş admin page on top, the panel keeps its cards, the route, SQL 0150 safe', () {
    final admin = File('lib/features/adbiz/presentation/adbiz_admin_screen.dart').readAsStringSync();
    expect(admin.indexOf('..._money(s, c'), lessThan(admin.indexOf("adb_companies")), reason: 'kassa + salaries above the companies');
    expect(admin, contains('AdbizKassaCard('));
    expect(admin, contains('AdbizSalaryCard('));
    final panel = File('lib/features/adbiz/presentation/adbiz_company_screen.dart').readAsStringSync();
    expect(panel, contains('AdbizKassaCard(s: s, kassa: kassa)'));
    // One list for both pages' menus (28.12.2026): only the Baş admin's has it.
    expect(panel, contains(RegExp(r"if \([^\n]*chief[^\n]*\) \('salary', s\.t\(")));
    expect(File('lib/core/router/app_router.dart').readAsStringSync(), contains("path: 'account'"));
    final q = File('supabase/migrations/0150_ad_business_salary_bonus.sql').readAsStringSync().toLowerCase();
    for (final bad in ['drop table', 'truncate', 'delete from']) {
      expect(q, isNot(contains(bad)), reason: bad);
    }
    expect(q, contains('if not coalesce(public.is_chief_admin(), false) then'), reason: 'only the Baş admin pays / sets');
    expect(File('supabase/tests/local/run_local.sh').readAsStringSync(), contains('182_ad_business_salary_bonus.sql'));
  });

  test('the bonus ribbon draws the owner\'s SVG shapes where the file has them', () {
    // Boundaries measured in the owner's file (CorelDRAW units, moved by -12640 / -8720).
    final frame = adbizSvgPath('M20491.95 9402.21l-5784.31 0c-302.09,0 -549.29,248.68 -549.29,552.58l0 1350.76c0,303.9 247.18,552.58 549.29,552.58l5784.31 0 0 -2455.92z',
            dx: -12640, dy: -8720)
        .getBounds();
    expect(frame.left, closeTo(1518, 2));
    expect(frame.top, closeTo(682, 2));
    expect(frame.right, closeTo(7852, 2));
    expect(frame.bottom, closeTo(3138, 2));
  });

  testWidgets('the bonus ribbon: amount, BONUS, the take button works', (t) async {
    var taken = 0;
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Center(
                child: AdbizBonusRibbon(amount: '100 AZN', bonusWord: 'BONUS', takeLabel: 'Bonusu götür', onTake: () => taken++)))));
    expect(find.text('100 AZN'), findsOneWidget);
    expect(find.text('BONUS'), findsOneWidget);
    expect(t.getSize(find.byKey(const ValueKey('adb-my-bonus-ribbon'))).width, 157);
    await t.tap(find.byKey(const ValueKey('adb-my-bonus-take')));
    expect(taken, 1);
    expect(t.takeException(), isNull);
  });
}
