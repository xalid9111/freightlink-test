// UTEP Reklam worker's own notebook (owner, 03.12.2026, later the same day:
// "görünən işləri gizlətmə … həm yönətici, həm də işçi görə bilsin. İşçi
// profilində sadəcə 6110 gizlənsin"): jobs, rasxod and totals are shown as
// before; only the month's "Aylıq hədəf" is hidden from the worker.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/features/adbiz/domain/adbiz_models.dart';
import 'package:freightlink/features/adbiz/presentation/adbiz_notebook_screen.dart';

const _s = AppStrings({});

void main() {
  final p = DayProgress.of(const [AdbizEntry(id: 'e1', dayId: 'd', title: 'Banner', amount: 35)], 235);
  final m = AdbizMonth(month: DateTime(2026, 12), target: 6110, collected: 676, days: 3);

  Future<void> pump(WidgetTester t, {required bool masked}) => t.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(children: [
              DayMoneyCard(s: _s, p: p),
              AdbizMonthCard(s: _s, m: m, lang: 'az', masked: masked),
            ]),
          ),
        ),
      ));

  testWidgets('worker: everything except the monthly target', (t) async {
    await pump(t, masked: true);
    expect(find.byKey(const ValueKey('adb-target')), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-minus')), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-progress-label')), findsOneWidget);
    // The bar stays, the collected amount is not written (owner, 03.12.2026).
    expect(find.byKey(const ValueKey('adb-month-collected')), findsNothing);
    expect(find.byKey(const ValueKey('adb-month-bar')), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-month-gap')), findsOneWidget);
    expect(t.widget<Text>(find.byKey(const ValueKey('adb-month-gap'))).style!.fontSize, 16, reason: 'small');
    expect(find.byKey(const ValueKey('adb-month-target')), findsNothing);
  });

  testWidgets('owner: the monthly target shows', (t) async {
    await pump(t, masked: false);
    expect(find.byKey(const ValueKey('adb-month-target')), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-month-collected')), findsOneWidget);
  });

  test('jobs and rasxod are written plainly again (no codes, no •••)', () {
    final src = File('lib/features/adbiz/presentation/adbiz_notebook_screen.dart').readAsStringSync();
    expect(src, contains('masked: !manager && me?.isWorker == true'));
    expect(src.contains('adb_code_job'), isFalse);
    expect(src.contains('kAdbizMask'), isFalse);
    expect(src, contains('            title: entries[i].title,'));
  });
}
