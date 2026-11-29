import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../autofix/autofix_platform_stub.dart'
    if (dart.library.js_interop) '../autofix/autofix_platform_web.dart'
    as platform;
import '../localization/locale_controller.dart';

/// Shows a page from a `deferred as` library: its code is downloaded only
/// the first time the page is opened (smaller first load of the app).
class DeferredPage extends StatefulWidget {
  final Future<void> Function() load;
  final WidgetBuilder builder;
  const DeferredPage({super.key, required this.load, required this.builder});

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
