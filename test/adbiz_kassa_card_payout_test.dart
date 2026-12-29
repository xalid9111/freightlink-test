// UTEP Reklam — 0156 (owner, 21.12.2026: "A razıyam, B razıyam"; the kassa
// showed −46.66 while 100 AZN was in it): "Ödənildi" asks the amount and
// Kassadan (nağd) · Kartla; a card payout does not leave the kassa.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/features/adbiz/domain/adbiz_models.dart';
import 'package:freightlink/features/adbiz/presentation/adbiz_salary.dart';

const _s = AppStrings({});

Future<(double, String)?> _open(WidgetTester t, double balance, Future<void> Function() act, {double salary = 0}) async {
  (double, String)? result;
  var closed = false;
  await t.pumpWidget(MaterialApp(
    home: Builder(
      builder: (context) => TextButton(
        onPressed: () async {
          result = await showDialog<(double, String)>(
            context: context,
            builder: (_) => AdbizPayBonusDialog(s: _s, name: 'FƏXRI ABIYEV', balance: balance, salary: salary, salaryDays: 2),
          );
          closed = true;
        },
        child: const Text('open'),
      ),
    ),
  ));
  await t.tap(find.text('open'));
  await t.pumpAndSettle();
  await act();
  await t.pumpAndSettle();
  expect(closed, isTrue);
  return result;
}

FilledButton _yes(WidgetTester t) => t.widget<FilledButton>(find.byKey(const ValueKey('adb-kassa-ask-yes')));

void main() {
  testWidgets('the whole account from the kassa by default', (t) async {
    final r = await _open(t, 126.66, () async {
      expect(t.widget<TextField>(find.byKey(const ValueKey('adb-bonus-pay-amount'))).controller!.text, '126.66');
      expect(t.widget<ChoiceChip>(find.byKey(const ValueKey('adb-bonus-pay-cash'))).selected, isTrue);
      expect(find.text('adb_bonus_pay_cash_note'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('adb-kassa-ask-yes')));
    });
    expect(r, (126.66, 'cash'));
  });

  testWidgets('the owner''s 21.12: 120 by card, the rest stays', (t) async {
    final r = await _open(t, 126.66, () async {
      await t.enterText(find.byKey(const ValueKey('adb-bonus-pay-amount')), '120');
      await t.tap(find.byKey(const ValueKey('adb-bonus-pay-card')));
      await t.pump();
      expect(find.text('adb_bonus_pay_card_note'), findsOneWidget);
      expect(find.text('adb_bonus_pay_left'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('adb-kassa-ask-yes')));
    });
    expect(r, (120.0, 'card'));
  });

  testWidgets('more than the account, 0 or nonsense: the button is off', (t) async {
    final r = await _open(t, 50, () async {
      for (final bad in ['60', '0', 'abc', '-5']) {
        await t.enterText(find.byKey(const ValueKey('adb-bonus-pay-amount')), bad);
        await t.pump();
        expect(_yes(t).onPressed, isNull, reason: bad);
        expect(find.text('adb_bonus_pay_bad'), findsOneWidget);
      }
      await t.enterText(find.byKey(const ValueKey('adb-bonus-pay-amount')), '12,5');
      await t.pump();
      expect(_yes(t).onPressed, isNotNull);
      await t.tap(find.byKey(const ValueKey('adb-kassa-ask-no')));
    });
    expect(r, isNull, reason: 'Xeyr pays nothing');
  });

  // 0162 (owner, 29.12.2026: "Pulu ödədim, amma 50 AZN yazılıb"): the
  // piled-up daily pay is shown apart and paid too.
  testWidgets('both parts shown, all paid by default; the notes tell the kassa', (t) async {
    final r = await _open(t, 50.11, () async {
      String txt(String k) => t.widget<Text>(find.byKey(ValueKey(k))).data!;
      expect(txt('adb-pay-part-account'), '10.11 AZN');
      expect(txt('adb-pay-part-salary'), contains('40'));
      expect(t.widget<TextField>(find.byKey(const ValueKey('adb-bonus-pay-amount'))).controller!.text, '50.11');
      expect(find.text('adb_pay_salary_cash_note'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('adb-bonus-pay-card')));
      await t.pump();
      expect(find.text('adb_pay_salary_card_note'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('adb-kassa-ask-yes')));
    }, salary: 40);
    expect(r, (50.11, 'card'));
  });

  test('the piled-up pay is payable only once SQL 0162 is run', () {
    AdbizKassaRow row(bool ready) => AdbizKassaRow.fromJson({
          'user_id': 'w1', 'name': 'W', 'cash': 0, 'expenses': 0, 'salary': 0, 'amount': 0, 'weekday': 20, 'sunday': 20,
          'owed': 40, 'owed_days': 2, 'bonus_balance': 10.11, if (ready) 'salary_pay': true,
          'last_payout': {'id': 'p', 'amount': 50.11, 'salary': 40, 'paid_at': '2026-12-21T10:00:00Z', 'method': 'cash'},
        });
    expect(row(false).payable, 10.11);
    expect(row(true).payable, 50.11);
    expect(row(true).lastPayoutSalary, 40);
  });

  test('the panel row reads how the last payout was paid', () {
    final row = AdbizKassaRow.fromJson({
      'user_id': 'w1', 'name': 'W', 'cash': 0, 'expenses': 0, 'salary': 0, 'amount': 0, 'weekday': 20, 'sunday': 20,
      'last_payout': {'id': 'p', 'amount': 120, 'paid_at': '2026-12-21T10:00:00Z', 'method': 'card'},
    });
    expect(row.lastPayoutMethod, 'card');
    expect(AdbizKassaRow.fromJson({
      'user_id': 'w1', 'name': 'W', 'cash': 0, 'expenses': 0, 'salary': 0, 'amount': 0, 'weekday': 20, 'sunday': 20,
    }).lastPayoutMethod, isNull);
  });

  test('the server call: amount + method; before SQL 0156 only the old whole-account cash call', () {
    final repo = File('lib/features/adbiz/data/adbiz_repository.dart').readAsStringSync();
    expect(repo, contains("params: {'p_user': userId, 'p_amount': amount, 'p_method': method, if (salary) 'p_salary': true}"));
    expect(repo, contains("if (method != 'cash' || amount != null) throw const AdbizPayNeedsSql();"));
    final sql = File('supabase/migrations/0156_ad_business_kassa_card_payout.sql').readAsStringSync();
    expect(sql, contains("where company_id = p_company and user_id = p_user and method = 'cash';"));
    expect(sql, contains('coalesce(d.opened_at, p.paid_at) > v_last'));
    expect(sql, contains('coalesce(d.opened_at, u.closed_at) > v_last'));
    expect(sql, contains('v_day := public._adbiz_open_day_pay(v_user);'));
    expect(sql.contains('drop table'), isFalse);
  });
}
