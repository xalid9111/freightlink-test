// UTEP Reklam — 0153 (owner, 06.12.2026, approved): every Sunday adds
// 20 + 3.33 by itself; a day an admin opened writes nothing and is shown only
// to the owner / Baş admin; "Geri qaytar" under "Ödənildi" for the Baş admin.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/core/localization/locale_controller.dart';
import 'package:freightlink/features/adbiz/domain/adbiz_models.dart';
import 'package:freightlink/features/adbiz/presentation/adbiz_providers.dart';
import 'package:freightlink/features/adbiz/presentation/adbiz_salary.dart';

const _s = AppStrings({});

final _bonus = AdbizBonus.fromJson({
  'user_id': 'w1', 'balance': 26.66, 'weekday': 20, 'sunday': 20, 'extra': 3.33, 'sunday_bonus': true,
  'salary_today': 0, 'salary_taken': false,
  'days': [
    {'date': '2026-12-05', 'extra': 3.33, 'sunday': 0},
    {'date': '2026-12-06', 'extra': 3.33, 'sunday': 20},
  ],
  'admin_days': ['2026-12-04'],
});

Future<void> _account(WidgetTester t, String? userId) async {
  await t.binding.setSurfaceSize(const Size(360, 1400));
  await t.pumpWidget(ProviderScope(
    overrides: [stringsProvider.overrideWithValue(_s), adbizBonusProvider.overrideWith((ref, id) async => _bonus)],
    child: MaterialApp(home: AdbizAccountScreen(userId: userId)),
  ));
  await t.pump();
  await t.pump();
}

void main() {
  test('0153 keys read; old answers mean nothing new', () {
    expect(_bonus.adminDays.single, DateTime(2026, 12, 4));
    expect(_bonus.sundaySum, 20);
    expect(_bonus.extraSum, closeTo(6.66, 0.001));
    final r = AdbizKassa.fromJson({
      'rows': [
        {'user_id': 'a', 'last_payout': {'id': 'p', 'amount': '26.66', 'paid_at': '2026-12-06T10:00:00Z'}},
        {'user_id': 'b'},
      ],
      'history': [],
    }).rows;
    expect(r.first.lastPayoutAmount, 26.66);
    expect(r.first.lastPayoutAt, isNotNull);
    expect(r.last.lastPayoutAmount, isNull);
    expect(AdbizBonus.fromJson({}).adminDays, isEmpty);
  });

  testWidgets('an admin\'s day: shown when the owner / Baş admin looks', (t) async {
    await _account(t, 'w1');
    expect(find.byKey(const ValueKey('adb-account-admin-day-2026-12-04')), findsOneWidget);
    expect(find.text('adb_admin_opened_day'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('the worker\'s own page never shows it', (t) async {
    await _account(t, null);
    expect(find.text('adb_admin_opened_day'), findsNothing);
    expect(t.takeException(), isNull);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('İşçi maaşları: "Geri qaytar" only with a payout and only where offered', (t) async {
    final k = AdbizKassa.fromJson({
      'rows': [
        {'user_id': 'w1', 'name': 'Elvin', 'amount': 80, 'last_payout': {'id': 'p', 'amount': 26.66, 'paid_at': '2026-12-06T10:00:00Z'}},
        {'user_id': 'w2', 'name': 'Nicat', 'amount': 30},
      ],
      'history': [],
    });
    final hit = <String>[];
    Widget card({bool offer = true}) => ProviderScope(
          key: UniqueKey(),
          child: MaterialApp(
              home: Scaffold(
                  body: SingleChildScrollView(
                      child: AdbizSalaryCard(
                          s: _s,
                          kassa: k,
                          onEdit: (_) {},
                          onPay: (_) {},
                          onUnpay: offer ? (r) => hit.add('unpay ${r.userId}') : null)))),
        );
    await t.pumpWidget(card());
    expect(find.byKey(const ValueKey('adb-bonus-unpay-w1')), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-bonus-last-paid-w1')), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-bonus-unpay-w2')), findsNothing);
    await t.tap(find.byKey(const ValueKey('adb-bonus-unpay-w1')));
    expect(hit, ['unpay w1']);
    await t.pumpWidget(card(offer: false));
    expect(find.byKey(const ValueKey('adb-bonus-unpay-w1')), findsNothing);
  });

  test('wired: the Baş admin page offers it; no salary question on a day with no pay; SQL 0153 safe', () {
    final admin = File('lib/features/adbiz/presentation/adbiz_admin_screen.dart').readAsStringSync();
    expect(admin, contains('onUnpay: (r) => adbizUnpayBonus('));
    final kassa = File('lib/features/adbiz/presentation/adbiz_kassa.dart').readAsStringSync();
    expect(kassa, contains('k.salaryToday <= 0'));
    final sql = File('supabase/migrations/0153_ad_business_sunday_auto_unpay.sql').readAsStringSync();
    final unpay = sql.substring(sql.indexOf('function public.adbiz_bonus_unpay'));
    expect(unpay.substring(0, unpay.indexOf(r'end $$;')), contains('is_chief_admin'));
    expect(sql, isNot(contains('delete from')));
    expect(sql, isNot(contains('drop table')));
    expect(sql, contains("date '2026-12-06'"));
  });
}
