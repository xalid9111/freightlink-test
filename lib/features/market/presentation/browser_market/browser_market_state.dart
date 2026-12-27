import 'package:flutter/foundation.dart';

import '../../domain/market_models.dart';
import '../market_providers.dart' show MarketFeedState;

/// What TIR Bazarı shows right now, worked out by MarketHomeScreen (the same
/// ads, order and actions as its own list).
class BrowserMarketState {
  final MarketFeedState feed;

  /// The ads in their places (Premium, VIP and ordinary; true = a VIP place).
  final List<(MarketListing, bool)> entries;
  final int columns;

  /// A card's height at the chosen text size (MarketFeedCard.extentFor).
  final double cardHeight;
  final MarketFilter filter;
  final String searchLabel;
  final VoidCallback onSearch, onFilters, onClearSearch, onClearBrand, onNewAd, onMore;
  final Future<void> Function() onRefresh;
  final ValueChanged<bool> onScrolling;
  const BrowserMarketState({
    required this.feed,
    required this.entries,
    required this.columns,
    required this.cardHeight,
    required this.filter,
    required this.searchLabel,
    required this.onSearch,
    required this.onFilters,
    required this.onClearSearch,
    required this.onClearBrand,
    required this.onNewAd,
    required this.onMore,
    required this.onRefresh,
    required this.onScrolling,
  });
}
