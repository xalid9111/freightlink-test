import 'dart:async';

import 'package:flutter/material.dart';

/// A page shown ONCE, when what decides its layout has answered (owner's
/// screen recording, 21.12.2026: Profil opened with "T" and an empty cover,
/// then the photo, the cover and the admin card's title came one after
/// another and the cards below moved). Until [ready] — at most [hold] — the
/// spinner stands; once the page is shown it stays (later reloads never turn
/// it back into the spinner).
class HoldUntilReady extends StatefulWidget {
  final bool ready;
  final Widget child;
  final Duration hold;
  const HoldUntilReady({super.key, required this.ready, required this.child, this.hold = kPageHold});

  /// The longest wait: after it the page shows what has come (as before).
  static const kPageHold = Duration(seconds: 2);

  @override
  State<HoldUntilReady> createState() => _HoldUntilReadyState();
}

class _HoldUntilReadyState extends State<HoldUntilReady> {
  bool _shown = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _shown = widget.ready;
    if (!_shown) {
      _timer = Timer(widget.hold, () {
        if (mounted) setState(() => _shown = true);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.ready) {
      _shown = true;
      _timer?.cancel();
    }
    if (!_shown) return const Center(key: ValueKey('page-hold'), child: CircularProgressIndicator());
    return widget.child;
  }
}
