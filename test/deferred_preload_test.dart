// TIR Bazarı opens without the black spinner frame (owner's screen recording,
// 21.12.2026): its part is read quietly after start-up, only while the screen
// is not touched; a page whose part is loaded shows at once.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/startup/startup_steps.dart';
import 'package:freightlink/core/widgets/deferred_page.dart';

void main() {
  setUp(() {
    DeferredPage.forgetLoaded();
    StartupSteps.resetForTest();
  });

  testWidgets('a loaded part shows its page at once (no spinner frame)', (t) async {
    var calls = 0;
    Future<void> load() async => calls++;
    await DeferredPage.preloadWhenIdle('m', load, quiet: Duration.zero);
    expect(DeferredPage.isLoaded('m'), isTrue);
    await t.pumpWidget(MaterialApp(home: DeferredPage(part: 'm', load: load, builder: (_) => const Text('page'))));
    expect(find.text('page'), findsOneWidget, reason: 'first frame, no spinner');
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('not loaded yet: the spinner first, as before; then remembered', (t) async {
    final c = Completer<void>();
    await t.pumpWidget(MaterialApp(home: DeferredPage(part: 'm', load: () => c.future, builder: (_) => const Text('page'))));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    c.complete();
    await t.pump();
    await t.pump();
    expect(find.text('page'), findsOneWidget);
    expect(DeferredPage.isLoaded('m'), isTrue);
  });

  testWidgets('the preload waits for start-up step 3 and a quiet screen', (t) async {
    StartupSteps.resetForTest(gated: true);
    var loaded = false;
    await t.pumpWidget(const MaterialApp(home: SizedBox()));
    unawaited(DeferredPage.preloadWhenIdle('m', () async => loaded = true, quiet: const Duration(seconds: 2)));
    await t.pump(const Duration(seconds: 10));
    expect(loaded, isFalse, reason: 'step 3 not reached');
    StartupSteps.releaseAll();
    await t.pump(const Duration(milliseconds: 500));
    // somebody touches the screen: no loading meanwhile
    final g = await t.startGesture(const Offset(10, 10));
    for (var i = 0; i < 6; i++) {
      await g.moveBy(const Offset(0, 5));
      await t.pump(const Duration(milliseconds: 500));
      expect(loaded, isFalse);
    }
    await g.up();
    await t.pump(const Duration(seconds: 1));
    expect(loaded, isFalse, reason: 'only 1 s quiet');
    await t.pump(const Duration(seconds: 2));
    expect(loaded, isTrue);
    expect(DeferredPage.isLoaded('m'), isTrue);
  });

  testWidgets('a failed preload changes nothing (the page loads on open)', (t) async {
    await DeferredPage.preloadWhenIdle('m', () async => throw StateError('offline'), quiet: Duration.zero);
    expect(DeferredPage.isLoaded('m'), isFalse);
  });

  test('wired: every TIR Bazarı page is the "market" part, preloaded on the web after start', () {
    final router = File('lib/core/router/app_router.dart').readAsStringSync();
    expect(RegExp(r"part: 'market',\s*load: market\.loadLibrary").allMatches(router).length, 6);
    expect(router, contains("DeferredPage.preloadWhenIdle('market', market.loadLibrary)"));
    final main = File('lib/main.dart').readAsStringSync();
    expect(main, contains('if (kIsWeb) unawaited(preloadMarketPart());'));
  });
}
