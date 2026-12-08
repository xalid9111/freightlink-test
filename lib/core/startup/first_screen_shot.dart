import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/presentation/providers/auth_providers.dart';
import '../../features/cargo/data/cargo_feed_prefetch.dart';
import '../layout/desktop_layout.dart';
import '../theme/app_theme.dart';
import 'first_screen_shot_stub.dart' if (dart.library.js_interop) 'first_screen_shot_web.dart' as impl;

/// "Dərhal görünən ilk ekran" (owner, 08.12.2026, "B təsdiq"): on a phone the
/// app keeps a picture of the Yüklər page's first screen as the app itself
/// drew it (logo, map, load types, search, the bar), and web/index.html shows
/// that picture at once on the next open instead of the logo + spinner. The
/// app loads behind it and takes its place once the page is really drawn
/// (its first load cards; at most 1.5 s after the first frame) — the same
/// pixels, so nothing jumps; only the counters and the map come fresh.
///
/// Only on a phone, only for the Yüklər page opened at its top, only when the
/// start-up animation is not playing, only for the same account, day / night,
/// language, text size, colours and screen size; nothing kept = the logo as
/// before. The picture stays on this device (the browser's Cache Storage),
/// is never sent anywhere and is removed on sign-out / account change.

/// Taken this long after the first load cards, when nothing was touched.
const kFirstShotDelay = Duration(milliseconds: 2500);

/// A picture older than this is taken again (the next quiet start).
const kFirstShotMaxAge = Duration(hours: 6);

/// The picture's pixels per point at most (a 3x phone keeps 2x: lighter, the
/// same look at a glance — it is on screen for 1–2 s).
const kFirstShotMaxPixelRatio = 2.0;

/// What the picture depends on: account, day / night, colours, language,
/// text size. Any change = the kept picture is dropped.
String firstShotLook({
  required String? uid,
  required bool isDay,
  required int background,
  required int accent,
  required String locale,
  required double uiScale,
}) =>
    [uid ?? '', isDay ? 'day' : 'night', background.toRadixString(16), accent.toRadixString(16), locale, uiScale.toStringAsFixed(2)].join('|');

/// The kept picture's facts (written by web/index.html next to the picture).
class FirstShotMeta {
  const FirstShotMeta({required this.look, required this.at, required this.width, required this.height});

  final String look;
  final DateTime at;
  final double width;
  final double height;

  /// Null for anything unreadable (nothing kept = take one).
  static FirstShotMeta? parse(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final m = jsonDecode(raw);
      if (m is! Map || m['v'] != 1) return null;
      final look = m['look'], at = m['at'], w = m['w'], h = m['h'];
      if (look is! String || at is! num || w is! num || h is! num) return null;
      return FirstShotMeta(look: look, at: DateTime.fromMillisecondsSinceEpoch(at.toInt()), width: w.toDouble(), height: h.toDouble());
    } catch (_) {
      return null;
    }
  }
}

/// Whether the kept picture no longer fits this look (then it is dropped).
bool firstShotStale(FirstShotMeta? meta, String look) => meta != null && meta.look != look;

/// Whether to take the picture now. [touched] = any touch / scroll since the
/// start (the page may no longer be at its top, a sheet may be open).
bool firstShotWanted({
  required bool phone,
  required bool onLoads,
  required bool touched,
  required bool keyboard,
  required bool visible,
  required FirstShotMeta? meta,
  required String look,
  required Size size,
  required DateTime now,
}) {
  if (!phone || !onLoads || touched || keyboard || !visible) return false;
  if (meta == null || meta.look != look) return true;
  if ((meta.width - size.width).abs() > 2 || (meta.height - size.height).abs() > 2) return true;
  return now.difference(meta.at) > kFirstShotMaxAge;
}

/// The Yüklər page calls this when its first load card is built.
class FirstScreenShot {
  FirstScreenShot._();

  static bool _cards = false;
  static VoidCallback? _onCards;

  /// The first load cards are on the page: after one more frame the kept
  /// picture may go (the page under it is drawn), and a new one is planned.
  static void cardsBuilt() {
    if (_cards) return;
    _cards = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // One more frame, so the pictures on the page are drawn too.
      WidgetsBinding.instance.endOfFrame.then((_) => impl.firstScreenReady());
      _onCards?.call();
    });
  }

  /// When the kept picture appeared (ms since the page started loading), or null.
  static int? shownAt() => impl.firstScreenShownAt();
}

/// Wraps the whole app (main.dart builder): the boundary the picture is taken
/// from, and the rules when to take / drop it.
class FirstScreenShotScope extends ConsumerStatefulWidget {
  const FirstScreenShotScope({super.key, required this.locale, required this.uiScale, required this.child});

  final String locale;
  final double uiScale;
  final Widget child;

  @override
  ConsumerState<FirstScreenShotScope> createState() => _FirstScreenShotScopeState();
}

class _FirstScreenShotScopeState extends ConsumerState<FirstScreenShotScope> {
  final _boundary = GlobalKey();
  FirstShotMeta? _meta;
  bool _touched = false;
  bool _taken = false;
  Timer? _timer;
  String _look = '';

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) return;
    _meta = FirstShotMeta.parse(impl.firstScreenMeta());
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    FirstScreenShot._onCards = () {
      _timer?.cancel();
      _timer = Timer(kFirstShotDelay, _maybeTake);
    };
  }

  void _onPointer(PointerEvent e) {
    if (e is PointerDownEvent || e is PointerScrollEvent || e is PointerPanZoomStartEvent) {
      _touched = true;
      _stopWatching();
    }
  }

  void _stopWatching() {
    try {
      GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    } catch (_) {}
  }

  @override
  void dispose() {
    _timer?.cancel();
    FirstScreenShot._onCards = null;
    if (kIsWeb && !_touched) _stopWatching();
    super.dispose();
  }

  Future<void> _maybeTake() async {
    if (!mounted || _taken) return;
    final mq = MediaQuery.of(context);
    final phone = !isDesktopLayout(context) &&
        (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android);
    final wanted = firstShotWanted(
      phone: phone,
      onLoads: CargoFeedPrefetch.opensOnLoads(Uri.base),
      touched: _touched,
      keyboard: mq.viewInsets.bottom > 0,
      visible: WidgetsBinding.instance.lifecycleState == null || WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
      meta: _meta,
      look: _look,
      size: mq.size,
      now: DateTime.now(),
    );
    if (!wanted) return;
    _taken = true;
    try {
      final box = _boundary.currentContext?.findRenderObject();
      if (box is! RenderRepaintBoundary || !box.attached) return;
      final ratio = math.min(View.of(context).devicePixelRatio, kFirstShotMaxPixelRatio);
      final image = await box.toImage(pixelRatio: ratio);
      try {
        // Touched while it was being taken: the page may have moved.
        if (_touched) return;
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        if (data == null || _touched) return;
        impl.saveFirstScreen(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), image.width, image.height,
            jsonEncode({'look': _look, 'theme': AppColors.isDay ? 'day' : 'night'}));
      } finally {
        image.dispose();
      }
    } catch (_) {
      // Never a problem for the app: no picture = the logo next time.
    }
  }

  @override
  Widget build(BuildContext context) {
    _look = firstShotLook(
      uid: ref.watch(currentUserIdProvider),
      isDay: AppColors.isDay,
      background: AppColors.background.toARGB32(),
      accent: AppColors.accent.toARGB32(),
      locale: widget.locale,
      uiScale: widget.uiScale,
    );
    if (kIsWeb && firstShotStale(_meta, _look)) {
      // Signed out, another account, another language / colours / text size:
      // the old picture never shows again.
      _meta = null;
      impl.dropFirstScreen();
    }
    return RepaintBoundary(key: _boundary, child: widget.child);
  }
}
