import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_theme.dart';
import 'app_restart_native.dart';

/// Day / night in the phone apps (owner, 31.12.2026: it changed only after
/// the app was closed). The colours are read while the screens are built, so
/// the whole app is drawn afresh, as the site does by loading its page again,
/// and the page that was open is opened again. On the site it only hands its
/// child on.
class AppRestartScope extends StatefulWidget {
  final Future<void> Function() beforeRestart;
  final Widget Function(String? location) builder;
  const AppRestartScope({super.key, required this.beforeRestart, required this.builder});

  static GoRouter? _router;
  static String? _pending;

  /// The router now on screen; [openAt] is opened once after a restart.
  static void attach(GoRouter router, String? openAt) {
    if (kIsWeb || identical(_router, router)) return;
    _router = router;
    if (openAt == null || openAt != _pending) return;
    _pending = null;
    WidgetsBinding.instance.addPostFrameCallback((_) => router.go(openAt));
  }

  /// The address of the page on top (also one opened over another).
  static String? _location() {
    final r = _router;
    if (r == null) return null;
    final c = r.routerDelegate.currentConfiguration;
    if (c.isEmpty) return null;
    final top = c.matches.last;
    return (top is ImperativeRouteMatch ? top.matches.uri : c.uri).toString();
  }

  @override
  State<AppRestartScope> createState() => _AppRestartScopeState();
}

class _AppRestartScopeState extends State<AppRestartScope> {
  int _run = 0;
  bool _between = false;
  String? _openAt;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) onAppRestart = _restart;
  }

  @override
  void dispose() {
    if (!kIsWeb && onAppRestart == _restart) onAppRestart = null;
    super.dispose();
  }

  Future<void> _restart() async {
    if (_between) return;
    final location = AppRestartScope._location();
    AppRestartScope._pending = location;
    // One frame without the old app: its navigator keys must be free before
    // the new one takes them.
    setState(() => _between = true);
    await widget.beforeRestart();
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    setState(() {
      _run++;
      _between = false;
      _openAt = location;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_between) return ColoredBox(color: AppColors.background);
    return KeyedSubtree(key: ValueKey('app-run-$_run'), child: widget.builder(_openAt));
  }
}
