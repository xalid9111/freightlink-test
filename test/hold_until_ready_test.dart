// Profil is shown once, whole (owner's screen recording, 21.12.2026): the
// spinner stands until the page's parts have answered, at most 2 s; once
// shown it never turns back into the spinner.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/widgets/hold_until_ready.dart';

Widget _app(bool ready) => MaterialApp(home: Scaffold(body: HoldUntilReady(ready: ready, child: const Text('page'))));

void main() {
  testWidgets('ready at once: the page, no spinner', (t) async {
    await t.pumpWidget(_app(true));
    expect(find.text('page'), findsOneWidget);
    expect(find.byKey(const ValueKey('page-hold')), findsNothing);
  });

  testWidgets('not ready: the spinner, then the page when it is', (t) async {
    await t.pumpWidget(_app(false));
    expect(find.byKey(const ValueKey('page-hold')), findsOneWidget);
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('page'), findsNothing);
    await t.pumpWidget(_app(true));
    expect(find.text('page'), findsOneWidget);
    // a later reload never brings the spinner back
    await t.pumpWidget(_app(false));
    expect(find.text('page'), findsOneWidget);
  });

  testWidgets('never longer than 2 s', (t) async {
    await t.pumpWidget(_app(false));
    await t.pump(const Duration(milliseconds: 1900));
    expect(find.text('page'), findsNothing);
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('page'), findsOneWidget);
  });

  test('wired: Profil waits for its card, cover, roles, UTEP and admin title', () {
    final src = File('lib/features/auth/presentation/profile_screen.dart').readAsStringSync();
    expect(src, contains('return HoldUntilReady(\n            ready: ready,'));
    for (final p in ['publicProfileProvider(user.id)', 'profileDetailsProvider(user.id)', 'myActivitiesProvider',
        'adbizMeProvider', 'isHeadAdminProvider', 'isFinanceAdminProvider']) {
      expect(src, contains('done(ref.watch($p))'), reason: p);
    }
    expect(HoldUntilReady.kPageHold, const Duration(seconds: 2));
  });
}
