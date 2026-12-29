import 'package:flutter/widgets.dart';

import 'browser_field.dart';
import 'browser_loads_html.dart';

/// Outside the browser there is no page to scroll (tests; the store app keeps
/// the classic page).
String browserAssetUrl(String asset) => 'assets/$asset';

class BrowserPageView extends StatelessWidget {
  final String css;
  final Map<String, String> vars;
  final bool day;
  final double guardHeight;
  final List<PageBlock> blocks;
  final void Function(String action, String value) onTap;
  final VoidCallback onNearEnd;
  final Future<void> Function()? onRefresh;
  final Future<void> Function(String value)? onSwipe;
  final ValueChanged<String>? onHold;
  final ValueChanged<bool> onScrolling;
  final String cls;
  final String? floating, floatAfter;
  final double? floatPast;
  final ValueChanged<bool>? onPast;
  final Map<String, ({String text, double fill})> live;
  final Map<String, PageField> fields;
  final (String, int)? focus;
  final ValueChanged<bool>? onWriting;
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
  Widget build(BuildContext context) => const SizedBox.expand();
}
