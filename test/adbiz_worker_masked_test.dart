// UTEP Reklam worker's own report in code (owner, 03.12.2026: "işçi hesabatı
// tam görməməlidir, sadəcə mənfiləri göstərmək kifayətdir … 235 hədəfi
// gizlətmə, mənfi aylıq gizlətmə, günlük mənfini gizlətmə"): the target, the
// day's Mənfi and the month's Ümumi mənfi stay; "35/235" and the month's
// Toplanan go; jobs / rasxod in code; the owner's view unchanged.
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
              DayMoneyCard(s: _s, p: p, masked: masked),
              AdbizMonthCard(s: _s, m: m, lang: 'az', masked: masked),
            ]),
          ),
        ),
      ));

  testWidgets('worker: target + day Mənfi + month Ümumi mənfi kept; 35/235 and Toplanan hidden', (t) async {
    await pump(t, masked: true);
    expect(find.byKey(const ValueKey('adb-target')), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-minus')), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-to-target')), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-month-target')), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-progress-label')), findsNothing);
    expect(find.byKey(const ValueKey('adb-month-collected')), findsNothing);
    expect(find.byKey(const ValueKey('adb-month-gap')), findsOneWidget, reason: 'Ümumi mənfi stays');
  });

  testWidgets('owner / classic: everything as before', (t) async {
    await pump(t, masked: false);
    expect(find.byKey(const ValueKey('adb-progress-label')), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-month-collected')), findsOneWidget);
  });

  test('the panel: only a worker\'s own notebook is coded; jobs / rasxod / totals masked', () {
    final src = File('lib/features/adbiz/presentation/adbiz_notebook_screen.dart').readAsStringSync();
    expect(src, contains('masked: !manager && me?.isWorker == true'));
    expect(src, contains("title: masked ? s.t('adb_code_job', {'n': '\${i + 1}'}) : entries[i].title"));
    expect(src, contains("title: masked ? s.t('adb_code_expense', {'n': '\${i + 1}'}) : expenses[i].title"));
    expect(src, contains('value: masked ? kAdbizMask : money(p.collected)'));
    expect(src, contains('value: masked ? kAdbizMask : money(p.spent)'));
  });
}
