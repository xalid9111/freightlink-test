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
    await t.pumpWidget(_host(AdbizKassaHistory(s: _s, history: _detail.history)));
    await t.tap(find.text('adb_kassa_history'));
    await t.pumpAndSettle();
    expect(find.text('120 AZN'), findsOneWidget);
    expect(find.text('adb_kassa_closed_by: Founder'), findsOneWidget);
  });

  testWidgets('Maaş: both the weekday and the Sunday amount are editable', (t) async {
    (double, double)? got;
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
    await t.tap(find.byKey(const ValueKey('adb-salary-save')));
    await t.pumpAndSettle();
    expect(got, (25.0, 12.5));
  });

  testWidgets('the worker card: hidden before 0145, the amount clearly, Maaşı götürdüm once', (t) async {
    await t.pumpWidget(_host(const AdbizMyKassaCard(s: _s), overrides: [adbizMyKassaProvider.overrideWith((ref) async => null)]));
    await t.pump();
    expect(find.byKey(const ValueKey('adb-my-kassa')), findsNothing);

    await t.pumpWidget(_host(const AdbizMyKassaCard(s: _s),
        overrides: [adbizMyKassaProvider.overrideWith((ref) async => const AdbizMyKassa(amount: 250, salaryToday: 20, salaryTaken: false))]));
    await t.pump();
    expect(_text(t, 'adb-my-kassa-amount'), '250 AZN');
    expect(find.text('adb_salary_take'), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-kassa-close-worker')), findsOneWidget);

    await t.pumpWidget(_host(const AdbizMyKassaCard(s: _s),
        overrides: [adbizMyKassaProvider.overrideWith((ref) async => const AdbizMyKassa(amount: 230, salaryToday: 20, salaryTaken: true))]));
    await t.pump();
    expect(find.text('adb_salary_taken'), findsOneWidget);
    final b = t.widget<ButtonStyleButton>(find.byKey(const ValueKey('adb-salary-take')));
    expect(b.onPressed, isNull, reason: 'once a day');
  });

  test('wired: notebook = the worker card only; panel = the list + the page route; Maaş for the Baş admin', () {
    final nb = File('lib/features/adbiz/presentation/adbiz_notebook_screen.dart').readAsStringSync();
    expect(nb, contains('AdbizMyKassaCard('));
    expect(nb, isNot(contains('AdbizKassaView(')));
    final panel = File('lib/features/adbiz/presentation/adbiz_company_screen.dart').readAsStringSync();
    expect(panel, contains('AdbizKassaCard('));
    expect(panel, contains('if (chief && kassa != null)'));
    expect(File('lib/core/router/app_router.dart').readAsStringSync(), contains("path: 'kassa/:uid'"));
    expect(File('supabase/migrations/0145_ad_business_kassa_salary_button.sql').readAsStringSync(),
        contains('drop trigger if exists trg_adbiz_day_salary'), reason: 'no automatic salary');
  });
}
