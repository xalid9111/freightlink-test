import 'package:flutter/material.dart';

import '../../core/router/floating_nav.dart';
import '../../core/theme/app_theme.dart';
import '../cargo/presentation/browser_loads/browser_field.dart';
import '../cargo/presentation/browser_loads/browser_loads_html.dart';
import '../cargo/presentation/browser_loads/browser_parts.dart';
import '../cargo/presentation/browser_loads/browser_view_stub.dart'
    if (dart.library.js_interop) '../cargo/presentation/browser_loads/browser_view_web.dart';
import '../favorites/browser_lists/browser_lists_html.dart';
import 'work_html.dart';

/// The common frame of these pages: colours, the text size, the room around.
class WorkPageView extends StatelessWidget {
  static final _base = browserPageCss(asset: browserAssetUrl) + browserListsCss + workCss;
  final String css, cls;
  final double top, side, bottom;
  final List<PageBlock> blocks;
  final void Function(String action, String value) onTap;
  final Future<void> Function()? onRefresh;
  final Map<String, String> vars;

  /// A row held down (its data-sw).
  final ValueChanged<String>? onHold;

  /// Text fields, the one to write in next and the buttons off now (BrowserPageView).
  final Map<String, PageField> fields;
  final (String, int)? focus;
  final Set<String> off;
  const WorkPageView({
    super.key,
    this.css = '',
    this.cls = '',
    required this.top,
    required this.side,
    required this.bottom,
    required this.blocks,
    required this.onTap,
    this.onRefresh,
    this.vars = const {},
    this.onHold,
    this.fields = const {},
    this.focus,
    this.off = const {},
  });

  // The phone's keyboard shortens the page: the floating bar steps aside, as
  // it does for the app's own fields.
  static void _writing(bool on) => ShellOverlayObserver.open.value = (ShellOverlayObserver.open.value + (on ? 1 : -1)).clamp(0, 99);

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(100);
    return BrowserPageView(
      cls: 'lst wk${cls.isEmpty ? '' : ' $cls'}',
      css: _base + css,
      vars: {
        ...browserColorVars(context),
        '--ptop': '${top}px',
        '--side': '${side}px',
        '--pb': '${bottom}px',
        '--dn': scale > 100.5 ? '1' : scale < 99.5 ? '-1' : '0',
        '--bl': cssColor(AppColors.blue),
        '--bl53': cssColor(AppColors.blue, 0.53),
        '--bl40': cssColor(AppColors.blue, 0.4),
        '--dg': cssColor(AppColors.danger),
        '--ac10': cssColor(AppColors.accent, 0.10),
        '--ac14': cssColor(AppColors.accent, 0.14),
        '--ubg': cssColor(AppColors.urgentBg),
        '--ufg': cssColor(AppColors.urgentFg),
        '--tx12': cssColor(AppColors.text, 0.12),
        '--tx38': cssColor(AppColors.text, 0.38),
        ...vars,
      },
      day: AppColors.isDay,
      guardHeight: 0,
      onNearEnd: () {},
      onScrolling: (_) {},
      onRefresh: onRefresh,
      onTap: onTap,
      onHold: onHold,
      fields: fields,
      focus: focus,
      onWriting: _writing,
      off: off,
      blocks: blocks,
    );
  }
}

/// PopupMenuButton's menu over the button just tapped on the page.
Future<T?> workMenu<T>(BuildContext context, List<PopupMenuEntry<T>> items, {T? initialValue}) {
  final (left, top, width, height) = browserTapBox;
  final overlay = Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
  final at = overlay.globalToLocal(Offset(left, top));
  return showMenu<T>(
    context: context,
    position: RelativeRect.fromRect(at & Size(width, height), Offset.zero & overlay.size),
    items: items,
    initialValue: initialValue,
  );
}
