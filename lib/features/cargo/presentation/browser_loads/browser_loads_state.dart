import 'package:flutter/foundation.dart';

import '../../../../models/cargo_model.dart';
import '../../domain/vip_rows.dart';

enum BrowserLoadsPhase { loading, error, noResults, empty, list }

/// What Yüklər shows right now, worked out by CargoMarketplaceScreen (the same
/// loads, order and counts as its own list).
class BrowserLoadsState {
  final BrowserLoadsPhase phase;
  final List<CargoModel> loads;
  final List<List<LoadCell>> rows;

  /// More loads follow; [onMore] asks for them.
  final bool more;
  final VoidCallback? onMore;
  final VoidCallback? onRetry;
  final VoidCallback onReset;

  /// Pulled down (as the classic page's RefreshIndicator).
  final Future<void> Function() onRefresh;

  /// The first counter; "—" until it is known.
  final String openLoads;

  /// "n nəticə"; null until it is known.
  final String? results;
  final bool anyFilter;

  const BrowserLoadsState({
    required this.phase,
    this.loads = const [],
    this.rows = const [],
    this.more = false,
    this.onMore,
    this.onRetry,
    required this.onReset,
    required this.onRefresh,
    required this.openLoads,
    required this.results,
    required this.anyFilter,
  });
}
