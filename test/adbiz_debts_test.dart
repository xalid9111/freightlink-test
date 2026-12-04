// UTEP Reklam Borclar (owner's approved picture, 03.12.2026; SQL 0141): the
// open debts with their total, a line to add one; the worker writes a note
// to delete; the open total goes into Ümumi mənfi; the owner gets a notice.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/features/adbiz/domain/adbiz_models.dart';
import 'package:freightlink/features/adbiz/presentation/adbiz_debts.dart';
import 'package:freightlink/features/adbiz/presentation/adbiz_notebook_screen.dart';
import 'package:freightlink/features/notices/notices.dart';

const _s = AppStrings({});

final _debts = [
  AdbizDebt(id: 'd1', companyId: 'c', userId: 'w', title: 'Əli — banner', amount: 50, createdAt: DateTime(2026, 12, 2), phone: '+994501234567'),
  AdbizDebt(id: 'd2', companyId: 'c', userId: 'w', title: 'Nur — stiker', amount: 30, createdAt: DateTime(2026, 12, 3)),
];

void main() {
  test('only open debts; the total', () {
    final open = AdbizDebt.openOf([
      {'id': 'a', 'company_id': 'c', 'user_id': 'w', 'title': 'A', 'amount': 50, 'created_at': '2026-12-02T10:00:00Z'},
      {'id': 'b', 'company_id': 'c', 'user_id': 'w', 'title': 'B', 'amount': 30, 'deleted_at': '2026-12-03T10:00:00Z'},
    ]);
    expect(open.map((d) => d.id), ['a']);
    expect(adbizDebtTotal(_debts), 80);
  });

  testWidgets('the card lists the debts with the total; the worker must write a note to delete', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 900));
    await t.pumpWidget(ProviderScope(
      child: MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: AdbizDebtsCard(s: _s, debts: _debts, userId: 'w', noteRequired: true))),
      ),
    ));
    expect(find.byKey(const ValueKey('adb-debt-d1')), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-debt-d2')), findsOneWidget);
    expect(t.widget<Text>(find.byKey(const ValueKey('adb-debt-total'))).data, contains('80'));
    await t.tap(find.byKey(const ValueKey('adb-debt-del-d1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('adb-debt-delete-ok')));
    await t.pump();
    expect(find.text('adb_err_note_required'), findsOneWidget, reason: 'no note = not deleted');
    await t.binding.setSurfaceSize(null);
  });

  test('0142 phone: +994 written in, required, tidy', () {
    expect(kAdbizPhoneCode, '+994');
    // Pasted the way WhatsApp copies it, and other ways (owner, 03.12.2026).
    for (final raw in ['+994 77 107 89 27', '994771078927', '00994 77 107 89 27', '077 107 89 27', '77 107 89 27',
        '+994771078927', '\u202a+994 77 107 89 27\u202c', '771078927']) {
      expect(adbizLocalPhone(raw), '771078927', reason: raw);
      expect(adbizDebtPhone(raw), '+994771078927', reason: raw);
    }
    expect(adbizLocalPhone('77 1+994 77 107 89 27'), '771078927', reason: 'pasted after typed digits');
    expect(adbizLocalPhone('+994+994 77 107 89 27'), '771078927', reason: 'never +994+994');
    // The formatter: a whole number pasted into a field with digits replaces them.
    const f = AdbizPhoneFormatter();
    final r = f.formatEditUpdate(
      const TextEditingValue(text: '77 1', selection: TextSelection.collapsed(offset: 4)),
      const TextEditingValue(text: '77 1+994 77 107 89 27', selection: TextSelection.collapsed(offset: 21)),
    );
    expect(r.text, '77 107 89 27');
    final full = f.formatEditUpdate(
      const TextEditingValue(text: '55 255 50 17', selection: TextSelection(baseOffset: 0, extentOffset: 12)),
      const TextEditingValue(text: '+994 77 107 89 27', selection: TextSelection.collapsed(offset: 17)),
    );
    expect(full.text, '77 107 89 27', reason: 'select all + paste');
    expect(adbizLocalPhoneText('771078927'), '77 107 89 27');
    expect(adbizLocalPhoneText('7710'), '77 10');
    expect(adbizLocalPhone('99 412 34 56'), '994123456', reason: 'a local 99 4… number typed is kept');
    expect(adbizLocalPhone('77107892799'), '771078927', reason: 'never more than 9 digits');
    expect(adbizDebtPhone('77 107'), isNull, reason: 'a short number');
    expect(adbizDebtPhone(''), isNull);
    expect(adbizPhoneText('+994501234567'), '+994 50 123 45 67');
    expect(AdbizDebt.fromJson({'id': 'x', 'company_id': 'c', 'user_id': 'w', 'title': 'T', 'amount': 1, 'phone': '+994501234567'}).phone,
        '+994501234567');
    expect(AdbizDebt.fromJson({'id': 'x', 'company_id': 'c', 'user_id': 'w', 'title': 'T', 'amount': 1}).phone, isNull);
  });

  testWidgets('the form starts with +994, refuses a debt without a phone; a debt shows its number + WhatsApp', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 900));
    await t.pumpWidget(ProviderScope(
      child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: AdbizDebtsCard(s: _s, debts: _debts, userId: 'w')))),
    ));
    expect(t.widget<TextField>(find.byKey(const ValueKey('adb-debt-phone'))).controller!.text, '');
    expect(find.byKey(const ValueKey('adb-debt-phone-code')), findsOneWidget, reason: '+994 stands fixed');
    expect(find.byKey(const ValueKey('adb-debt-call-d1')), findsOneWidget);
    expect(find.text('+994 50 123 45 67'), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-debt-wa-d1')), findsOneWidget);
    expect(find.byType(AdbizWhatsAppLogo), findsOneWidget, reason: 'd2 (before 0142) has no number');
    await t.enterText(find.byKey(const ValueKey('adb-debt-title')), 'Kamal');
    await t.enterText(find.byKey(const ValueKey('adb-debt-amount')), '40');
    await t.tap(find.byKey(const ValueKey('adb-debt-add')));
    await t.pump();
    expect(find.text('adb_err_phone_required'), findsOneWidget);
    // A paste of WhatsApp's "+994 77 107 89 27" is tidied into the field.
    await t.enterText(find.byKey(const ValueKey('adb-debt-phone')), '+994 77 107 89 27');
    await t.pump();
    expect(t.widget<TextField>(find.byKey(const ValueKey('adb-debt-phone'))).controller!.text, '77 107 89 27');
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('Ümumi mənfi includes the open debts', (t) async {
    final m = AdbizMonth(month: DateTime(2026, 12), target: 6110, collected: 676, days: 3);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: AdbizMonthCard(s: _s, m: m, lang: 'az', debt: 80))));
    expect(t.widget<Text>(find.byKey(const ValueKey('adb-month-gap'))).data, contains('5 514'));
    expect(find.byKey(const ValueKey('adb-month-debt')), findsOneWidget);
  });

  test('wired: both panels, the notice, the owner panel Mənfi', () {
    String src(String p) => File(p).readAsStringSync();
    expect(src('lib/features/adbiz/presentation/adbiz_notebook_screen.dart'), contains('noteRequired: widget.masked'));
    final panel = src('lib/features/adbiz/presentation/adbiz_company_screen.dart');
    expect(panel, contains('AdbizDebtsCard('));
    expect(panel, contains('coversToday ? gap - debtSum : gap'));
    expect(src('lib/features/notices/notices.dart'), contains("'adbiz_debt_paid' => s.t('ntf_adb_debt_paid'"));
    expect(src('supabase/migrations/0141_ad_business_debts.sql'), contains("'note_required'"));
  });

  // Owner, 04.12.2026 (SQL 0143): a new job → "Neuro Reklam +20 AZN" to the
  // company's owner and the Baş admin; a paid debt also to the Baş admin; a
  // tap opens the company panel.
  test('notices: new job "<company> +amount AZN", paid debt, both open the panel', () {
    String src(String p) => File(p).readAsStringSync();
    final s = AppStrings(Map<String, String>.from(jsonDecode(src('assets/i18n/az.json')) as Map));
    const job = AppNotice(id: 'j', type: 'adbiz_entry_new', title: 'Neuro Reklam +20 AZN', body: 'Banner', data: {
      'company_id': 'c1', 'company': 'Neuro Reklam', 'name': 'Əli', 'title': 'Banner', 'amount': 20,
    });
    expect(job.text(s), 'Neuro Reklam +20 AZN');
    expect(job.detail(), 'Əli · Banner');
    expect(job.route, '/profile/adbiz/company/c1');
    const paid = AppNotice(id: 'd', type: 'adbiz_debt_paid', data: {'company_id': 'c1', 'title': 'volvo', 'amount': 100});
    expect(paid.route, '/profile/adbiz/company/c1');
    final sql = src('supabase/migrations/0143_ad_business_notices.sql');
    expect(sql, contains('create trigger trg_adbiz_entry_notice after insert on public.adbiz_entries'));
    expect(sql, contains('create trigger trg_adbiz_debt_paid_chief_notice after update of deleted_at on public.adbiz_debts'));
    expect(sql, contains("m.role = 'owner' and m.is_active"));
    expect(sql, contains('public._chief_admin_ids()'));
    expect(sql, contains('where r.uid <> v_actor'));
    expect(sql, isNot(contains('drop table')));
  });
}
