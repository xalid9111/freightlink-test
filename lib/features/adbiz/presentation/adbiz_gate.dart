import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/presentation/providers/auth_providers.dart';
import '../data/adbiz_repository.dart';
import '../domain/adbiz_models.dart';
import 'adbiz_providers.dart';

/// UTEP Reklam opens only for the Baş admin and the people he added (owner,
/// 31.12.2026: "səhifə ümumiyyətlə açılmasa, daha düzgündür"): anybody else
/// who types one of its addresses lands on Profil and no page is drawn. The
/// server already gave them nothing (0110). The notebook's own address
/// ([notebook]) takes a Baş admin who is no worker to "Reklam idarəetməsi".
/// A failed question (no internet) never throws a worker out: the page opens
/// as before and the server decides.
class AdbizGate extends ConsumerStatefulWidget {
  final WidgetBuilder builder;

  /// The page's part file, fetched while the server is asked.
  final Future<void> Function() load;
  final bool notebook;
  const AdbizGate({super.key, required this.load, required this.builder, this.notebook = false});

  @override
  ConsumerState<AdbizGate> createState() => _AdbizGateState();
}

class _AdbizGateState extends ConsumerState<AdbizGate> {
  String? _openFor; // the account the page was opened for: it stays open
  String? _asked, _refused;
  bool _leaving = false, _covered = false;

  @override
  void initState() {
    super.initState();
    widget.load().ignore();
  }

  /// Nobody known: a real "no" or a failed read? Asked once more.
  Future<void> _askAgain(String uid) async {
    _asked = uid;
    try {
      final me = await ref.read(adbizRepositoryProvider).me();
      if (!mounted) return;
      if (me != null) {
        ref.invalidate(adbizMeProvider); // added a moment ago
      } else {
        setState(() => _refused = uid);
      }
    } catch (_) {
      if (mounted) setState(() => _openFor = uid);
    }
  }

  void _leave(String to) {
    if (_leaving) return;
    _leaving = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _leaving = false;
      if (mounted && ModalRoute.of(context)?.isCurrent != false) GoRouter.of(context).go(to);
    });
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(currentUserIdProvider);
    final me = ref.watch(adbizMeProvider);
    final top = ModalRoute.of(context)?.isCurrent != false;
    if (!top) _covered = true;
    if (uid != null && _openFor != uid && !me.isLoading) {
      final AdbizMe? who = me.valueOrNull;
      if (who == null) {
        if (_asked != uid) _askAgain(uid);
        if (_refused == uid && top) _leave('/profile');
      } else if (who.isMember || (who.chief && !widget.notebook)) {
        _openFor = uid;
      } else if (top) {
        // The Baş admin on the notebook's address; coming back from a page
        // that lay over it = on to Profil, not round in a circle.
        _leave(who.chief && !_covered ? '/profile/adbiz/admin' : '/profile');
      }
    }
    if (uid != null && _openFor == uid) return widget.builder(context);
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
