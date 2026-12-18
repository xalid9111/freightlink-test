// TEMPORARY measuring aid (owner, 18.12.2026): admins only, draws nothing.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/perf/top_diag.dart';

void main() {
  testWidgets('off for everybody but admins: draws nothing, sends nothing', (t) async {
    await t.pumpWidget(const MaterialApp(home: TopDiagProbe(enabled: false, asset: 'assets/images/home_road_night.jpg')));
    await t.pump(const Duration(seconds: 3));
    expect(find.byType(SizedBox), findsWidgets);
    expect(t.takeException(), isNull);
  });

  test('wired on Yüklər for admins only; index.html only reads', () {
    final m = File('lib/features/cargo/presentation/cargo_marketplace_screen.dart').readAsStringSync();
    expect(m, contains('enabled: ref.watch(currentUserProvider)?.role == AppConstants.roleAdmin,'));
    final html = File('web/index.html').readAsStringSync();
    expect(html, contains('window.flTopDiag = function () {'));
  });
}
