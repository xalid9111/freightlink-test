// UTEP Reklam — "Bu ay götürdüyü" (owner, 21.12.2026, SQL 0157: "işçi ay
// ərzində nə qədər götürdüyünü görsün, eləcə də Baş admin; admin götürülən
// pulu düzənləyə bilsin"; answers 1 bəli · 2 B · 3 B · 4 bəli).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/core/localization/locale_controller.dart';
import 'package:freightlink/features/adbiz/domain/adbiz_models.dart';
import 'package:freightlink/features/adbiz/presentation/adbiz_month_taken.dart';
import 'package:freightlink/features/adbiz/presentation/adbiz_providers.dart';

const _s = AppStrings({});

Map<String, dynamic> _json({bool manager = true}) => {
      'year': 2026,
      'month': 12,
      'total': 245.5,
      'salary': 100,
      'salary_days': 5,
      'payout_cash': 20,
      'payout_card': 120,
      'owed': 40,
      'adjust': manager ? 5.5 : null,
      'can_edit': manager,
      'items': [
        {'kind': 'salary', 'date': '2026-12-01', 'amount': 20, 'method': 'cash'},
        {'kind': 'payout', 'date': '2026-12-21', 'amount': 120, 'method': 'card'},
        if (manager)
          {'kind': 'adjust', 'id': 'a1', 'date': '2026-12-21', 'amount': 5.5, 'method': 'cash', 'note': 'yol pulu'},
        // 0158: a bonus row reaches the worker too (no id for him).
        {'kind': 'adjust', 'id': manager ? 'a2' : null, 'date': '2026-12-21', 'amount': 100, 'method': 'card', 'note': 'bons', 'type': 'bonus'},
      ],
    };

Future<void> _card(WidgetTester t, {required bool manager}) async {
  final m = AdbizMonthTaken.fromJson(_json(manager: manager));
  await t.pumpWidget(ProviderScope(
    overrides: [
      stringsProvider.overrideWithValue(_s),
      adbizMonthTakenProvider.overrideWith((ref, k) async => m),
    ],
    child: MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: AdbizMonthTakenCard(userId: manager ? 'u1' : null, now: DateTime(2026, 12, 21)),
        ),
      ),
    ),
  ));
  await t.pumpAndSettle();
}

void main() {
  test('the month\'s numbers come from the server as they are', () {
    final m = AdbizMonthTaken.fromJson(_json());
    expect(m.total, 245.5);
    expect(m.salaryDays, 5);
    expect(m.payoutCard, 120);
    expect(m.adjust, 5.5);
    expect(m.items[2].note, 'yol pulu');
    expect(m.items.last.type, 'bonus');
    expect(AdbizMonthTaken.fromJson(_json(manager: false)).adjust, isNull);
  });

  testWidgets('the Baş admin sees the total, the corrections and can edit', (t) async {
    await _card(t, manager: true);
    expect(find.byKey(const ValueKey('adb-month-taken-total')), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-month-taken-adjust')), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-month-taken-owed')), findsOneWidget);
    expect(find.text('yol pulu'), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-month-taken-del-2')), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-month-taken-add')), findsOneWidget);
    // never a month after the current one
    expect(t.widget<IconButton>(find.byKey(const ValueKey('adb-month-taken-next'))).onPressed, isNull);
  });

  testWidgets('the worker sees the total, no corrections, no editing', (t) async {
    await _card(t, manager: false);
    expect(find.byKey(const ValueKey('adb-month-taken-total')), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-month-taken-adjust')), findsNothing);
    expect(find.byKey(const ValueKey('adb-month-taken-add')), findsNothing);
    expect(find.byIcon(Icons.delete_outline), findsNothing);
    // 0158 c: on top only the total, no parts
    expect(find.text('adb_pay_cash'), findsNothing);
    expect(find.textContaining('adb_taken_daily'), findsNothing);
    // 0158: the bonus row with its note
    expect(find.textContaining('adb_taken_bonus'), findsOneWidget);
    expect(find.text('bons'), findsOneWidget);
  });

  Future<AdbizAdjustDraft?> dialog(WidgetTester t, Future<void> Function() act) async {
    AdbizAdjustDraft? r;
    // The window is taller with "Bonus" · "Əlavə" (0158): a phone-like height.
    t.view.physicalSize = const Size(800, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      home: Builder(
        builder: (c) => TextButton(
          onPressed: () async => r = await showDialog<AdbizAdjustDraft>(
              context: c, builder: (_) => AdbizAdjustDialog(s: _s, today: DateTime(2026, 12, 21))),
          child: const Text('open'),
        ),
      ),
    ));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await act();
    await t.pumpAndSettle();
    return r;
  }

  testWidgets('a correction needs an amount and a note; minus and card are kept', (t) async {
    final r = await dialog(t, () async {
      FilledButton save() => t.widget<FilledButton>(find.byKey(const ValueKey('adb-adjust-save')));
      expect(save().onPressed, isNull);
      await t.enterText(find.byKey(const ValueKey('adb-adjust-amount')), '6,66');
      await t.pump();
      expect(save().onPressed, isNull, reason: 'the note is required');
      await t.enterText(find.byKey(const ValueKey('adb-adjust-text')), 'artıq yazılıb');
      await t.tap(find.byKey(const ValueKey('adb-adjust-minus')));
      await t.pump();
      await t.tap(find.byKey(const ValueKey('adb-adjust-card')));
      await t.pump();
      expect(find.text('adb_adjust_card_note'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('adb-adjust-save')));
    });
    expect(r!.amount, -6.66);
    expect(r.type, isNull, reason: 'a − correction is never a bonus');
    expect(r.method, 'card');
    expect(r.note, 'artıq yazılıb');
    expect(r.date, DateTime(2026, 12, 21));
  });

  testWidgets('0158: "Bonus" / "Əlavə" with +, a second tap takes it off, hidden with −', (t) async {
    final r = await dialog(t, () async {
      expect(find.byKey(const ValueKey('adb-adjust-bonus')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('adb-adjust-extra')));
      await t.pump();
      await t.tap(find.byKey(const ValueKey('adb-adjust-bonus')));
      await t.pump();
      expect(t.widget<ChoiceChip>(find.byKey(const ValueKey('adb-adjust-bonus'))).selected, isTrue);
      expect(t.widget<ChoiceChip>(find.byKey(const ValueKey('adb-adjust-extra'))).selected, isFalse);
      await t.tap(find.byKey(const ValueKey('adb-adjust-minus')));
      await t.pump();
      expect(find.byKey(const ValueKey('adb-adjust-bonus')), findsNothing);
      await t.tap(find.byKey(const ValueKey('adb-adjust-plus')));
      await t.pump();
      expect(t.widget<ChoiceChip>(find.byKey(const ValueKey('adb-adjust-bonus'))).selected, isFalse);
      await t.tap(find.byKey(const ValueKey('adb-adjust-bonus')));
      await t.pump();
      await t.tap(find.byKey(const ValueKey('adb-adjust-card')));
      await t.pump();
      await t.enterText(find.byKey(const ValueKey('adb-adjust-amount')), '100');
      await t.enterText(find.byKey(const ValueKey('adb-adjust-text')), 'bons');
      await t.pump();
      await t.tap(find.byKey(const ValueKey('adb-adjust-save')));
    });
    expect(r!.amount, 100);
    expect(r.type, 'bonus');
    expect(r.method, 'card');
  });

  test('the card stands on "Mənim hesabım" and the account page', () {
    final src = File('lib/features/adbiz/presentation/adbiz_salary.dart').readAsStringSync();
    expect(src, contains('AdbizMonthTakenCard(userId: widget.userId)'));
  });

  test('the Baş admin finds it on the worker\'s kassa page (Ümumi kassa → the worker)', () {
    final src = File('lib/features/adbiz/presentation/adbiz_kassa.dart').readAsStringSync();
    expect(src, contains('AdbizMonthTakenCard(userId: widget.userId)'));
    expect(src, contains("'/profile/adbiz/kassa/\${r.userId}'"));
  });
}
