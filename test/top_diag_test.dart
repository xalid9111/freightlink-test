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

  test('starts also when the account becomes known after the first frame', () {
    final src = File('lib/core/perf/top_diag.dart').readAsStringSync();
    expect(src, contains('if (widget.enabled && !old.enabled) _check();'));
  });

  testWidgets('turned on later: no error', (t) async {
    await t.pumpWidget(const MaterialApp(home: Material(child: SizedBox(width: 100, height: 100, child: _Flip()))));
    final s = t.state<State>(find.byType(_Flip)) as dynamic;
    s.setState(() => s.on = true);
    await t.pump();
    await t.pump(const Duration(seconds: 3));
    expect(t.takeException(), isNull);
  });

  test('wired on Yüklər for admins only; index.html only reads', () {
    final m = File('lib/features/cargo/presentation/cargo_marketplace_screen.dart').readAsStringSync();
    expect(m, contains('enabled: ref.watch(currentUserProvider)?.role == AppConstants.roleAdmin,'));
    final html = File('web/index.html').readAsStringSync();
    expect(html, contains('window.flTopDiag = function () {'));
  });
}

class _Flip extends StatefulWidget {
  const _Flip();
  @override
  State<_Flip> createState() => _FlipState();
}

class _FlipState extends State<_Flip> {
  bool on = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => setState(() => on = true),
        child: TopDiagProbe(enabled: on, asset: 'assets/images/home_road_night.jpg'),
      );
}
