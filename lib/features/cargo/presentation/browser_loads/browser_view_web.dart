import 'dart:async';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import 'browser_field.dart';
import 'browser_loads_html.dart';

String browserAssetUrl(String asset) => ui_web.assetManager.getAssetUrl(asset);

/// The page as real HTML in one box the browser itself scrolls: on iPhone the
/// battery saver holds a page's own drawing (Flutter's lists) to 30 frames a
/// second, not the browser's scrolling.
class BrowserPageView extends StatefulWidget {
  final String css;
  final Map<String, String> vars;
  final bool day;

  /// The floating bar's strip: a finger there never moves or taps the page.
  final double guardHeight;
  final List<PageBlock> blocks;
  final void Function(String action, String value) onTap;

  /// The end of the list is near and says that more follows (.wait[data-more]).
  final VoidCallback onNearEnd;

  /// The page pulled down at its top and let go (null = not on this page).
  final Future<void> Function()? onRefresh;

  /// A row marked data-sw pulled to the left past its limit / held down
  /// (Mesajlar: delete). The row stays aside until [onSwipe] is done.
  final Future<void> Function(String value)? onSwipe;
  final ValueChanged<String>? onHold;
  final ValueChanged<bool> onScrolling;

  /// The page's own class beside "blp" (its look on top of the shared one).
  final String cls;

  /// HTML that stands over the page once the block [floatAfter] has gone up
  /// out of view (TIR Bazarı's "Filtrlər").
  final String? floating;
  final String? floatAfter;

  /// … or once the page has gone this far from where it began (a chat's ⌄);
  /// [onPast] is told each time that changes.
  final double? floatPast;
  final ValueChanged<bool>? onPast;

  /// What moves while the HTML stays (a voice message's time and line):
  /// written into its [data-text] / [data-fill].
  final Map<String, ({String text, double fill})> live;

  /// The page's text fields by their data-in name.
  final Map<String, PageField> fields;

  /// The field to write in next; done each time the number changes.
  final (String, int)? focus;

  /// A field of the page is being written in (true) or no more (false).
  final ValueChanged<bool>? onWriting;

  /// The actions whose buttons are off now; their HTML stays as it is, so a
  /// field beside them keeps the caret and the keyboard.
  final Set<String> off;
  const BrowserPageView({
    super.key,
    required this.css,
    required this.vars,
    required this.day,
    required this.guardHeight,
    required this.blocks,
    required this.onTap,
    required this.onNearEnd,
    this.onRefresh,
    this.onSwipe,
    this.onHold,
    required this.onScrolling,
    this.cls = '',
    this.floating,
    this.floatAfter,
    this.floatPast,
    this.onPast,
    this.live = const {},
    this.fields = const {},
    this.focus,
    this.onWriting,
    this.off = const {},
  });

  @override
  State<BrowserPageView> createState() => _BrowserPageViewState();
}

class _BrowserPageViewState extends State<BrowserPageView> {
  final _hitKey = GlobalKey();
  final _blocks = <String, ({String html, web.HTMLElement el})>{};
  final _listeners = <(web.EventTarget, String, JSFunction)>[];
  web.HTMLElement? _root, _scr, _in, _white, _guard, _float;
  String? _floatHtml;
  web.ResizeObserver? _size;
  Timer? _still;
  bool _scrolling = false, _covered = false, _away = false, _past = false;
  double _top = 0;

  // Pulled down to refresh: where the finger began (null = not a pull).
  (double, double)? _from;
  double _pulled = 0;
  bool _refreshing = false;
  web.HTMLElement? _pull;

  /// The finger's way down that refreshes; the circle rests at [_pullRest].
  static const _pullWay = 130.0, _pullRest = 40.0;

  // A row under the finger (data-sw): pulled aside, or held down. Its block
  // is kept, not the row: the block stays when its HTML is written anew.
  web.HTMLElement? _row;
  String _rowValue = '';
  (double, double) _rowFrom = (0, 0);
  double _rowBy = 0;
  bool _rowMoves = false, _noClick = false;
  Timer? _held;

  /// The last 0.1 s of moves (time, x) for a quick flick.
  final _rowTrail = <(double, double)>[];

  /// The last [BrowserPageView.focus] done.
  int _focused = 0;
  bool _writing = false;
  Set<String> _off = const {};

  /// A counter was tapped and its list has not come yet ([_listUp]).
  bool _bringUp = false;

  /// The ad card shown now.
  int _ad = 0;

  /// The list goes on this far under the screen before more is asked for.
  static const _ahead = 1600;

  @override
  void didUpdateWidget(BrowserPageView old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _still?.cancel();
    _held?.cancel();
    _keepLight(false);
    if (_scrolling) {
      final tell = widget.onScrolling;
      scheduleMicrotask(() => tell(false));
    }
    if (_writing && widget.onWriting != null) {
      final tell = widget.onWriting!;
      scheduleMicrotask(() => tell(false));
    }
    _size?.disconnect();
    for (final (target, type, fn) in _listeners) {
      target.removeEventListener(type, fn);
    }
    super.dispose();
  }

  void _listen(web.EventTarget target, String type, void Function(web.Event) f, {bool capture = false}) {
    final fn = f.toJS;
    target.addEventListener(type, fn, web.AddEventListenerOptions(passive: true, capture: capture));
    _listeners.add((target, type, fn));
  }

  /// The phone's browser never darkens the day look by itself: Apple names the
  /// whole page's "only light" as the way out, so the page says it too while
  /// this one stands.
  void _keepLight(bool on) {
    final style = (web.document.documentElement as web.HTMLElement?)?.style;
    on ? style?.setProperty('color-scheme', 'only light') : style?.removeProperty('color-scheme');
  }

  web.HTMLElement _div(String cls, web.HTMLElement parent) {
    final e = web.document.createElement('div') as web.HTMLElement..className = cls;
    parent.appendChild(e);
    return e;
  }

  void _create(Object element) {
    if (!mounted) return;
    final root = _root = element as web.HTMLElement;
    root.appendChild(web.document.createElement('style')..textContent = widget.css);
    final road = _div('dayroad', root);
    road.appendChild(web.document.createElement('i'));
    _white = web.document.createElement('b') as web.HTMLElement;
    road.appendChild(_white!);
    final scr = _scr = _div('scr', root);
    final inner = _in = _div('in', scr);
    _div('sky', inner);
    _div('road', inner);
    _float = _div('float', root);
    _guard = _div('guard', root);
    _pull = _div('pull', root)..appendChild(web.document.createElement('i'));

    _listen(root, 'click', _onClick);
    _listen(scr, 'scroll', (_) => _onScroll());
    _listen(scr, 'touchstart', (e) {
      _pullStart(e as web.TouchEvent);
      _rowStart(e);
    });
    _listen(scr, 'touchmove', (e) {
      _pullMove(e as web.TouchEvent);
      _rowMove(e);
    });
    _listen(scr, 'touchend', (e) {
      _pullEnd(true);
      _rowEnd(true, e.timeStamp);
    });
    _listen(scr, 'touchcancel', (e) {
      _pullEnd(false);
      _rowEnd(false, e.timeStamp);
    });
    // The text fields: their keys are theirs alone, never the app's shortcuts.
    _listen(root, 'beforeinput', (e) => _typed(e, before: true));
    _listen(root, 'input', _typed);
    for (final type in ['keydown', 'keypress', 'keyup']) {
      _listen(root, type, _onKey);
    }
    _listen(root, 'focusin', (e) => _setWriting(_fieldAt(e) != null));
    _listen(root, 'focusout', (_) => _setWriting(false));
    // The ad cards' own sideways scroll ('scroll' does not bubble: capture).
    _listen(inner, 'scroll', (_) => _onAds(), capture: true);
    // A picture that did not come: once more from its original address, then
    // what stands under it (the initials). 'error' does not bubble: capture.
    _listen(root, 'error', (e) {
      final t = e.target;
      if (t == null || !t.instanceOfString('HTMLImageElement')) return;
      final img = t as web.HTMLImageElement;
      final original = img.getAttribute('data-o');
      if (original != null) {
        img.removeAttribute('data-o');
        img.src = original;
      } else {
        img.classList.add('bad');
      }
    }, capture: true);
    // A picture that has come (a banner's words appear together with it).
    _listen(root, 'load', (e) {
      final t = e.target;
      if (t != null && t.instanceOfString('HTMLImageElement')) (t as web.HTMLImageElement).classList.add('ok');
    }, capture: true);
    _size = web.ResizeObserver(((JSArray<web.ResizeObserverEntry> _, web.ResizeObserver __) => _onSize()).toJS)..observe(scr);
    // Letters that come later are of another width: measured once more.
    _listen(web.document.fonts, 'loadingdone', (_) => _fit(inner));
    unawaited(web.document.fonts.ready.toDart.then((_) {
      if (mounted) _fit(inner);
    }));
    _sync();
    _watchCover();
  }

  /// Off the screen (another tab, a load's page) the browser forgets how far
  /// a box was scrolled: put back when it is shown again.
  void _onSize() {
    final scr = _scr;
    if (scr == null) return;
    if (scr.clientHeight == 0) {
      _away = true;
      return;
    }
    if (_away) {
      _away = false;
      if (scr.scrollTop != _top) scr.scrollTop = _top;
      _revealType(_in!);
      _showAd();
    }
    // The phone's keyboard made the page shorter: the field stays in sight.
    if (_writing) {
      final page = scr.getBoundingClientRect(), field = web.document.activeElement?.getBoundingClientRect();
      if (field != null && field.bottom > page.bottom - 24) scr.scrollTop += field.bottom - page.bottom + 24;
    }
    _fit(_in!);
    _nearEnd();
  }

  void _pullStart(web.TouchEvent e) {
    _bringUp = false;
    final t = e.touches.item(0);
    _from = widget.onRefresh == null || t == null || e.touches.length != 1 || _covered || _refreshing || _scr!.scrollTop > 0
        ? null
        : (t.clientX.toDouble(), t.clientY.toDouble());
    _pulled = 0;
  }

  /// Follows the finger like the app's own refresh circle; the page itself
  /// moves only as far as the phone lets it. Nothing is prevented.
  void _pullMove(web.TouchEvent e) {
    final from = _from, t = e.touches.item(0);
    if (from == null || t == null) return;
    final dx = (t.clientX - from.$1).abs(), dy = t.clientY - from.$2;
    // Sideways (the load types, the ad cards), a second finger, or a list
    // that has begun to scroll: not a pull.
    if (e.touches.length != 1 || _scr!.scrollTop > 0 || (_pulled == 0 && dx > dy && dx > 8)) {
      _from = null;
      _pulled = 0;
      _showPull(0);
      return;
    }
    _pulled = dy < 8 ? 0 : dy;
    _showPull(_pulled / _pullWay);
  }

  void _pullEnd(bool letGo) {
    final go = letGo && _from != null && _pulled >= _pullWay && !_covered;
    _from = null;
    _pulled = 0;
    if (_refreshing) return;
    if (!go) return _showPull(0);
    _refreshing = true;
    _showPull(1);
    _pull!.classList.add('go');
    // At least long enough to be seen; the list has its own wait sign.
    Future.wait([widget.onRefresh!(), Future<void>.delayed(const Duration(milliseconds: 700))])
        .then<void>((_) {}, onError: (Object _) {})
        .whenComplete(() {
      _refreshing = false;
      _pull?.classList.remove('go');
      _showPull(0);
    });
  }

  void _showPull(double k) {
    final style = _pull?.style;
    if (style == null) return;
    final to = k.clamp(0.0, 1.5);
    style.visibility = to > 0 ? 'visible' : 'hidden';
    style.transform = 'translateY(${(to * (_pullRest + 41) - 41).toStringAsFixed(1)}px)';
    style.opacity = '${to.clamp(0.0, 1.0)}';
    style.setProperty('--turn', '${(to * 270).round()}deg');
  }

  void _rowStart(web.TouchEvent e) {
    _held?.cancel();
    _noClick = false;
    if (_rowMoves) return _rowEnd(false, e.timeStamp); // a second finger
    _row = null;
    final t = e.touches.item(0), at = e.target;
    if ((widget.onSwipe == null && widget.onHold == null) || t == null || e.touches.length != 1 || _covered || !_reaches()) return;
    if (at == null || !at.instanceOfString('Element')) return;
    final row = (at as web.Element).closest('[data-sw]') as web.HTMLElement?;
    if (row == null) return;
    _row = row.parentElement as web.HTMLElement?;
    _rowValue = row.getAttribute('data-sw')!;
    _rowFrom = (t.clientX.toDouble(), t.clientY.toDouble());
    _rowBy = 0;
    _rowTrail
      ..clear()
      ..add((e.timeStamp, _rowFrom.$1));
    if (widget.onHold == null) return;
    _held = Timer(const Duration(milliseconds: 500), () {
      if (!mounted || _row == null || _covered) return;
      _row = null;
      _from = null; // no longer a pull to refresh either
      _noClick = true;
      widget.onHold!(_rowValue);
    });
  }

  void _rowMove(web.TouchEvent e) {
    final row = _row, t = e.touches.item(0);
    if (row == null || t == null) return;
    _rowTrail
      ..add((e.timeStamp, t.clientX.toDouble()))
      ..removeWhere((m) => e.timeStamp - m.$1 > 100);
    final dx = _rowFrom.$1 - t.clientX, dy = (t.clientY - _rowFrom.$2).abs();
    if (dx.abs() > 18 || dy > 18) _held?.cancel();
    if (!_rowMoves) {
      if (dy > 18 && dy >= dx.abs()) _row = null; // the list scrolls
      if (_row == null || widget.onSwipe == null || dx < 18 || dx < dy) return;
      _rowMoves = true;
      _noClick = true;
      _rowFrom = (t.clientX.toDouble(), _rowFrom.$2);
      _scr!.style.overflowY = 'hidden'; // the list stands still meanwhile
      return;
    }
    _rowBy = (_rowFrom.$1 - t.clientX).clamp(0.0, row.clientWidth.toDouble());
    _rowTo(row, _rowBy, 0);
  }

  /// Past 40 % of the row, or a quick flick to the left, asks; anything else
  /// puts the row back (as Flutter's Dismissible).
  void _rowEnd(bool letGo, double now) {
    _held?.cancel();
    final row = _row;
    _row = null;
    if (!_rowMoves || row == null) return;
    _rowMoves = false;
    if (!_covered) _scr!.style.overflowY = 'auto';
    var speed = 0.0; // px a second to the left
    if (_rowTrail.length > 1 && now - _rowTrail.last.$1 < 100) {
      final a = _rowTrail.first, b = _rowTrail.last;
      if (b.$1 > a.$1) speed = (a.$2 - b.$2) / (b.$1 - a.$1) * 1000;
    }
    final go = letGo && _rowBy > 0 && speed > -700 && (speed > 700 || _rowBy > row.clientWidth * 0.4);
    if (!go) return _rowTo(row, 0, 200);
    final value = _rowValue;
    _rowTo(row, row.clientWidth.toDouble(), 200);
    Future<void>.delayed(const Duration(milliseconds: 200), () async {
      try {
        if (mounted) await widget.onSwipe?.call(value);
      } catch (_) {
      } finally {
        _rowTo(row, 0, 200);
      }
    });
  }

  void _rowTo(web.HTMLElement row, double by, int ms) {
    row.style.setProperty('--sm', '${ms}ms');
    row.style.setProperty('--sx', '${by.toStringAsFixed(1)}px');
  }

  void _onAds() {
    final ads = _in!.querySelector('.ads');
    if (_away || ads == null || ads.clientWidth == 0) return;
    final at = (ads.scrollLeft / ads.clientWidth).round();
    if (at == _ad) return;
    _ad = at;
    _dots();
  }

  void _dots() {
    final dots = _in!.querySelectorAll('.dots i');
    for (var i = 0; i < dots.length; i++) {
      (dots.item(i) as web.HTMLElement).classList.toggle('on', i == _ad);
    }
    // An ad's / a load's own pictures: "2 / 4".
    _in!.querySelector('[data-at]')?.textContent = '${_ad + 1}';
    _nearPhotos();
  }

  /// Only the picture shown is asked for in full (data-f), its neighbours as
  /// their light copy (data-p) — not all of them at once.
  void _nearPhotos() {
    final slides = _in!.querySelectorAll('.gal .sl');
    for (var i = 0; i < slides.length; i++) {
      final far = (i - _ad).abs();
      if (far > 1) continue;
      final slide = slides.item(i) as web.HTMLElement;
      for (final name in [if (far == 0) 'data-f', 'data-p']) {
        final img = slide.querySelector('img[$name]');
        if (img == null) continue;
        (img as web.HTMLImageElement).src = img.getAttribute(name)!;
        img.removeAttribute(name);
      }
    }
  }

  /// The arrows on the pictures.
  void _stepAd(int by) {
    final ads = _in!.querySelector('.ads');
    if (ads == null || ads.clientWidth == 0) return;
    final to = (_ad + by).clamp(0, ads.childElementCount - 1);
    ads.scrollTo(web.ScrollToOptions(left: (to * ads.clientWidth).toDouble(), behavior: 'smooth'));
  }

  /// The ad card shown before, after its block was written anew.
  void _showAd() {
    final ads = _in!.querySelector('.ads');
    if (ads == null || ads.clientWidth == 0) return;
    if (_ad >= ads.childElementCount) _ad = 0;
    ads.scrollLeft = (_ad * ads.clientWidth).toDouble();
    _dots();
  }

  void _onScroll() {
    final scr = _scr!;
    if (_away || scr.clientHeight == 0) return;
    // Gone more than a hair: the finger scrolls, it does not hold a row down.
    if ((scr.scrollTop - _top).abs() > 2) _held?.cancel();
    _top = scr.scrollTop;
    if (widget.day) _white!.style.opacity = '${(_top / 260).clamp(0.0, 1.0)}';
    if (!_scrolling) {
      _scrolling = true;
      widget.onScrolling(true);
    }
    _still?.cancel();
    _still = Timer(const Duration(milliseconds: 250), () {
      _scrolling = false;
      if (mounted) widget.onScrolling(false);
    });
    _floats();
    _nearEnd(scrolled: true);
  }

  /// Shows [BrowserPageView.floating] while the line it repeats is out of view.
  void _floats() {
    final past = widget.floatPast;
    if (past != null) {
      final now = _top.abs() > past;
      if (now == _past) return;
      _past = now;
      _float?.classList.toggle('on', now);
      // Never while Flutter is building.
      scheduleMicrotask(() {
        if (mounted) widget.onPast?.call(now);
      });
      return;
    }
    final line = _blocks[widget.floatAfter]?.el;
    _float?.classList.toggle('on', line != null && _top > line.offsetTop + line.offsetHeight);
  }

  /// data-more="scroll": asked for only when the page is moved (after an
  /// error, never by itself over and over).
  void _nearEnd({bool scrolled = false}) {
    final scr = _scr;
    if (scr == null || scr.clientHeight == 0) return;
    final more = _in!.querySelector('[data-more]');
    if (more == null || (!scrolled && more.getAttribute('data-more') == 'scroll')) return;
    // A page that begins at its end (a chat) counts its way up below zero.
    if (scr.scrollHeight - scr.scrollTop.abs() - scr.clientHeight < _ahead) {
      // Never while Flutter is building.
      scheduleMicrotask(() {
        if (mounted) widget.onNearEnd();
      });
    }
  }

  void _onClick(web.Event e) {
    if (_noClick || _covered || !mounted || !_reaches()) return;
    final t = e.target;
    if (t == null || !t.instanceOfString('Element')) return;
    final hit = (t as web.Element).closest('[data-a]');
    if (hit == null) return;
    final action = hit.getAttribute('data-a')!;
    final box = hit.getBoundingClientRect();
    browserTapBox = (box.left, box.top, box.width, box.height);
    if (action == 'step') return _stepAd(int.parse(hit.getAttribute('data-v')!));
    if (action == 'to-end') return _toEnd();
    if (action == 'photo-now') return widget.onTap('photo', '$_ad');
    if (action != 'top-list') widget.onTap(action, hit.getAttribute('data-v') ?? '');
    // The counters bring their list up ("carriers" also opens it: next frame).
    if (action == 'top-list' || action == 'carriers') {
      _bringUp = true;
      action == 'top-list' ? _listUp() : WidgetsBinding.instance.addPostFrameCallback((_) => _listUp());
    }
  }

  (web.HTMLInputElement, PageField)? _fieldAt(web.Event e) {
    final t = e.target;
    if (t == null || !t.instanceOfString('HTMLInputElement')) return null;
    final input = t as web.HTMLInputElement, field = widget.fields[input.getAttribute('data-in')];
    return field == null ? null : (input, field);
  }

  /// [before] a change: only where the caret stood (a paste's formatter asks).
  void _typed(web.Event e, {bool before = false}) {
    if (_fieldAt(e) case (final input, final field)) {
      final length = input.value.length;
      final now = TextEditingValue(
        text: input.value,
        selection: TextSelection(baseOffset: input.selectionStart ?? length, extentOffset: input.selectionEnd ?? length),
      );
      if (before) {
        field.text.value = now;
        return;
      }
      var value = now;
      for (final f in field.formats) {
        value = f.formatEditUpdate(field.text.value, value);
      }
      field.text.value = value;
      if (value.text == input.value) return;
      input.value = value.text;
      input.setSelectionRange(value.selection.start, value.selection.end);
    }
  }

  void _onKey(web.Event e) {
    final at = _fieldAt(e);
    if (at == null) return;
    e.stopPropagation();
    final key = e as web.KeyboardEvent;
    if (e.type != 'keydown' || key.key != 'Enter' || key.isComposing || key.repeat) return;
    final (input, field) = at;
    if (field.next != null) return _focusField(field.next!);
    input.blur();
    field.onSubmit?.call();
  }

  void _setWriting(bool on) {
    if (on == _writing) return;
    _writing = on;
    // Not inside a build: the page may lose the focus while it is rebuilt.
    scheduleMicrotask(() => widget.onWriting?.call(on));
  }

  void _focusField(String name) => (_in?.querySelector('[data-in="$name"]') as web.HTMLElement?)?.focus();

  /// The fields show what their controllers hold (cleared after saving).
  void _fillFields() {
    widget.fields.forEach((name, field) {
      final input = _in!.querySelector('[data-in="$name"]') as web.HTMLInputElement?;
      if (input != null && input.value != field.text.text) input.value = field.text.text;
    });
    final focus = widget.focus;
    if (focus == null || focus.$2 == _focused) return;
    _focused = focus.$2;
    _focusField(focus.$1);
  }

  /// Back to the newest message; a long way: most of it at once.
  void _toEnd() {
    final scr = _scr!;
    if (scr.scrollTop.abs() > 3000) scr.scrollTop = scr.scrollTop.sign * 1200;
    scr.scrollTo(web.ScrollToOptions(top: 0, behavior: 'smooth'));
  }

  /// While the list is still on its way the page is too short to go up to it:
  /// once more when it has come, unless a finger has moved the page meanwhile.
  void _listUp() {
    if (!_bringUp || !mounted) return;
    _bringUp = _in!.querySelector('.wait:not([data-more])') != null;
    _in!.querySelector('.head')?.scrollIntoView(web.ScrollIntoViewOptions(behavior: 'smooth', block: 'start'));
  }

  /// Whether a touch reaches this page: a sheet, a dialog or another page may
  /// lie over it, drawn by Flutter on a layer the browser lets touches through.
  bool _reaches() {
    final box = _hitKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize || box.size.isEmpty) return false;
    final result = HitTestResult();
    final at = box.localToGlobal(Offset(box.size.width / 2, box.size.height * 0.3));
    RendererBinding.instance.hitTestInView(result, at, View.of(context).viewId);
    return result.path.any((e) => identical(e.target, box));
  }

  /// Every frame Flutter draws (none while nothing moves) may have opened or
  /// closed something over the page.
  void _watchCover() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final covered = !_reaches();
      if (covered != _covered) {
        _covered = covered;
        _root!.style.pointerEvents = covered ? 'none' : 'auto';
        // The phone's keyboard goes with what covers the field.
        final at = web.document.activeElement;
        if (covered && at != null && _root!.contains(at)) (at as web.HTMLElement).blur();
        // Also stops a page still gliding under what has just opened.
        _scr!.style.overflowY = covered ? 'hidden' : 'auto';
      }
      _watchCover();
    });
  }

  void _sync() {
    final root = _root, inner = _in;
    if (root == null || inner == null) return;
    root.className = 'blp${widget.day ? ' day' : ''}${widget.cls.isEmpty ? '' : ' ${widget.cls}'}';
    _keepLight(widget.day);
    widget.vars.forEach((k, v) => root.style.setProperty(k, v));
    _guard!.style.height = '${widget.guardHeight}px';
    if (_floatHtml != widget.floating) {
      _floatHtml = widget.floating;
      _float!.innerHTML = (_floatHtml ?? '').toJS;
    }

    final wanted = <String>{};
    final fresh = <web.HTMLElement>[];
    web.Element? before = inner.querySelector(':scope>.road');
    for (final b in widget.blocks) {
      if (!wanted.add(b.key)) continue;
      final had = _blocks[b.key];
      final el = had?.el ?? (web.document.createElement('div') as web.HTMLElement);
      if (had?.html != b.html) {
        // Every value in it is escaped (browser_loads_html.dart).
        final side = el.querySelector('.types,.side')?.scrollLeft;
        final pictures = el.querySelectorAll('img');
        el.className = b.cls;
        el.innerHTML = b.html.toJS;
        if (had != null) _keepPictures(pictures, el);
        if (side != null) el.querySelector('.types,.side')?.scrollLeft = side;
        _blocks[b.key] = (html: b.html, el: el);
        fresh.add(el);
      }
      if (el.previousElementSibling != before || el.parentElement != inner) {
        inner.insertBefore(el, before?.nextSibling);
      }
      before = el;
    }
    for (final k in _blocks.keys.toList()) {
      if (!wanted.contains(k)) _blocks.remove(k)!.el.remove();
    }
    for (final el in fresh) {
      _revealType(el);
      if (_ad > 0 && el.querySelector('.ads') != null) _showAd();
      if (el.querySelector('.gal') != null) _nearPhotos();
    }
    widget.live.forEach((id, at) {
      final el = _blocks['m-$id']?.el;
      el?.querySelector('[data-text]')?.textContent = at.text;
      (el?.querySelector('[data-fill]') as web.HTMLElement?)?.style.width = '${(at.fill * 100).toStringAsFixed(1)}%';
    });
    if (widget.fields.isNotEmpty) _fillFields();
    if (_blocks.isNotEmpty && widget.off != _off) {
      for (final a in {..._off, ...widget.off}) {
        final buttons = inner.querySelectorAll('button[data-a="$a"]');
        for (var i = 0; i < buttons.length; i++) {
          (buttons.item(i) as web.HTMLButtonElement).disabled = widget.off.contains(a);
        }
      }
      _off = widget.off;
    }
    _fitAll(fresh);
    if (fresh.isNotEmpty) _listUp();
    _floats();
    _nearEnd();
  }

  /// A block written anew (a heart, the time) keeps the pictures it already
  /// shows: the same address = the same picture, not opened a second time.
  void _keepPictures(web.NodeList old, web.HTMLElement el) {
    final now = el.querySelectorAll('img');
    for (var i = 0; i < now.length && i < old.length; i++) {
      final a = old.item(i) as web.HTMLImageElement, b = now.item(i) as web.HTMLImageElement;
      if (!a.complete || a.classList.contains('bad') || a.getAttribute('src') != b.getAttribute('src')) continue;
      final cls = a.classList.contains('ok') ? '${b.className} ok' : b.className;
      b.getAttribute('style') == null ? a.removeAttribute('style') : a.setAttribute('style', b.getAttribute('style')!);
      a.className = cls;
      a.alt = b.alt;
      b.replaceWith(a);
    }
  }

  /// The chosen load type is brought into view (as CargoTypeTiles does).
  void _revealType(web.HTMLElement el) {
    final row = el.querySelector('.types') as web.HTMLElement?;
    final on = row?.querySelector('.on') as web.HTMLElement?;
    if (row == null || on == null || row.clientWidth == 0) return;
    final left = on.offsetLeft - row.offsetLeft;
    if (left >= row.scrollLeft && left + 64 <= row.scrollLeft + row.clientWidth) return;
    row.scrollLeft = left - (row.clientWidth - 64) / 2;
  }

  void _fit(web.HTMLElement el) => _fitAll([el]);

  /// Flutter's FittedBox(scaleDown): what is wider than its place shrinks.
  /// All sizes are read first, then written (one layout).
  void _fitAll(List<web.HTMLElement> parts) {
    if ((_scr?.clientWidth ?? 0) == 0) return;
    final todo = <(web.HTMLElement, double, int)>[];
    for (final el in parts) {
      final boxes = el.querySelectorAll('[data-fit]');
      for (var i = 0; i < boxes.length; i++) {
        final box = boxes.item(i) as web.HTMLElement;
        final child = box.firstElementChild as web.HTMLElement?;
        if (child == null || child.offsetWidth == 0) continue;
        final by = box.getAttribute('data-fit') ?? '';
        // The counters: as wide as the slogan's own whole text (statRowMaxWidth).
        var room = box.clientWidth;
        final like = by.isEmpty ? null : _in!.querySelector(by);
        if (like != null && like.scrollWidth < room) room = like.scrollWidth;
        todo.add((child, (room / child.offsetWidth).clamp(0.0, 1.0), child.offsetHeight));
      }
    }
    for (final (child, k, h) in todo) {
      child.style.transform = k >= 1 ? '' : 'scale(${k.toStringAsFixed(4)})';
      // The counters' row and the add button's plate also give back the height it no longer needs.
      final box = child.parentElement as web.HTMLElement;
      if (box.classList.contains('stats')) box.style.height = '${22 * k}px';
      if (box.classList.contains('low')) box.style.height = '${h * k}px';
    }
  }

  @override
  Widget build(BuildContext context) => Listener(
        key: _hitKey,
        behavior: HitTestBehavior.opaque,
        child: HtmlElementView.fromTagName(tagName: 'div', onElementCreated: _create),
      );
}
