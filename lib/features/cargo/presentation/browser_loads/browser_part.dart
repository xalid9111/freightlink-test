import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/perf/scroll_perf.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/deferred_page.dart';

/// Loads one browser-scrolled page's own part (only with the admin's switch
/// on); could it not be loaded, the switch goes off and the classic page shows.
class BrowserPart extends StatelessWidget {
  final String name;
  final Future<void> Function() load;
  final WidgetBuilder builder;
  const BrowserPart({super.key, required this.name, required this.load, required this.builder});

  static final _parts = <String, Future<void>>{};
  static final _ready = <String>{};

  static Future<void> _read(String name, Future<void> Function() load) =>
      _parts[name] ??= load().timeout(const Duration(seconds: 12)).then((_) {
        _ready.add(name);
      });

  /// Reads the part ahead, quietly, while its list stands on the screen and
  /// nobody touches it — so a card's first tap waits for no file. An error is
  /// forgotten (the page reads it on open).
  static void warm(String name, Future<void> Function() load) {
    unawaited(DeferredPage.preloadWhenIdle('browser-$name', () async {
        if (_ready.contains(name)) return;
        try {
          await _read(name, load);
        } catch (_) {
          _parts.remove(name);
          rethrow;
        }
      }));
  }

  @override
  Widget build(BuildContext context) {
    if (_ready.contains(name)) return builder(context);
    return FutureBuilder<void>(
      future: _read(name, load).catchError((Object _) {
        _parts.remove(name);
        PerfFlags.browserFeed.value = false;
      }),
      builder: (context, _) =>
          _ready.contains(name) ? builder(context) : ColoredBox(color: AppColors.background, child: const SizedBox.expand()),
    );
  }
}
