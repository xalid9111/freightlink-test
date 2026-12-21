import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter/gestures.dart' show GestureBinding, PointerEvent;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../autofix/autofix_platform_stub.dart'
    if (dart.library.js_interop) '../autofix/autofix_platform_web.dart'
    as platform;
import '../localization/locale_controller.dart';
import '../startup/startup_steps.dart';

/// Shows a page from a `deferred as` library: its code is downloaded only
/// the first time the page is opened (smaller first load of the app).
class DeferredPage extends StatefulWidget {
  final Future<void> Function() load;
  final WidgetBuilder builder;

  /// A name for the part (e.g. 'market'): once it has been loaded — by an
  /// earlier open or by [preloadWhenIdle] — the page shows at once, without
  /// the spinner's black frame (owner's screen recording, 21.12.2026).
  final String? part;
  const DeferredPage({super.key, required this.load, required this.builder, this.part});

  static final Set<String> _loaded = <String>{};

  /// Whether [part] is already loaded on this device in this visit.
  static bool isLoaded(String part) => _loaded.contains(part);

  @visibleForTesting
  static void forgetLoaded() => _loaded.clear();

  /// Loads [part] quietly in the background (owner, 21.12.2026: "TIR Bazarı
  /// keçidi" — the tab showed ~0.3 s of a black screen with a spinner while
  /// its part was downloaded): after start-up step 3 (the first screen and
  /// its data are done), and only once nobody has touched the screen for
  /// [quiet], so the short work of reading the part never falls into a
  /// scroll. Gives up after [giveUp] (the page then loads on open, as
  /// before); an error is ignored (the page loads on open, as before).
  static Future<void> preloadWhenIdle(String part, Future<void> Function() load,
      {Duration quiet = const Duration(seconds: 2), Duration giveUp = const Duration(minutes: 2)}) async {
    if (_loaded.contains(part)) return;
    await StartupSteps.reached(3);
    // Counted in 0.5 s ticks (no wall clock): a touch starts the quiet over.
    const tick = Duration(milliseconds: 500);
    final need = quiet.inMilliseconds ~/ tick.inMilliseconds;
    var left = giveUp.inMilliseconds ~/ tick.inMilliseconds;
    var quietTicks = 0;
    var touched = false;
    void touch(PointerEvent _) => touched = true;
    final router = GestureBinding.instance.pointerRouter..addGlobalRoute(touch);
    try {
      while (quietTicks < need) {
        if (_loaded.contains(part) || left-- <= 0) return;
        await Future<void>.delayed(tick);
        quietTicks = touched ? 0 : quietTicks + 1;
        touched = false;
      }
    } finally {
      router.removeGlobalRoute(touch);
    }
    if (_loaded.contains(part)) return;
    try {
      await load();
      _loaded.add(part);
    } catch (_) {}
  }

  @override
  State<DeferredPage> createState() => _DeferredPageState();
}

class _DeferredPageState extends State<DeferredPage> {
  late Future<void> _future = _load();
  bool _refreshing = false;

  /// A download that does not answer within 12 s shows the buttons below
  /// instead of an endless spinner (Yenidən cəhd · Yenilə · Geri).
  /// Right after a new version is published the old app code can still be
  /// cached while this part is new, so loading it FAILS: then fetch fresh
  /// files and reload the app once (session kept; pwa_guard.js gives up
  /// waiting after 4 s). If that was just done, the buttons show at once.
  Future<void> _load() async {
    _timedOut = false;
    try {
      await widget.load().timeout(const Duration(seconds: 12));
      final part = widget.part;
      if (part != null) DeferredPage._loaded.add(part);
    } on TimeoutException {
      _timedOut = true;
      rethrow;
    } catch (_) {
      if (platform.freshReload()) {
        await Future<void>.delayed(const Duration(seconds: 30));
      }
      rethrow;
    }
  }

  /// The last attempt hung (no answer in 12 s), it did not fail.
  bool _timedOut = false;

  void _retry() {
    // On the web a part download that never answered cannot be started
    // again from Dart: loadLibrary() waits for the same hung request (seen
    // in the browser test). So after a hang "Yenidən cəhd" refreshes the
    // app; after a real error it asks for the part again.
    if (kIsWeb && _timedOut) {
      _refreshApp();
      return;
    }
    final future = _load();
    setState(() {
      _future = future;
    });
  }

  void _refreshApp() {
    setState(() => _refreshing = true);
    // Fresh files + reload (max once in 2 minutes); otherwise a plain reload,
    // so the button never does nothing.
    if (!platform.freshReload()) platform.reloadPage();
  }

  @override
  Widget build(BuildContext context) {
    final part = widget.part;
    // Already loaded (an earlier open or the quiet preload): no spinner frame.
    if (part != null && DeferredPage._loaded.contains(part)) return widget.builder(context);
    return FutureBuilder<void>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.done && !snap.hasError) {
          return widget.builder(context);
        }
        if (snap.connectionState == ConnectionState.done && snap.hasError) {
          return Consumer(builder: (context, ref, _) {
            final strings = ref.watch(stringsProvider);
            return Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          strings.t('error_generic'),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          children: [
                            OutlinedButton(
                              onPressed: _refreshing ? null : _retry,
                              child: Text(strings.t('common_try_again')),
                            ),
                            if (kIsWeb)
                              TextButton(
                                onPressed: _refreshing ? null : _refreshApp,
                                child: Text(strings.t('tpw_refresh')),
                              ),
                            TextButton(
                              onPressed: _refreshing
                                  ? null
                                  : () {
                                      final router = GoRouter.of(context);
                                      if (router.canPop()) {
                                        router.pop();
                                      } else {
                                        router.go('/cargo');
                                      }
                                    },
                              child: Text(
                                MaterialLocalizations.of(
                                  context,
                                ).backButtonTooltip,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          });
        }
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      },
    );
  }
}
