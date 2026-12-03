// UTEP Reklam Borclar (owner's approved picture, 03.12.2026; SQL 0141): the
// open debts with their total, a line to add one; the worker writes a note
// to delete; the open total goes into Ümumi mənfi; the owner gets a notice.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/features/adbiz/domain/adbiz_models.dart';
import 'package:freightlink/features/adbiz/presentation/adbiz_debts.dart';
import 'package:freightlink/features/adbiz/presentation/adbiz_notebook_screen.dart';

const _s = AppStrings({});

final _debts = [
  AdbizDebt(id: 'd1', companyId: 'c', userId: 'w', title: 'Əli — banner', amount: 50, createdAt: DateTime(2026, 12, 2)),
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
}
