import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable, ValueNotifier;
import 'package:flutter/widgets.dart';

import '../autofix/autofix.dart';
import '../autofix/autofix_logic.dart';
import 'top_diag_stub.dart' if (dart.library.js_interop) 'top_diag_web.dart' as web;

/// TEMPORARY measuring aid (owner, 18.12.2026: "Yüklər səhifəsində ilkin
/// açılışda görünüş səhv olur … kartı açıb geri qayıdanda düzəlir … ilk
/// açılışda və kartdan geri qayıdandan sonra MediaQuery.padding.top, ekran
/// ölçüsü, viewport meta və fon şəklinin yüklənmə vaxtını müqayisə et").
/// Draws nothing. For admins only ([enabled]), once per visit for each
/// phase — "cold" (the page's first frame + 1.5 s) and "return" (back from a
/// pushed page, + 0.6 s) — it writes the numbers to Admin → AutoFix. Taken
/// out again once the cause is fixed.
class TopDiagProbe extends StatefulWidget {
  final bool enabled;
  final String asset;
  /// The page's own scroll offset (Yüklər's list), sampled with the rest.
  final ValueListenable<double>? offset;
  const TopDiagProbe({super.key, required this.enabled, required this.asset, this.offset});

  static const title = 'Diag: Yüklər yuxarı';
  /// The list's offset from its metrics notifications (also a correction
  /// that sends no scroll notification).
  static final ValueNotifier<double> metricsOffset = ValueNotifier<double>(-1);
  static final Set<String> _sent = {};

  @override
  State<TopDiagProbe> createState() => _TopDiagProbeState();
}

class _TopDiagProbeState extends State<TopDiagProbe> {
  final _clock = Stopwatch()..start();
  int? _imageMs;
  final List<String> _offsets = [];

  void _sample() {
    final o = widget.offset?.value;
    _offsets.add('${_clock.elapsedMilliseconds}ms:${o == null ? '-' : o.toStringAsFixed(1)}/${TopDiagProbe.metricsOffset.value.toStringAsFixed(1)}');
  }
  bool? _wasCurrent;
  ImageStream? _stream;
  ImageStreamListener? _listener;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _check();
  }

  // The account is often known only after the page's first frame (enabled
  // turns true later): start then, too.
  @override
  void didUpdateWidget(TopDiagProbe old) {
    super.didUpdateWidget(old);
    if (widget.enabled && !old.enabled) _check();
  }

  void _check() {
    if (!widget.enabled) return;
    if (_stream == null) {
      _stream = AssetImage(widget.asset).resolve(createLocalImageConfiguration(context));
      _listener = ImageStreamListener((_, __) => _imageMs ??= _clock.elapsedMilliseconds);
      _stream!.addListener(_listener!);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final firstFrameMs = _clock.elapsedMilliseconds;
        _sample();
        Timer(const Duration(milliseconds: 300), _sample);
        Timer(const Duration(milliseconds: 1000), _sample);
        Timer(const Duration(milliseconds: 4000), () {
          _sample();
          _send('cold', firstFrameMs);
        });
      });
    }
    final current = ModalRoute.of(context)?.isCurrent ?? true;
    if (_wasCurrent == false && current) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _offsets.clear();
        _sample();
        Timer(const Duration(milliseconds: 600), () {
          _sample();
          _send('return', null);
        });
      });
    }
    _wasCurrent = current;
  }

  void _send(String phase, int? firstFrameMs) {
    if (!mounted || !TopDiagProbe._sent.add(phase)) return;
    final mq = MediaQuery.of(context);
    final detail = 'phase=$phase pad.top=${mq.padding.top} viewPad.top=${mq.viewPadding.top} '
        'pad.bottom=${mq.padding.bottom} size=${mq.size.width.toStringAsFixed(1)}x${mq.size.height.toStringAsFixed(1)} '
        'dpr=${mq.devicePixelRatio} firstFrame=${firstFrameMs ?? '-'}ms image=${_imageMs ?? 'not yet'}ms '
        'since=${_clock.elapsedMilliseconds}ms offset=[${_offsets.join(' ')}] | ${web.browserTopDiag()}';
    AutoFix.instance.capture('${TopDiagProbe.title} ($phase)', null,
        source: 'diag', forceKind: AutoFixKind.freeze, detail: detail);
  }

  @override
  void dispose() {
    if (_listener != null) _stream?.removeListener(_listener!);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
