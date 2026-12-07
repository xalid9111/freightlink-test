import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// Owner, 07.12.2026: a UTEP notice tapped on Bildirişlər turned the page
/// black and the Profil tab stopped answering. The app's shape: tabs in a
/// StatefulShellRoute, /notifications on the root navigator, the UTEP panel
/// inside the Profil branch. Opened with go (as AppNotice.opensInTab says)
/// the panel shows inside the Profil tab and every tab keeps working.
void main() {
  testWidgets('a notice opens a Profil-tab page with go: panel shows, tabs keep working', (t) async {
    final root = GlobalKey<NavigatorState>();
    final r = GoRouter(navigatorKey: root, initialLocation: '/cargo', routes: [
      StatefulShellRoute.indexedStack(
        builder: (c, s, shell) => Scaffold(
          body: shell,
          bottomNavigationBar: Row(children: [
            TextButton(key: const ValueKey('tab0'), onPressed: () => shell.goBranch(0, initialLocation: shell.currentIndex == 0), child: const Text('Yüklər')),
            TextButton(key: const ValueKey('tab1'), onPressed: () => shell.goBranch(1, initialLocation: shell.currentIndex == 1), child: const Text('Profil')),
          ]),
        ),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/cargo', builder: (c, s) => Center(child: TextButton(onPressed: () => c.push('/notifications'), child: const Text('bell')))),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/profile', builder: (c, s) => const Center(child: Text('PROFILE')), routes: [
              GoRoute(path: 'adbiz/company/:id', builder: (c, s) => const Center(child: Text('UTEP PANEL'))),
            ]),
          ]),
        ],
      ),
      GoRoute(
        path: '/notifications',
        parentNavigatorKey: root,
        builder: (c, s) => Scaffold(body: TextButton(onPressed: () => c.go('/profile/adbiz/company/42'), child: const Text('notice'))),
      ),
    ]);
    await t.pumpWidget(MaterialApp.router(routerConfig: r));
    await t.tap(find.text('bell'));
    await t.pumpAndSettle();
    await t.tap(find.text('notice'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.text('UTEP PANEL').hitTestable(), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('tab0')));
    await t.pumpAndSettle();
    expect(find.text('bell').hitTestable(), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('tab1')));
    await t.pumpAndSettle();
    expect(find.text('UTEP PANEL').hitTestable(), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('tab1')));
    await t.pumpAndSettle();
    expect(find.text('PROFILE').hitTestable(), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
