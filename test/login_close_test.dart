// The login page's ✕ and language button take the tap on every screen height
// (owner's screenshot, 27.12.2026: "x basanda sayta geri dönmür"): on a short
// screen the form fills the page and its scroll area lay over both of them.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/core/localization/locale_controller.dart';
import 'package:freightlink/features/auth/domain/auth_repository.dart';
import 'package:freightlink/features/auth/presentation/login_screen.dart';
import 'package:freightlink/features/auth/presentation/widgets/auth_language_button.dart';
import 'package:freightlink/features/auth/presentation/providers/auth_providers.dart';

class _Auth implements AuthRepository {
  @override
  Future<Set<String>> oauthProviders() async => const {'google'};
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  // The app's real letters: the test font is twice as wide.
  setUpAll(() async {
    final bytes = File('assets/fonts/FreightLinkSans-Regular.ttf').readAsBytesSync();
    await (FontLoader('FreightLinkSans')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  final az = AppStrings(Map<String, String>.from(jsonDecode(File('assets/i18n/az.json').readAsStringSync()) as Map));

  Future<void> pump(WidgetTester t, double height, String from) async {
    t.view.physicalSize = Size(390, height);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final router = GoRouter(
      initialLocation: Uri(path: '/login', queryParameters: {'from': from}).toString(),
      routes: [
        GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
        GoRoute(path: '/cargo', builder: (_, __) => const Text('YUKLER')),
        GoRoute(path: '/market', builder: (_, __) => const Text('BAZAR')),
      ],
    );
    addTearDown(router.dispose);
    await t.pumpWidget(ProviderScope(
      overrides: [stringsProvider.overrideWithValue(az), authRepositoryProvider.overrideWithValue(_Auth())],
      child: MaterialApp.router(theme: ThemeData(fontFamily: 'FreightLinkSans'), routerConfig: router),
    ));
    await t.pumpAndSettle();
  }

  // 560 = a small phone, 640 = Safari with its bars (the owner's), 900 = tall.
  for (final h in [560.0, 640.0, 900.0]) {
    testWidgets('✕ closes the login page, $h pt tall', (t) async {
      await pump(t, h, '/profile');
      await t.tapAt(t.getCenter(find.byKey(const ValueKey('login-close'))));
      await t.pumpAndSettle();
      expect(find.text('YUKLER'), findsOneWidget);
    });

    testWidgets('the form scrolled: ✕ still goes back to the public page, $h pt tall', (t) async {
      await pump(t, h, '/market');
      await t.drag(find.byType(SingleChildScrollView), const Offset(0, -200));
      await t.pumpAndSettle();
      await t.tapAt(t.getCenter(find.byKey(const ValueKey('login-close'))));
      await t.pumpAndSettle();
      expect(find.text('BAZAR'), findsOneWidget);
    });

    testWidgets('the language button takes its tap, $h pt tall', (t) async {
      await pump(t, h, '/profile');
      expect(find.byType(AuthLanguageButton).hitTestable(), findsOneWidget);
    });
  }
}
