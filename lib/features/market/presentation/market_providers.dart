import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/autofix/autofix.dart';
import '../../../core/utils/keep_for.dart';
import '../../auth/presentation/providers/auth_providers.dart';
import '../data/market_repository.dart';
import '../domain/market_models.dart';
import '../domain/market_brand_index.dart';

/// Filters of the TIR Bazarı feed (category chip, search, filter sheet).
final marketFilterProvider = StateProvider<MarketFilter>((ref) => const MarketFilter());

class MarketFeedState {
  final List<MarketListing> items;
  final bool loading;
  final bool hasMore;
  final Object? error;
  const MarketFeedState({this.items = const [], this.loading = false, this.hasMore = true, this.error});
}

/// Feed loaded page by page (20 at a time) while scrolling.
class MarketFeedController extends StateNotifier<MarketFeedState> {
  MarketFeedController(this._repo, this._filter) : super(const MarketFeedState()) {
    loadMore();
  }

  final MarketRepository _repo;
  final MarketFilter _filter;

  Future<void> loadMore() async {
    if (state.loading || !state.hasMore) return;
    state = MarketFeedState(items: state.items, loading: true, hasMore: state.hasMore);
    try {
      final page = await _repo.search(_filter, offset: state.items.length);
      if (!mounted) return;
      // For the speed meter: a new page came while the user scrolled.
      AutoFix.instance.breadcrumb('↓ yeni elanlar +${page.length}');
      state = MarketFeedState(items: [...state.items, ...page], hasMore: page.length >= kMarketPageSize);
    } catch (e) {
      if (!mounted) return;
      state = MarketFeedState(items: state.items, hasMore: state.hasMore, error: e);
    }
  }
}

final marketFeedProvider = StateNotifierProvider.autoDispose<MarketFeedController, MarketFeedState>((ref) {
  keepFor(ref, kKeepListsFor);
  ref.watch(currentUserIdProvider);
  return MarketFeedController(ref.watch(marketRepositoryProvider), ref.watch(marketFilterProvider));
});

final marketListingProvider = FutureProvider.autoDispose.family<MarketListing?, String>((ref, id) {
  ref.watch(currentUserIdProvider);
  return ref.watch(marketRepositoryProvider).byId(id);
});

final marketSimilarProvider = FutureProvider.autoDispose.family<List<MarketListing>, String>((ref, id) {
  return ref.watch(marketRepositoryProvider).similar(id);
});

final myMarketListingsProvider = FutureProvider.autoDispose<List<MarketListing>>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(marketRepositoryProvider).mine();
});

final marketFavoritesListProvider = FutureProvider.autoDispose<List<MarketListing>>((ref) {
  ref.watch(marketFavoriteIdsProvider); // refresh when a heart changes
  return ref.watch(marketRepositoryProvider).favorites();
});

/// Hearts: ids of my favourites; a tap changes it at once (optimistic).
class MarketFavoritesController extends StateNotifier<Set<String>> {
  MarketFavoritesController(this._repo) : super(const {}) {
    _repo.favoriteIds().then((s) {
      if (mounted) state = s;
    }).catchError((_) {});
  }

  final MarketRepository _repo;

  Future<void> toggle(String id) async {
    final on = !state.contains(id);
    final before = state;
    state = on ? {...state, id} : ({...state}..remove(id));
    try {
      await _repo.setFavorite(id, on);
    } catch (_) {
      state = before;
      rethrow;
    }
  }
}

final marketFavoriteIdsProvider = StateNotifierProvider<MarketFavoritesController, Set<String>>((ref) {
  ref.watch(currentUserIdProvider);
  return MarketFavoritesController(ref.watch(marketRepositoryProvider));
});

/// Every active ad's count ("Elan sayı", computer view, owner 06.12.2026).
final marketActiveCountProvider = FutureProvider.autoDispose<int>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(marketRepositoryProvider).activeCount();
});

/// SQL 0154 run? Until then "Premium" and "Kredit" stay grey (owner,
/// 14.12.2026). Asked once a session.
final marketQuickFiltersReadyProvider = FutureProvider<bool>((ref) => ref.watch(marketRepositoryProvider).quickFiltersReady());

/// The admin's banner at the top of TIR Bazarı (computer view).
final marketHeroProvider = FutureProvider.autoDispose<MarketHero?>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(marketRepositoryProvider).hero();
});

/// The 6 newest VIP ads for the VIP places beside the ads (computer view).
final marketVipLatestProvider = FutureProvider.autoDispose.family<List<MarketListing>, MarketCategory?>((ref, c) {
  ref.watch(currentUserIdProvider);
  return ref.watch(marketRepositoryProvider).vipLatest(category: c);
});

/// All VIP ads, newest VIP first (phone: among the ads, chessboard as on
/// the Loads page — vipChessboard, owner 24.10.2026).
final marketVipQueueProvider = FutureProvider.autoDispose.family<List<MarketListing>, MarketCategory?>((ref, c) {
  keepFor(ref, kKeepListsFor);
  ref.watch(currentUserIdProvider);
  return ref.watch(marketRepositoryProvider).vipLatest(category: c, limit: 24);
});

/// Premium ads for the top of the phone feed (0066).
final marketPremiumQueueProvider = FutureProvider.autoDispose.family<List<MarketListing>, MarketCategory?>((ref, c) {
  keepFor(ref, kKeepListsFor);
  ref.watch(currentUserIdProvider);
  return ref.watch(marketRepositoryProvider).premiumLatest(category: c);
});

/// Prices of one way to the front (İrəli çək / VIP / Premium, 0066);
/// [activeOnly] false = the admin list.
final marketPromoPlansProvider =
    FutureProvider.autoDispose.family<List<MarketPromoPlan>, (MarketPromoKind, bool)>((ref, k) {
  ref.watch(currentUserIdProvider);
  return ref.watch(marketRepositoryProvider).promoPlans(k.$1, activeOnly: k.$2);
});

/// VIP prices (7 / 14 / 30 days); [activeOnly] false = the admin list.
final marketVipPlansProvider = FutureProvider.autoDispose.family<List<MarketVipPlan>, bool>((ref, activeOnly) {
  ref.watch(currentUserIdProvider);
  return ref.watch(marketRepositoryProvider).vipPlans(activeOnly: activeOnly);
});

/// Real numbers of active ads per brand / model (search pages); empty when
/// the list cannot be read (the pages still work, without numbers).
final marketBrandIndexProvider = FutureProvider.autoDispose.family<MarketBrandIndex, MarketCategory?>((ref, c) async {
  ref.watch(currentUserIdProvider);
  try {
    final index = MarketBrandIndex.fromRows(await ref.watch(marketRepositoryProvider).activeBrandRows(category: c));
    // Kept for 5 minutes after the Marka page closes (owner, 12.12.2026:
    // "1 saniyə içində iki dəfə yüklənir"), so opening it again draws the
    // list at once instead of reading the counts again.
    final keep = ref.keepAlive();
    final timer = Timer(kMarketBrandIndexKeep, keep.close);
    ref.onDispose(timer.cancel);
    return index;
  } catch (_) {
    return MarketBrandIndex.empty;
  }
});

/// How long the Marka page's brand counts stay after it closes.
const kMarketBrandIndexKeep = Duration(minutes: 5);
