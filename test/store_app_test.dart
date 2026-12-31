// The phone apps for the stores (owner, 31.12.2026, stage 2): names, id,
// permissions, build tools — and the parts that did not work outside a browser.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/config/app_base_url_stub.dart';

import 'package:freightlink/core/config/store_app.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/features/market/domain/market_models.dart' show MarketPromoKind;
import 'package:freightlink/features/market/presentation/market_promo.dart';
import 'package:freightlink/features/promo/place_promo.dart';
import 'package:freightlink/core/startup/app_restart_native.dart' as restart;
import 'package:freightlink/core/startup/app_restart_scope.dart';
import 'package:freightlink/core/theme/app_theme.dart';
import 'package:freightlink/services/share_link.dart';
import 'package:go_router/go_router.dart';

String src(String p) => File(p).readAsStringSync();

void main() {
  test('Android: app.tirlink, "Tirlink", the tools Flutter 3.50 asks for', () {
    final g = src('android/app/build.gradle.kts');
    expect(g, contains('applicationId = "app.tirlink"'));
    expect(g, contains('namespace = "app.tirlink"'));
    expect(src('android/app/src/main/kotlin/app/tirlink/MainActivity.kt'), startsWith('package app.tirlink'));
    final s = src('android/settings.gradle.kts');
    expect(s, contains('id("com.android.application") version "9.3.1"'));
    expect(s, contains('id("org.jetbrains.kotlin.android") version "2.4.20"'));
    expect(src('android/gradle/wrapper/gradle-wrapper.properties'), contains('gradle-9.5.0-all.zip'));
    // Without it the build stops (file_picker 8 asks for Android 34).
    expect(src('android/build.gradle.kts'), contains('"compileSdkVersion"(36)'));
    final m = src('android/app/src/main/AndroidManifest.xml');
    expect(m, contains('android:label="Tirlink"'));
    expect(m, contains('android.permission.ACCESS_FINE_LOCATION'));
    expect(m, isNot(contains('BACKGROUND_LOCATION')));
  });

  test('iPhone: app.tirlink, "Tirlink", iOS 15, a reason for every permission', () {
    final p = src('ios/Runner.xcodeproj/project.pbxproj');
    expect(p, contains('PRODUCT_BUNDLE_IDENTIFIER = app.tirlink;'));
    expect(p, isNot(contains('freightlink.freightlink')));
    expect(p, isNot(contains('IPHONEOS_DEPLOYMENT_TARGET = 13.0')));
    final i = src('ios/Runner/Info.plist');
    expect(i, isNot(contains('reightlink')));
    for (final k in ['NSLocationWhenInUse', 'NSCamera', 'NSPhotoLibrary', 'NSMicrophone']) {
      expect(i, contains('${k}UsageDescription'));
    }
  });

  test('the sign-in page comes back to an address both apps answer', () {
    final u = Uri.parse(appBaseUrl()!);
    expect(src('android/app/src/main/AndroidManifest.xml'), contains('android:scheme="${u.scheme}" android:host="${u.host}"'));
    expect(src('ios/Runner/Info.plist'), contains('<string>${u.scheme}</string>'));
  });

  test('a shared link outside a browser is the site\'s (it threw before)', () {
    expect(appPageLink('/market/l/1'), 'https://tirlink.app/#/market/l/1');
    for (final f in ['lib/features/market/presentation/market_detail_screen.dart', 'lib/features/ads/presentation/public_profile_screen.dart']) {
      expect(src(f), isNot(contains('Uri.base')));
    }
  });

  test('nothing is sold in the stores\' apps; the site is never built as one', () {
    expect(isStoreApp, isFalse, reason: 'no define = the site, as before');
    expect(src('.github/workflows/deploy.yml'), isNot(contains('STORE_APP')));
    expect(src('.github/workflows/android-build.yml'), contains('--dart-define=STORE_APP=true'));
    final ad = src('lib/features/market/presentation/market_detail_screen.dart');
    expect(ad, contains('if (signedIn && !isStoreApp && l.status == MarketStatus.active)'));
    expect(ad, contains('if (active && !isStoreApp)'));
    expect(ad, contains('l.status == MarketStatus.active && !isStoreApp ? _vipButton'));
    expect(src('lib/features/auth/presentation/profile_screen.dart'), contains('if (hasOrders && !isStoreApp)'));
  });

  testWidgets('the promotion block and sheet: on the site yes, in the stores\' apps no', (t) async {
    addTearDown(() => storeAppForTest = null);
    storeAppForTest = true;
    late BuildContext ctx;
    await t.pumpWidget(ProviderScope(
        child: MaterialApp(
            home: Scaffold(
                body: Builder(builder: (c) {
      ctx = c;
      return PlacePromoSection(s: const AppStrings({}), target: PlaceTarget.service, id: 'x', open: true);
    })))));
    expect(find.byKey(const ValueKey('pp-section-service')), findsNothing);
    await showPromoSheet(ctx, const AppStrings({}), PlacePromoTarget(PlaceTarget.service, 'x', null), MarketPromoKind.vip);
    await t.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('day / night in a phone app: drawn afresh, the open page kept', (t) async {
    var loads = 0;
    final navKey = GlobalKey<NavigatorState>();
    await t.pumpWidget(AppRestartScope(
      beforeRestart: () async {
        loads++;
        AppColors.use(AppPalette.light);
      },
      builder: (at) => _App(navKey: navKey, openAt: at),
    ));
    addTearDown(() => AppColors.use(AppPalette.dark));
    await t.pumpAndSettle();
    expect(find.text('home night'), findsOneWidget);
    navKey.currentContext!.push('/settings');
    await t.pumpAndSettle();
    expect(find.text('settings night'), findsOneWidget);

    restart.reloadPage();
    await t.pumpAndSettle();
    expect(loads, 1);
    expect(find.text('settings day'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}

class _App extends StatefulWidget {
  final GlobalKey<NavigatorState> navKey;
  final String? openAt;
  const _App({required this.navKey, this.openAt});
  @override
  State<_App> createState() => _AppState();
}

class _AppState extends State<_App> {
  late final router = GoRouter(navigatorKey: widget.navKey, routes: [
    GoRoute(path: '/', builder: (_, __) => _page('home')),
    GoRoute(path: '/settings', builder: (_, __) => _page('settings')),
  ]);
  Widget _page(String n) => Scaffold(body: Text('$n ${AppColors.isDay ? 'day' : 'night'}'));

  @override
  Widget build(BuildContext context) {
    AppRestartScope.attach(router, widget.openAt);
    return MaterialApp.router(routerConfig: router);
  }
}
