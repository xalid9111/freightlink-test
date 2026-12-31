import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/features/adbiz/data/adbiz_repository.dart';
import 'package:freightlink/features/adbiz/domain/adbiz_models.dart';
import 'package:freightlink/features/adbiz/presentation/adbiz_gate.dart';
import 'package:freightlink/features/auth/presentation/providers/auth_providers.dart';
import 'package:go_router/go_router.dart';

/// Owner, 31.12.2026: UTEP Reklam opens only for the Baş admin and the
/// people he added; anybody else's typed address lands on Profil.
class _Repo implements AdbizRepository {
  final List<Object?> answers; // the last one stays; an Exception is thrown
  int asked = 0;
  _Repo(this.answers);

  @override
  Future<AdbizMe?> me() async {
    final a = answers[asked < answers.length ? asked : answers.length - 1];
    asked++;
    if (a is Exception) throw a;
    return a as AdbizMe?;
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

const _chief = AdbizMe(chief: true);
const _worker = AdbizMe(companyId: 'c', role: 'worker');
const _chiefWorker = AdbizMe(chief: true, companyId: 'c', role: 'worker');

Future<GoRouter> _open(WidgetTester t, _Repo repo, String at) async {
  Widget page(String text, {bool notebook = false}) =>
      AdbizGate(notebook: notebook, load: () async {}, builder: (_) => Scaffold(body: Text(text)));
  final r = GoRouter(initialLocation: at, routes: [
    GoRoute(path: '/profile', builder: (c, s) => const Scaffold(body: Text('PROFILE')), routes: [
      GoRoute(path: 'adbiz', builder: (c, s) => page('NOTEBOOK', notebook: true), routes: [
        GoRoute(path: 'admin', builder: (c, s) => page('ADMIN')),
        GoRoute(path: 'company/:id', builder: (c, s) => page('COMPANY')),
        GoRoute(path: 'account', builder: (c, s) => page('ACCOUNT')),
      ]),
    ]),
  ]);
  addTearDown(r.dispose);
  await t.pumpWidget(ProviderScope(overrides: [
    currentUserIdProvider.overrideWithValue('me'),
    adbizRepositoryProvider.overrideWithValue(repo),
  ], child: MaterialApp.router(routerConfig: r)));
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
  return r;
}

void _shows(String text) {
  for (final p in ['PROFILE', 'NOTEBOOK', 'ADMIN', 'COMPANY', 'ACCOUNT']) {
    expect(find.text(p), p == text ? findsOneWidget : findsNothing, reason: p);
  }
}

void main() {
  for (final at in ['/profile/adbiz', '/profile/adbiz/admin', '/profile/adbiz/company/x', '/profile/adbiz/account']) {
    testWidgets('not added: $at lands on Profil', (t) async {
      await _open(t, _Repo([null]), at);
      _shows('PROFILE');
    });
  }

  testWidgets('a worker: his pages as before', (t) async {
    final repo = _Repo([_worker]);
    final r = await _open(t, repo, '/profile/adbiz');
    _shows('NOTEBOOK');
    r.push('/profile/adbiz/account');
    await t.pumpAndSettle();
    _shows('ACCOUNT');
    r.pop();
    await t.pumpAndSettle();
    _shows('NOTEBOOK');
    expect(repo.asked, 1);
  });

  testWidgets('the Baş admin: the notebook address goes to Reklam idarəetməsi, back to Profil', (t) async {
    final r = await _open(t, _Repo([_chief]), '/profile/adbiz');
    _shows('ADMIN');
    r.pop();
    await t.pumpAndSettle();
    _shows('PROFILE');
  });

  testWidgets('the Baş admin: a company link stays, its back never circles', (t) async {
    final r = await _open(t, _Repo([_chief]), '/profile/adbiz/company/x');
    _shows('COMPANY');
    r.pop();
    await t.pumpAndSettle();
    _shows('PROFILE');
  });

  testWidgets('the Baş admin who is a worker too keeps his notebook', (t) async {
    await _open(t, _Repo([_chiefWorker]), '/profile/adbiz');
    _shows('NOTEBOOK');
  });

  testWidgets('no internet never throws a worker out; one added a moment ago gets in', (t) async {
    await _open(t, _Repo([Exception('net')]), '/profile/adbiz');
    _shows('NOTEBOOK');
    await t.pumpWidget(const SizedBox());
    await _open(t, _Repo([null, _worker]), '/profile/adbiz');
    _shows('NOTEBOOK');
  });

  test('every UTEP address stands behind the gate', () {
    final src = File('lib/core/router/app_router.dart').readAsStringSync();
    final all = RegExp(r'DeferredPage\(load: ab_\w+\.loadLibrary').allMatches(src).length;
    final gated = RegExp(r'AdbizGate\((notebook: true, )?load: ab_(\w+)\.loadLibrary, builder: \(_\) => DeferredPage\(load: ab_\2\.loadLibrary')
        .allMatches(src)
        .length;
    expect(all, 6);
    expect(gated, all);
  });
}
