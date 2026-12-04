// UTEP Reklam — maaş + Kassa (owner, 04.12.2026; SQL 0144): the owner's
// panel shows each worker's kassa (cash jobs − rasxod − salary) with the
// total and the history; only the Baş admin closes it there and edits the
// weekday / Sunday salary; the worker's notebook has ONE "Kassa bağlandı"
// button, no amounts.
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
    {'user_id': 'w1', 'name': 'Əli', 'from': '2026-11-29', 'cash': 100, 'expenses': 15, 'salary': 30, 'amount': 55, 'weekday': 20, 'sunday': 10},
    {'user_id': 'w2', 'name': 'Nur', 'from': '2026-12-01', 'cash': '40.50', 'expenses': 0, 'salary': 20, 'amount': '20.50', 'weekday': 20, 'sunday': 10},
  ],
  'history': [
    {'id': 'k1', 'user_id': 'w1', 'name': 'Əli', 'from': '2026-11-20', 'through': '2026-11-28', 'amount': 120,
     'closed_at': '2026-11-28T18:00:00Z', 'closed_by_name': 'Founder'},
  ],
});

Widget _host(Widget child, {List<Override> overrides = const []}) => ProviderScope(
      key: UniqueKey(),
      overrides: overrides,
      child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child))),
    );

void main() {
  test('kassa rows, the total and the history are read from the server answer', () {
    expect(_kassa.rows.length, 2);
    expect(_kassa.rows.first.amount, 55);
    expect(_kassa.rows.last.cash, 40.5);
    expect(_kassa.total, 75.5);
    expect(_kassa.history.single.closedByName, 'Founder');
  });

  testWidgets('the panel card: each worker, Cəmi kassa; the Baş admin closes', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 1000));
    await t.pumpWidget(_host(AdbizKassaCard(s: _s, kassa: _kassa, chief: true)));
    expect(find.byKey(const ValueKey('adb-kassa-w1')), findsOneWidget);
    expect(t.widget<Text>(find.byKey(const ValueKey('adb-kassa-amount-w1'))).data, '55 AZN');
    expect(t.widget<Text>(find.byKey(const ValueKey('adb-kassa-total'))).data, '75.50 AZN');
    expect(find.byKey(const ValueKey('adb-kassa-close-w1')), findsOneWidget);
    await t.binding.setSurfaceSize(null);
  });

  testWidgets('the owner sees the kassa but has no close button', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 1000));
    await t.pumpWidget(_host(AdbizKassaCard(s: _s, kassa: _kassa, chief: false)));
    expect(find.byKey(const ValueKey('adb-kassa')), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-kassa-close-w1')), findsNothing);
    await t.binding.setSurfaceSize(null);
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
    expect(find.text('20'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('adb-salary-weekday')), '25');
    await t.enterText(find.byKey(const ValueKey('adb-salary-sunday')), '12.5');
    await t.tap(find.byKey(const ValueKey('adb-salary-save')));
    await t.pumpAndSettle();
    expect(got, (25.0, 12.5));
  });

  testWidgets('the worker button: hidden before 0144, one button, greyed once closed', (t) async {
    await t.pumpWidget(_host(const AdbizKassaCloseButton(s: _s),
        overrides: [adbizKassaClosedTodayProvider.overrideWith((ref) async => null)]));
    await t.pump();
    expect(find.byKey(const ValueKey('adb-kassa-close-worker')), findsNothing);

    await t.pumpWidget(_host(const AdbizKassaCloseButton(s: _s, key: ValueKey('a')),
        overrides: [adbizKassaClosedTodayProvider.overrideWith((ref) async => false)]));
    await t.pump();
    expect(find.text('adb_kassa_close'), findsOneWidget);
    expect(find.text('AZN', findRichText: true), findsNothing, reason: 'no amounts for the worker');

    await t.pumpWidget(_host(const AdbizKassaCloseButton(s: _s, key: ValueKey('b')),
        overrides: [adbizKassaClosedTodayProvider.overrideWith((ref) async => true)]));
    await t.pump();
    final b = t.widget<ButtonStyleButton>(find.byWidgetPredicate((w) => w is ButtonStyleButton));
    expect(b.onPressed, isNull);
    expect(find.text('adb_kassa_closed_today'), findsOneWidget);
  });

  test('the worker notebook shows only the button, never the kassa card', () {
    final src = File('lib/features/adbiz/presentation/adbiz_notebook_screen.dart').readAsStringSync();
    expect(src, contains('AdbizKassaCloseButton('));
    expect(src, isNot(contains('AdbizKassaCard(')));
    final panel = File('lib/features/adbiz/presentation/adbiz_company_screen.dart').readAsStringSync();
    expect(panel, contains('AdbizKassaCard('));
    expect(panel, contains('if (chief && kassa != null)'), reason: 'Maaş in ⋯ for the Baş admin only');
  });
}
