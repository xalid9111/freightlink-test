// UTEP Reklam — maaş + Kassa (owner, 04–05.12.2026; SQL 0144 / 0145): the
// owner's panel lists each worker's open kassa (a tap opens his Kassa page,
// the owner's picture: Hazırda kassada · Bugünkü hesab · daily pay ·
// tarixçə); the worker's notebook shows only his kassa amount with
// "Maaşı götürdüm" (→ "Əməkdaşlığınız üçün təşəkkürlər") and "Kassa bağlandı";
// only the Baş admin edits the weekday / Sunday salary.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/features/adbiz/domain/adbiz_models.dart';
import 'package:freightlink/features/adbiz/presentation/adbiz_kassa.dart';
import 'package:freightlink/features/adbiz/presentation/adbiz_providers.dart';

import 'list_tile_ink_hint.dart';

const _s = AppStrings({});

final _kassa = AdbizKassa.fromJson({
  'rows': [
    {'user_id': 'w1', 'name': 'Əli', 'from': '2026-12-04', 'cash': 100, 'expenses': 15, 'salary': 30, 'amount': 55, 'weekday': 20, 'sunday': 10},
    {'user_id': 'w2', 'name': 'Nur', 'from': '2026-12-04', 'cash': '40.50', 'expenses': 0, 'salary': 20, 'amount': '20.50', 'weekday': 20, 'sunday': 10},
  ],
  'history': [],
});

// The owner's picture: earlier 100, cash +180, card 80, worker −20, other −10,
// taken out 0 → 250.
final _detail = AdbizKassaDetail.fromJson({
  'user_id': 'w1', 'name': 'Fəxri Abıyev', 'amount': 250, 'previous': 100, 'cash_today': 180, 'card_today': 80,
  'salary_today': 20, 'expenses_today': 10, 'closed_today': 0, 'weekday': 20, 'sunday': 10, 'salary_taken': true,
  'history': [
    {'id': 'k1', 'user_id': 'w1', 'name': 'Fəxri Abıyev', 'from': '2026-12-01', 'through': '2026-12-03', 'amount': 120,
     'closed_at': '2026-12-03T18:00:00Z', 'closed_by_name': 'Founder'},
  ],
});

Widget _host(Widget child, {List<Override> overrides = const []}) => ProviderScope(
      key: UniqueKey(),
      overrides: overrides,
      child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child))),
    );

String _text(WidgetTester t, String key) => t.widget<Text>(find.byKey(ValueKey(key))).data!;

void main() {
  test('the panel rows and the total are read from the server answer', () {
    expect(_kassa.rows.first.amount, 55);
    expect(_kassa.rows.last.cash, 40.5);
    expect(_kassa.total, 75.5);
  });

  testWidgets('the panel card: each worker with his kassa, Cəmi kassa', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 900));
    await t.pumpWidget(_host(AdbizKassaCard(s: _s, kassa: _kassa)));
    expect(find.byKey(const ValueKey('adb-kassa-w1')), findsOneWidget);
    expect(_text(t, 'adb-kassa-amount-w1'), '55 AZN');
    expect(_text(t, 'adb-kassa-total'), '75.50 AZN');
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('Kassa page: the Baş admin taps the name → bonuses (0152); others see a plain name', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 1200));
    var taps = 0;
    await t.pumpWidget(_host(AdbizKassaView(s: _s, d: _detail, onName: () => taps++)));
    await t.tap(find.byKey(const ValueKey('adb-kassa-name')));
    expect(taps, 1);
    expect(find.textContaining('›'), findsWidgets);
    await t.pumpWidget(_host(AdbizKassaView(s: _s, d: _detail)));
    expect(t.widget<InkWell>(find.byKey(const ValueKey('adb-kassa-name'))).onTap, isNull);
    await t.binding.setSurfaceSize(null);
  });

  test('bonuses (0152): read; wired to the Baş admin only', () {
    final b = AdbizAdminBonus.fromJson({'id': 'x', 'amount': '100.00', 'set_at': '2026-12-05T10:00:00Z', 'taken_at': null});
    expect(b.amount, 100);
    expect(b.taken, isFalse);
    expect(AdbizAdminBonus.fromJson({'id': 'y', 'amount': 5, 'taken_at': '2026-12-05T11:00:00Z'}).taken, isTrue);
    final page = File('lib/features/adbiz/presentation/adbiz_kassa.dart').readAsStringSync();
    expect(page, contains('onName: chief ? () => showAdbizBonusesSheet(context, s, widget.userId, d.name) : null'));
    final sql = File('supabase/migrations/0152_ad_business_admin_bonus_edit.sql').readAsStringSync();
    expect(RegExp(r'is_chief_admin').allMatches(sql).length, 3);
    expect(sql, isNot(contains('delete from')));
    expect(sql, contains('payout_id is null'));
  });

  testWidgets('the Kassa page shows the owner\'s picture\'s account', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 1200));
    await t.pumpWidget(_host(AdbizKassaView(s: _s, d: _detail)));
    expect(_text(t, 'adb-kassa-now'), '250 AZN');
    expect(_text(t, 'adb-kassa-val-prev'), '100 AZN');
    expect(_text(t, 'adb-kassa-val-cash'), '+180 AZN');
    expect(_text(t, 'adb-kassa-val-card'), '80 AZN');
    expect(_text(t, 'adb-kassa-val-salary'), '-20 AZN');
    expect(_text(t, 'adb-kassa-val-exp'), '-10 AZN');
    expect(_text(t, 'adb-kassa-val-out'), '0 AZN');
    expect(_text(t, 'adb-kassa-end'), '250 AZN');
    expect(_text(t, 'adb-kassa-weekday'), '20 AZN');
    expect(find.text('adb_kassa_paid'), findsOneWidget);
    // previous + cash − salary − other − taken out = end.
    expect(_detail.previous + _detail.cashToday - _detail.salaryToday - _detail.expensesToday - _detail.closedToday, _detail.amount);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('history: the amount and who closed it', (t) async {
    await withoutListTileInkHint(() async {
      await t.pumpWidget(_host(AdbizKassaHistory(s: _s, history: _detail.history)));
      await t.tap(find.text('adb_kassa_history'));
      await t.pumpAndSettle();
      expect(find.text('120 AZN'), findsOneWidget);
      expect(find.text('adb_kassa_closed_by: Founder'), findsOneWidget);
    });
  });

  testWidgets('Maaş: the daily pay, the Sunday bonus and "Hər gün əlavə" are editable (0150)', (t) async {
    (double, double, double)? got;
    await t.pumpWidget(MaterialApp(
      home: Builder(
        builder: (ctx) => TextButton(
          onPressed: () async => got = await showAdbizSalaryDialog(ctx, _s, weekday: 20, sunday: 10),
          child: const Text('open'),
        ),
      ),
    ));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('adb-salary-weekday')), '25');
    await t.enterText(find.byKey(const ValueKey('adb-salary-sunday')), '12.5');
    await t.enterText(find.byKey(const ValueKey('adb-salary-extra')), '3');
    await t.tap(find.byKey(const ValueKey('adb-salary-save')));
    await t.pumpAndSettle();
    expect(got, (25.0, 12.5, 3.0));
  });

  testWidgets('the worker card: hidden before 0145, only the amount — no salary / close buttons', (t) async {
    await t.pumpWidget(_host(const AdbizMyKassaCard(s: _s), overrides: [adbizMyKassaProvider.overrideWith((ref) async => null)]));
    await t.pump();
    expect(find.byKey(const ValueKey('adb-my-kassa')), findsNothing);

    await t.pumpWidget(_host(const AdbizMyKassaCard(s: _s),
        overrides: [adbizMyKassaProvider.overrideWith((ref) async => const AdbizMyKassa(amount: 250, salaryToday: 20, salaryTaken: false))]));
    await t.pump();
    expect(_text(t, 'adb-my-kassa-amount'), '250 AZN');
    expect(find.byType(ButtonStyleButton), findsNothing, reason: 'the Baş admin closes the kassa; the salary is asked on closing the day');
  });

  testWidgets('the Kassa card on the computer: Hədəf · Gəlir · Xərc · Kartla (owner\'s picture)', (t) async {
    await t.pumpWidget(_host(const AdbizMyKassaCard(s: _s, day: (target: 235, income: 105, spent: 7.5, card: 15)),
        overrides: [adbizMyKassaProvider.overrideWith((ref) async => const AdbizMyKassa(amount: 152.5, salaryToday: 20, salaryTaken: false))]));
    await t.pump();
    expect(_text(t, 'adb-my-kassa-target'), '235.00 AZN');
    expect(_text(t, 'adb-my-kassa-income'), '105.00 AZN');
    expect(_text(t, 'adb-my-kassa-spent'), '7.50 AZN');
    expect(_text(t, 'adb-my-kassa-card'), '15.00 AZN');
    // The target hidden from the worker: three numbers.
    await t.pumpWidget(_host(const AdbizMyKassaCard(s: _s, day: (target: null, income: 105, spent: 7.5, card: 15)),
        overrides: [adbizMyKassaProvider.overrideWith((ref) async => const AdbizMyKassa(amount: 152.5, salaryToday: 20, salaryTaken: false))]));
    await t.pump();
    expect(find.byKey(const ValueKey('adb-my-kassa-target')), findsNothing);
    expect(find.byKey(const ValueKey('adb-my-kassa-income')), findsOneWidget);
  });

  test('wired: notebook = the worker card only; panel = the list + the page route; Maaş for the Baş admin', () {
    final nb = File('lib/features/adbiz/presentation/adbiz_notebook_screen.dart').readAsStringSync();
    expect(nb, contains('AdbizMyKassaCard('));
    expect(nb, isNot(contains('AdbizKassaView(')));
    // Computer: Kassa at the top of the right column, above Borclar (owner's picture, 05.12.2026).
    // Computer (owner's approved picture, 05.12.2026): Kassa with the day's
    // four numbers, the worker's own card, then Borclar; else Günün yekunu.
    expect(nb, contains('AdbizMyKassaCard(s: s, day: (target: showTarget ? p.target : null, income: p.collected, spent: p.spent, card: v113 ? card : 0)),'));
    expect(nb.indexOf('AdbizMyKassaCard(s: s, day:'), lessThan(nb.indexOf('AdbizMyAccountCard(s: s),\n            const SizedBox(height: 12),\n          ] else ...[\n            summary,')));
    expect(nb, contains('          debtCard,\n        ])),'));
    // Closing the day asks "Maaşı götür" (Bəli / Xeyr) — the worker himself.
    expect(nb, contains('if (!widget.manager && mounted) await adbizAskSalary(context, ref, s);'));
    final panel = File('lib/features/adbiz/presentation/adbiz_company_screen.dart').readAsStringSync();
    expect(panel, contains('AdbizKassaCard('));
    expect(panel, contains('if (chief && kassa != null)'));
    expect(File('lib/core/router/app_router.dart').readAsStringSync(), contains("path: 'kassa/:uid'"));
    expect(File('supabase/migrations/0145_ad_business_kassa_salary_button.sql').readAsStringSync(),
        contains('drop trigger if exists trg_adbiz_day_salary'), reason: 'no automatic salary');
    expect(File('supabase/migrations/0146_ad_business_kassa_chief_close.sql').readAsStringSync(),
        contains('if not coalesce(public.is_chief_admin(), false) then'), reason: 'only the Baş admin closes the kassa');
  });

  test('SQL 0147: takes back only the double 05.12 salary, kept in the history', () {
    final q = File('supabase/migrations/0147_ad_business_salary_double_fix.sql').readAsStringSync().toLowerCase();
    expect(q, contains("p.work_date = date '2026-12-05'"));
    expect(q, contains('p.paid_by = p.user_id'));
    expect(q, contains("'salary.undo'"));
    for (final bad in ['drop table', 'truncate', 'alter table']) {
      expect(q, isNot(contains(bad)));
    }
  });

  test('SQL 0148: deleting a day takes that date\'s salary too', () {
    final q = File('supabase/migrations/0148_ad_business_delete_day_salary.sql').readAsStringSync();
    expect(q, contains('delete from adbiz_salary_payments where user_id = d.user_id and work_date = d.work_date;'));
    expect(q, contains("'salary', (select to_jsonb(p)"));
  });

  // 0149 (owner, 05.12.2026): Yığılmış maaş, "Kassanı aç", a question first.
  final owedDetail = AdbizKassaDetail.fromJson({
    'user_id': 'w1', 'name': 'Fəxri Abıyev', 'amount': 0, 'previous': 80, 'cash_today': 10, 'card_today': 15,
    'salary_today': 20, 'expenses_today': 0, 'closed_today': 80, 'weekday': 20, 'sunday': 20, 'salary_taken': false,
    'owed': 40, 'owed_days': 2, 'last_close_id': 'k2',
    'history': [
      {'id': 'k2', 'user_id': 'w1', 'amount': 80, 'closed_at': '2026-12-05T04:00:00Z', 'closed_by_name': 'TirLink'},
      {'id': 'k1', 'user_id': 'w1', 'amount': 50, 'closed_at': '2026-12-05T03:00:00Z', 'reopened_at': '2026-12-05T03:30:00Z'},
    ],
  });

  testWidgets('Kassa page: Yığılmış maaş under the daily pay', (t) async {
    await t.binding.setSurfaceSize(const Size(360, 1600));
    await t.pumpWidget(_host(AdbizKassaView(s: _s, d: owedDetail)));
    expect(_text(t, 'adb-owed-amount'), '40 AZN');
    expect(t.takeException(), isNull);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('the panel row shows the owed salary', (t) async {
    final k = AdbizKassa.fromJson({
      'rows': [
        {'user_id': 'w1', 'name': 'Əli', 'cash': 100, 'expenses': 0, 'salary': 40, 'amount': 60, 'weekday': 20, 'sunday': 10,
         'owed': 40, 'owed_days': 2},
      ],
      'history': [],
    });
    await t.pumpWidget(_host(AdbizKassaCard(s: _s, kassa: k)));
    expect(_text(t, 'adb-kassa-owed-w1'), 'adb_salary_owed: 40 AZN');
  });

  testWidgets('Baş admin: close and reopen ask first (Xeyr = nothing)', (t) async {
    await t.binding.setSurfaceSize(const Size(360, 800));
    var closed = 0, opened = 0;
    await t.pumpWidget(_host(Builder(
      builder: (ctx) => AdbizKassaActions(
        s: _s,
        d: owedDetail,
        busy: false,
        onClose: () async {
          if (await adbizKassaAsk(ctx, _s,
              key: 'q', icon: Icons.lock_outline, color: Colors.red, title: 't', body: 'b', ok: 'ok')) {
            closed++;
          }
        },
        onReopen: () => opened++,
      ),
    )));
    expect(_text(t, 'adb-kassa-state'), contains('80 AZN'));
    await t.tap(find.byKey(const ValueKey('adb-kassa-close-chief')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('q')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('adb-kassa-ask-no')));
    await t.pumpAndSettle();
    expect(closed, 0, reason: 'never at once');
    await t.tap(find.byKey(const ValueKey('adb-kassa-close-chief')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('adb-kassa-ask-yes')));
    await t.pumpAndSettle();
    expect(closed, 1);
    await t.tap(find.byKey(const ValueKey('adb-kassa-reopen')));
    expect(opened, 1);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('no close to open: "Kassanı aç" is off', (t) async {
    final d = AdbizKassaDetail.fromJson({'user_id': 'w1', 'name': 'A', 'amount': 5, 'history': []});
    await t.pumpWidget(_host(AdbizKassaActions(s: _s, d: d, busy: false, onClose: () {}, onReopen: () {})));
    expect(t.widget<OutlinedButton>(find.byKey(const ValueKey('adb-kassa-reopen'))).onPressed, isNull);
    expect(_text(t, 'adb-kassa-state'), 'adb_kassa_state_open');
  });

  testWidgets('history: an opened close is marked', (t) async {
    await withoutListTileInkHint(() async {
      await t.pumpWidget(_host(AdbizKassaHistory(s: _s, history: owedDetail.history)));
      await t.tap(find.text('adb_kassa_history'));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('adb-kassa-reopened-k1')), findsOneWidget);
      expect(find.byKey(const ValueKey('adb-kassa-reopened-k2')), findsNothing);
    });
  });

  testWidgets('Xeyr on "Maaşı götür" shows the owed salary with its icon', (t) async {
    await t.pumpWidget(MaterialApp(
      home: Builder(
        builder: (ctx) => TextButton(onPressed: () => showAdbizOwedNotice(ctx, _s, 40, 2), child: const Text('open')),
      ),
    ));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('adb-salary-owed')), findsOneWidget);
    expect(_text(t, 'adb-salary-owed-amount'), '40 AZN');
    expect(find.byIcon(Icons.savings_outlined), findsOneWidget);
  });

  test('wired: Xeyr → the owed notice; the page uses the actions card', () {
    final k = File('lib/features/adbiz/presentation/adbiz_kassa.dart').readAsStringSync();
    expect(k, contains('if (yes == false) {'));
    expect(k, contains('await showAdbizOwedNotice(context, s, k.owed, k.owedDays);'));
    expect(k, contains('AdbizKassaActions('));
  });
}
