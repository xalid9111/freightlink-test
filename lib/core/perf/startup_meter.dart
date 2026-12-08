import 'dart:async';

import 'package:flutter/widgets.dart';

import '../autofix/autofix.dart';
import '../autofix/autofix_logic.dart';
import '../startup/first_screen_shot.dart';
import 'net_log.dart';
import 'startup_timing_stub.dart' if (dart.library.js_interop) 'startup_timing_web.dart' as timing;

/// Title of the AutoFix record of a slow start.
const kStartupReportTitle = 'Startup slow (açılış gecikir)';

/// A start counts as slow when the first screen came after this …
const kStartupSlowFrameMs = 2500;

/// … or the first load cards after this (ms since the page started loading).
const kStartupSlowCardsMs = 4000;

/// Açılış ölçən (owner, 07.12.2026: "açılış səhifəsi çox gecikir … 2
/// təsdiq"): measures each step of the start on the user's own device — the
/// page, main.dart.js, the drawing engine (CanvasKit), Dart's main(), runApp,
/// the first screen, the first load cards — and writes a slow start into
/// Admin → AutoFix with the slowest server answers, so the real cause is
/// seen before anything is changed. Measures only; changes nothing.
class StartupMeter {
  StartupMeter._();

  static final Map<String, int> _marks = {};
  // Set at the first mark (main): a static is otherwise made only when first read.
  static DateTime? _wall;
  static bool _done = false;
  static Timer? _timeout;

  /// Records [name] once, in ms since the page started loading.
  static void mark(String name) {
    _wall ??= DateTime.now().subtract(Duration(milliseconds: timing.startupNow().clamp(0, 600000).round()));
    if (_done || _marks.containsKey(name)) return;
    final t = timing.startupNow();
    if (t < 0) return;
    _marks[name] = t.round();
    if (name == 'frame') {
      // Opened on another page: no cards come — judge by the first screen.
      _timeout = Timer(const Duration(seconds: 20), _finish);
    }
    if (name == 'cards') WidgetsBinding.instance.addPostFrameCallback((_) => _finish());
  }

  static void _finish() {
    if (_done) return;
    _done = true;
    _timeout?.cancel();
    // When the kept first-screen picture appeared (owner, 08.12.2026), if it did.
    final shot = FirstScreenShot.shownAt();
    if (shot != null) _marks['shot'] = shot;
    final frame = _marks['frame'];
    final cards = _marks['cards'];
    if (!startupSlow(frame: frame, cards: cards)) return;
    final net = NetLog.slowestSince(_wall ?? DateTime.now(), max: 4);
    AutoFix.instance.capture(kStartupReportTitle, null,
        source: 'perf',
        forceKind: AutoFixKind.freeze,
        detail: startupDetail(_marks, timing.startupPageTimes(), netText(net)));
  }

  /// Visible for tests.
  static Map<String, int> get marks => Map.unmodifiable(_marks);
}

/// Slow = the first screen after [kStartupSlowFrameMs] or the first cards
/// after [kStartupSlowCardsMs]. Nothing measured = not slow.
bool startupSlow({int? frame, int? cards}) =>
    (frame != null && frame > kStartupSlowFrameMs) || (cards != null && cards > kStartupSlowCardsMs);

/// "frame=2900ms cards=4100ms [shot=600ms] | dart=1500 runApp=2600 | html=… js=… wasm=…
/// standalone=1 | net=…" — every step in ms since the page started loading.
String startupDetail(Map<String, int> marks, Map<String, Object> page, String net) {
  String m(String k) => marks[k] == null ? '-' : '${marks[k]}ms';
  final pageText = [for (final k in ['html', 'dom', 'js', 'wasm', 'standalone']) if (page[k] != null) '$k=${page[k]}'].join(' ');
  final shot = marks['shot'] == null ? '' : ' shot=${marks['shot']}ms';
  return 'frame=${m('frame')} cards=${m('cards')}$shot | dart=${m('dart')} runApp=${m('runApp')} | '
      '${pageText.isEmpty ? '-' : pageText} | net=$net';
}
