import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/core/localization/locale_controller.dart';
import 'package:freightlink/core/widgets/deferred_page.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets(
    'stalled market load can be retried and a late result is ignored',
    (tester) async {
      final stalled = Completer<void>();
      final retry = Completer<void>();
      var attempts = 0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stringsProvider.overrideWithValue(
              const AppStrings({
                'error_generic': 'Could not load',
                'common_try_again': 'Try again',
              }),
            ),
          ],
          child: MaterialApp(
            home: DeferredPage(
              load: () => ++attempts == 1 ? stalled.future : retry.future,
              builder: (_) => const Text('Market'),
            ),
          ),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.pump(const Duration(seconds: 12));
      await tester.pump();
      expect(find.text('Could not load'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      await tester.tap(find.text('Try again'));
      await tester.pump();
      expect(attempts, 2);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      stalled.complete();
      await tester.pump();
      expect(find.text('Market'), findsNothing);
      retry.complete();
      await tester.pump();
      expect(find.text('Market'), findsOneWidget);
    },
  );

  testWidgets('a failed direct market link can return to cargo', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/market',
      routes: [
        GoRoute(
          path: '/cargo',
          builder: (_, __) => const Scaffold(body: Text('Cargo')),
        ),
        GoRoute(
          path: '/market',
          builder: (_, __) => DeferredPage(
            load: () async => throw StateError('Download failed'),
            builder: (_) => const Text('Market'),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          stringsProvider.overrideWithValue(const AppStrings({})),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Cargo'), findsOneWidget);
  });

  test('guards: stale-app fresh reload kept, 4 s web limit, direct links', () {
    final page = File('lib/core/widgets/deferred_page.dart').readAsStringSync();
    expect(page.contains('.timeout(const Duration(seconds: 12))'), isTrue);
    // A real load ERROR (new version published) still reloads fresh once
    // by itself; only a timeout goes straight to the buttons.
    expect(page.contains('on TimeoutException {'), isTrue);
    expect(
      RegExp(r'if \(platform\.freshReload\(\)\)\s*\{?\s*await Future<void>\.delayed\(')
          .hasMatch(page),
      isTrue,
    );
    // After a hang the web retry reloads the app (loadLibrary would wait on
    // the same hung request); the refresh button never does nothing.
    expect(page.contains('if (kIsWeb && _timedOut) {'), isTrue);
    expect(page.contains('if (!platform.freshReload()) platform.reloadPage();'), isTrue);
    final js = File('web/pwa_guard.js').readAsStringSync();
    expect(js.contains('setTimeout(resolve, 4000)'), isTrue);
    expect(js.contains('Promise.race([downloads, deadline])'), isTrue);
    final html = File('web/404.html').readAsStringSync();
    expect(html.contains("window.location.replace('/#' + route + search)"), isTrue);
    expect(html.contains('TırLink'), isTrue);
    expect(html.contains('TirLink'), isFalse);
  });
}
