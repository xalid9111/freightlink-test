import '../../favorites/favorites.dart' show openFavorites, FavTab;
import '../../notices/notices.dart' show NoticeBell;
import 'package:flutter/material.dart';
import '../../promo/promo_cross.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/layout/desktop_layout.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/localization/locale_controller.dart';
import '../../../core/router/safe_navigation.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/vip_chessboard.dart';
import '../../../core/widgets/page_hero.dart';
import '../../auth/data/activities_repository.dart';
import '../../auth/domain/activities.dart';
import '../../auth/presentation/providers/auth_providers.dart' show currentUserIdProvider;
import '../../cargo/domain/vip_rows.dart' show VipTurnHold;
import '../domain/market_catalog.dart';
import '../domain/market_models.dart';
import '../../../core/router/side_rail_nav.dart' show RailDesign, SideRailRoom;
import 'market_brand_picker.dart';
import 'market_home_design.dart';
import 'market_card.dart';
import 'market_home_desktop.dart';
import 'market_providers.dart';
import 'market_pickers.dart';

IconData marketCategoryIcon(MarketCategory c) => switch (c) {
      MarketCategory.truck => Icons.local_shipping,
      MarketCategory.mediumTruck => Icons.fire_truck,
      MarketCategory.lightTruck => Icons.local_shipping_outlined,
      MarketCategory.trailer => Icons.rv_hookup,
      MarketCategory.semitrailer => Icons.airport_shuttle,
      MarketCategory.construction => Icons.construction,
      MarketCategory.other => Icons.more_horiz,
    };

/// "Satış elanı yerləşdir": a user without the "Satış" activity turns it
/// on with one tap first (owner's decision), then the form opens.
/// Asked only when "Satış" is really off (owner, 30.11.2026: "hər dəfə bu
/// bildiriş gəlməsin, bir dəfə seçildikdən sonra yaddaşda qalsın"): a tap
/// before the server answered no longer counts as "off" — the device's
/// memory of this account opens the form at once, otherwise the server's
/// answer is awaited first.
Future<bool> sellerDialogNeeded(MyActivitiesController c, AsyncValue<Set<Activity>> now, String? uid) async {
  final known = now.isLoading ? null : now.valueOrNull;
  if (known != null) return !known.contains(Activity.seller);
  if (uid != null && await SellerMemory.isOn(uid)) return false;
  final later = await c.whenKnown();
  return !(later ?? const <Activity>{}).contains(Activity.seller);
}

Future<void> openNewMarketAd(BuildContext context, WidgetRef ref, AppStrings s) async {
  final ask = await sellerDialogNeeded(
      ref.read(myActivitiesProvider.notifier), ref.read(myActivitiesProvider), ref.read(currentUserIdProvider));
  if (!context.mounted) return;
  if (ask) {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.t('mk_enable_seller_title')),
        content: Text(s.t('mk_enable_seller_body')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('common_cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.t('act_enable'))),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await ref.read(myActivitiesProvider.notifier).enable(Activity.seller);
    } catch (_) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('act_save_failed'))));
      return;
    }
  }
  if (context.mounted) context.pushOnce('/market/new');
}

/// TIR Bazarı (Şəkil 2): banner, "Satış elanı
/// yerləşdir", categories, search + filters, all ads in two columns loaded
/// page by page. Loaded as a separate part of the app (deferred).
/// How many times TIR Bazarı was opened in this visit: every opening moves
/// the VIP turn on (owner, 06.12.2026, option A) — on the phone among the
/// ads, on the computer in the VIP places. Kept only on the open page.
int marketPageOpens = 0;

/// TIR Bazarı cards are built this far ahead and kept when scrolled back
/// (owner, 06.12.2026: smooth scrolling; as Profil, kProfileCacheExtent).
const kMarketCacheExtent = 2000.0;

class MarketHomeScreen extends ConsumerStatefulWidget {
  const MarketHomeScreen({super.key});

  @override
  ConsumerState<MarketHomeScreen> createState() => _MarketHomeScreenState();
}

/// Whether the search line (with its filter button) has gone up out of view:
/// its lower edge [lineBottom] above the screen's [top]; not built any more
/// (null) = far down once the page has moved.
@visibleForTesting
bool marketFiltersAway({required double? lineBottom, required double top, required double pixels}) =>
    lineBottom == null ? pixels > 200 : lineBottom < top;

class _MarketHomeScreenState extends ConsumerState<MarketHomeScreen> {
  // Made in initState, not lazily: on a computer build() returns the desktop
  // page without touching it, and a lazy controller first touched in
  // dispose() would read ref after the widget was disposed.
  late final TextEditingController _search;

  /// Turbo.az-like (owner's pictures, 30.11.2026): once the search line with
  /// its filter button has scrolled away above, a "Filtrlər" pill stands on
  /// the right just above the floating bar; back up, it goes away.
  final _searchKey = GlobalKey();
  bool _floatFilters = false;

  void _checkFloatFilters(ScrollMetrics m) {
    final box = _searchKey.currentContext?.findRenderObject() as RenderBox?;
    final away = marketFiltersAway(
      lineBottom: box == null || !box.attached || !box.hasSize ? null : box.localToGlobal(Offset(0, box.size.height)).dy,
      top: MediaQuery.paddingOf(context).top,
      pixels: m.pixels,
    );
    if (away != _floatFilters) setState(() => _floatFilters = away);
  }

  final _vipTurn = VipTurnHold();
  bool _scrolling = false;

  @override
  void initState() {
    super.initState();
    marketPageOpens++;
    _search = TextEditingController(text: _searchLabel(ref.read(marketFilterProvider)));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _setFilter(MarketFilter f) => ref.read(marketFilterProvider.notifier).state = f;

  Future<void> _refresh() async {
    ref.invalidate(marketFeedProvider);
    ref.invalidate(marketVipQueueProvider);
    ref.invalidate(marketPremiumQueueProvider);
  }

  @override
  Widget build(BuildContext context) {
    // Wide window: the computer page (same data and actions, wide layout).
    if (isDesktopLayout(context)) return const MarketHomeDesktop();
    final s = ref.watch(stringsProvider);
    final filter = ref.watch(marketFilterProvider);
    final feed = ref.watch(marketFeedProvider);
    // Premium ads at the very top (owner, 25.10.2026, 0066); a Premium ad
    // is also VIP, so it is left out of the VIP places below.
    final premium = ref.watch(marketPremiumQueueProvider(filter.category)).valueOrNull ?? const <MarketListing>[];
    final premiumIds = {for (final p in premium) p.id};
    final vip = [
      for (final v in ref.watch(marketVipQueueProvider(filter.category)).valueOrNull ?? const <MarketListing>[])
        if (!premiumIds.contains(v.id)) v,
    ];
    // VIP ads among the ads, as on the Loads page (owner, 24.10.2026): no
    // VIP row under the banner any more; ad–VIP, VIP–ad … and the VIP
    // order moves on every few minutes so each VIP comes to the front.
    // Columns exactly as the grid below lays them out (2 on a phone).
    // The phone's design (owner's picture, 14.12.2026): the rail on the left.
    final rail = SideRailRoom.of(context);
    final design = RailDesign.of(context) && rail > 0;
    final gridLeft = design ? rail + 10 : 16.0;
    final gridRight = design ? 12.0 : 16.0;
    final columns = ((MediaQuery.sizeOf(context).width - gridLeft - gridRight) / (260 + 12)).ceil().clamp(1, 8);
    // The VIP order stands still while the ads scroll (owner, 06.12.2026).
    final turn = _vipTurn.value(scrolling: _scrolling);
    final entries = marketFeedWithPremium(
        premium,
        vipChessboard([for (final l in feed.items) if (!l.vipActive() && !premiumIds.contains(l.id)) l], vip,
            columns: columns, rotation: turn + marketPageOpens),
        id: (l) => l.id,
        rotation: turn);
    // Filter changed elsewhere ("Hamısına bax", reset): show its text.
    ref.listen<MarketFilter>(marketFilterProvider, (_, next) {
      final label = _searchLabel(next);
      if (_search.text != label) _search.text = label;
    });

    return Scaffold(
      backgroundColor: design ? marketDesignGround() : null,
      body: Stack(children: [
      SafeArea(
        bottom: false,
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.depth == 0 && n is ScrollStartNotification) _scrolling = true;
            if (n.depth == 0 && n is ScrollEndNotification) _scrolling = false;
            if (n.metrics.pixels > n.metrics.maxScrollExtent - 600) ref.read(marketFeedProvider.notifier).loadMore();
            if (n.metrics.axis == Axis.vertical && n.depth == 0) _checkFloatFilters(n.metrics);
            return false;
          },
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: CustomScrollView(
              // Cards built ahead and kept when scrolled back (owner, 06.12.2026).
              cacheExtent: kMarketCacheExtent,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                if (design)
                  SliverToBoxAdapter(
                    child: DecoratedBox(
                      decoration: marketDesignBand(),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          MarketDesignHeader(s: s),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                            child: MarketQuickFilters(
                              s: s,
                              filter: filter,
                              flagsReady: ref.watch(marketQuickFiltersReadyProvider).valueOrNull ?? false,
                              onChanged: _setFilter,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(left: 14, right: 4),
                            child: MarketDesignSearch(
                              key: _searchKey,
                              controller: _search,
                              hint: s.t('mk_search_hint'),
                              highlighted: filter.hasDetails,
                              filtersTooltip: s.t('mk_filters'),
                              onOpen: () => _openSearch(context, s, filter),
                              onClear: filter.brand != null || filter.model != null || (filter.q ?? '').isNotEmpty
                                  ? () => _setFilter(filter.copyWith(q: () => null, brand: () => null, model: () => null))
                                  : null,
                              onFilters: () => _openFilters(context, s, filter),
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ),
                SliverPadding(
                  padding: design ? EdgeInsets.fromLTRB(gridLeft, 14, gridRight, 0) : const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  sliver: SliverList.list(children: [
                    if (!design) ...[
                    Row(
                      children: [
                        Icon(Icons.local_shipping, color: AppColors.accent, size: 26),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(s.t('nav_market'),
                              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: AppColors.text)),
                        ),
                        // "Bildirişlər" left of the heart (owner, 17.11.2026).
                        NoticeBell(strings: s, size: 28, frame: NoticeBell.plain),
                        IconButton(
                          tooltip: s.t('mk_favorites'),
                          onPressed: () => openFavorites(context, FavTab.market),
                          icon: const Icon(Icons.favorite_border, size: 28),
                        ),
                      ],
                    ),
                    // Banner (owner, 21.10.2026): the same as on the computer,
                    // night / day picture, the admin changes it here too.
                    const SizedBox(height: 8),
                    PageHeroBanner(
                      page: 'market',
                      strings: s,
                      kicker: s.t('nav_market'),
                      defaultTitle: s.t('mk_hero_title'),
                      defaultAccent: s.t('mk_hero_accent'),
                      defaultSubtitle: s.t('mk_hero_subtitle'),
                      icon: Icons.local_shipping,
                      height: 150,
                    ),
                    const SizedBox(height: 14),
                    MarketNewAdButton(s: s, onTap: () => openNewMarketAd(context, ref, s)),
                    const SizedBox(height: 14),
                    _SearchBox(
                      key: _searchKey,
                      controller: _search,
                      hint: s.t('mk_search_hint'),
                      highlighted: filter.hasDetails,
                      // Owner, 24.10.2026: a tap opens the "Marka" page.
                      onOpen: () => _openSearch(context, s, filter),
                      onClear: filter.brand != null || filter.model != null || (filter.q ?? '').isNotEmpty
                          ? () => _setFilter(filter.copyWith(q: () => null, brand: () => null, model: () => null))
                          : null,
                      onFilters: () => _openFilters(context, s, filter),
                    ),
                    const SizedBox(height: 16),
                    ],
                    // The ad card of the parks, services and shops whose Premium
                    // chose TIR Bazarı (owner's picture, 07.11.2026, 0103).
                    PlaceCrossStrip(s: s, place: 'market'),
                    // Loads whose Premium chose TIR Bazarı (owner, 07.11.2026, 0101).
                    CrossPremiumLoadsStrip(s: s),
                    if (design)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: MarketAllAdsRow(
                          s: s,
                          count: ref.watch(marketActiveCountProvider).valueOrNull,
                          onMine: () => context.pushOnce('/market/mine'),
                        ),
                      )
                    else
                    Row(
                      children: [
                        Expanded(
                            child: Text(s.t('mk_ads_title'),
                                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600))),
                        TextButton(
                          onPressed: () => context.pushOnce('/market/mine'),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Text(s.t('mk_my_ads'), style: TextStyle(color: AppColors.textSoft)),
                            Icon(Icons.chevron_right, color: AppColors.textSoft),
                          ]),
                        ),
                      ],
                    ),
                    if (filter.brand != null || filter.model != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Wrap(spacing: 6, children: [
                          InputChip(
                            label: Text([filter.brand, if (filter.chosenModels.isNotEmpty) filter.chosenModels.join(', ')].whereType<String>().join(' ')),
                            onDeleted: () => _setFilter(filter.copyWith(brand: () => null, model: () => null)),
                          ),
                        ]),
                      ),
                    const SizedBox(height: 6),
                  ]),
                ),
                if (feed.items.isEmpty && feed.loading)
                  const SliverToBoxAdapter(
                      child: Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())))
                else if (feed.items.isEmpty && feed.error != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(children: [
                        Text(s.t('home_error_loading'), style: TextStyle(color: AppColors.textSoft)),
                        TextButton(onPressed: _refresh, child: Text(s.t('common_try_again'))),
                      ]),
                    ),
                  )
                else if (feed.items.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
                      child: Text(s.t('mk_empty'),
                          textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSoft, height: 1.4)),
                    ),
                  )
                else
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(gridLeft, 0, gridRight, 16),
                    sliver: SliverGrid(
                      // Rows as tall as the card at the chosen text size, a
                      // little more room between them (owner, 25.10.2026).
                      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 260,
                        mainAxisSpacing: 18,
                        crossAxisSpacing: 12,
                        mainAxisExtent: MarketFeedCard.extentFor(context, design: design),
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, i) => MarketFeedCard(
                            // A VIP ad can come again further down: keys by place.
                            key: ValueKey('${entries[i].$2 ? 'vip' : 'ad'}-$i-${entries[i].$1.id}'),
                            l: entries[i].$1,
                            design: design),
                        childCount: entries.length,
                      ),
                    ),
                  ),
                if (feed.items.isNotEmpty && feed.loading)
                  const SliverToBoxAdapter(
                      child: Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))),
                // The floating bar's room after the last ads (owner, 08.11.2026).
                SliverToBoxAdapter(child: SizedBox(height: 24 + MediaQuery.paddingOf(context).bottom)),
              ],
            ),
          ),
        ),
      ),
      // The orange "+" (design): a new sale ad; "Filtrlər" stands over it.
      if (design)
        Positioned(
          right: 16,
          bottom: MediaQuery.paddingOf(context).bottom + 16,
          child: MarketAddRound(tooltip: s.t('mk_place_ad'), onTap: () => openNewMarketAd(context, ref, s)),
        ),
      Positioned(
        right: 16,
        bottom: MediaQuery.paddingOf(context).bottom + (design ? 88 : 12),
        child: IgnorePointer(
          ignoring: !_floatFilters,
          child: AnimatedSlide(
            offset: _floatFilters ? Offset.zero : const Offset(0, 0.4),
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            child: AnimatedOpacity(
              opacity: _floatFilters ? 1 : 0,
              duration: const Duration(milliseconds: 200),
              child: MarketFloatingFilters(
                s: s,
                active: filter.hasDetails,
                onTap: () => _openFilters(context, s, ref.read(marketFilterProvider)),
              ),
            ),
          ),
        ),
      ),
      ]),
    );
  }

  /// Text in the search field: the free text, or "Brand Model".
  static String _searchLabel(MarketFilter f) =>
      (f.q ?? '').isNotEmpty ? f.q! : [f.brand, if (f.chosenModels.isNotEmpty) f.chosenModels.join(', ')].whereType<String>().join(' ');

  Future<void> _openSearch(BuildContext context, AppStrings s, MarketFilter f) async {
    final pick = await openMarketSearch(context, s: s, filter: f);
    if (pick == null || !mounted) return;
    final cur = ref.read(marketFilterProvider);
    if (pick.cleared) {
      _setFilter(cur.copyWith(q: () => null, brand: () => null, model: () => null));
    } else if (pick.text != null) {
      _setFilter(cur.copyWith(q: () => pick.text, brand: () => null, model: () => null));
    } else {
      _setFilter(cur.copyWith(q: () => null, brand: () => pick.brand, models: () => pick.models));
    }
  }

  Future<void> _openFilters(BuildContext context, AppStrings s, MarketFilter f) async {
    final res = await showModalBottomSheet<MarketFilter>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      // Swiping down closes the filters (owner, 25.10.2026): from the
      // handle, or from anywhere once the list is at its top.
      showDragHandle: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.92,
        minChildSize: 0.4,
        maxChildSize: 0.92,
        builder: (_, scroll) => MarketFilterSheet(filter: f, s: s, scrollController: scroll),
      ),
    );
    if (res != null) _setFilter(res);
  }
}

/// "Elan yerləşdir" — one big orange button across the page (owner's
/// picture, 30.11.2026: replaces the "Al və sat | Satış elanı yerləşdir |
/// truck" card); the label never breaks inside a word and only shrinks on a
/// very narrow phone at a big text size.
class MarketNewAdButton extends StatelessWidget {
  final AppStrings s;
  final VoidCallback onTap;
  const MarketNewAdButton({super.key, required this.s, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        key: const ValueKey('mk-new-ad'),
        onPressed: onTap,
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 58),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.add_circle_outline, size: 26),
            const SizedBox(width: 10),
            Text(s.t('mk_place_ad'), maxLines: 1, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w500)),
          ]),
        ),
      ),
    );
  }
}

class _SearchBox extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final bool highlighted;
  final VoidCallback onOpen;
  final VoidCallback? onClear;
  final VoidCallback onFilters;
  const _SearchBox({
    super.key,
    required this.controller,
    required this.hint,
    required this.highlighted,
    required this.onOpen,
    required this.onClear,
    required this.onFilters,
  });

  @override
  Widget build(BuildContext context) {
    return Focus(
      child: TextField(
        key: const ValueKey('mk-search-box'),
        controller: controller,
        readOnly: true,
        // Only opens the Marka page: never focused, no cursor and no text
        // selection when the page comes back (owner, 25.10.2026).
        canRequestFocus: false,
        showCursor: false,
        enableInteractiveSelection: false,
        onTap: onOpen,
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: Icon(Icons.search, color: AppColors.accent),
          suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
            if (onClear != null)
              IconButton(key: const ValueKey('mk-search-clear'), icon: Icon(Icons.close, color: AppColors.textSoft), onPressed: onClear),
            IconButton(
              icon: Icon(Icons.tune, color: highlighted ? AppColors.accent : AppColors.text),
              onPressed: onFilters,
            ),
          ]),
          filled: true,
          fillColor: AppColors.card,
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppColors.line)),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppColors.line)),
        ),
      ),
    );
  }
}

/// Ətraflı filtrlər: brand, model, city, price, year, mileage.
class MarketFilterSheet extends StatefulWidget {
  final MarketFilter filter;
  final AppStrings s;
  /// From the draggable sheet, so a swipe down at the top closes it.
  final ScrollController? scrollController;
  const MarketFilterSheet({super.key, required this.filter, required this.s, this.scrollController});

  @override
  State<MarketFilterSheet> createState() => _MarketFilterSheetState();
}

class _MarketFilterSheetState extends State<MarketFilterSheet> {
  late final _brand = TextEditingController(text: widget.filter.brand ?? '');
  /// Ticked models of the brand (several allowed; empty = every model).
  late List<String> _models = widget.filter.chosenModels;
  late String? _city = widget.filter.city;
  late final _minPrice = TextEditingController(text: widget.filter.minPrice?.round().toString() ?? '');
  late final _maxPrice = TextEditingController(text: widget.filter.maxPrice?.round().toString() ?? '');
  late int? _yearFrom = widget.filter.yearFrom;
  late int? _yearTo = widget.filter.yearTo;
  late final _maxKm = TextEditingController(text: widget.filter.maxMileage?.toString() ?? '');
  late String? _body = widget.filter.bodyType;
  late String? _avail = widget.filter.availability;
  late String? _axle = widget.filter.axleFormula;
  late final _equip = {...widget.filter.equipment};
  late bool? _damaged = widget.filter.damaged;

  @override
  void dispose() {
    for (final c in [_brand, _minPrice, _maxPrice, _maxKm]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _t(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
  int? _i(TextEditingController c) => int.tryParse(c.text.replaceAll(RegExp(r'\s'), ''));

  /// The sheet's own choice so far, for the Marka / Model pages.
  MarketFilter get _now => widget.filter.copyWith(q: () => null, brand: () => _t(_brand), models: () => _models);

  Future<void> _pickBrandAndModels(AppStrings s) async {
    final pick = await openMarketSearch(context, s: s, filter: _now);
    if (pick == null || !mounted) return;
    setState(() {
      _brand.text = pick.cleared ? '' : (pick.brand ?? _brand.text);
      _models = pick.cleared ? const [] : pick.models;
    });
  }

  Future<void> _pickModels(AppStrings s, String brand) async {
    final list = await openMarketModels(context, s: s, filter: _now, brand: brand);
    if (list == null || !mounted) return;
    setState(() => _models = list);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    // Popular brands with logos (owner, 25.10.2026); only those of the
    // chosen type. One tap picks, a second tap clears.
    final cat = widget.filter.category;
    final popular = [for (final b in kMarketPopularBrands) if (cat == null || marketBrands(cat).contains(b)) b];
    final picked = _t(_brand) == null ? null : canonicalMarketBrand(_t(_brand)!);
    void pick(String b) => setState(() {
          _brand.text = picked == b ? '' : b;
          _models = const [];
        });
    Widget label(String key) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(s.t(key), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w400, color: AppColors.textSoft)),
        );
    Widget field(TextEditingController c, String label, {bool number = false}) => TextField(
          controller: c,
          keyboardType: number ? TextInputType.number : TextInputType.text,
          decoration: InputDecoration(labelText: label, isDense: true),
        );
    // Like Turbo.az (owner's pictures, 30.11.2026): "Filtrlər" + "Sıfırla"
    // on top, the choices scroll, "Elanları göstər" stays fixed at the
    // bottom — a brand / model alone is enough, no price needed.
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 8, 4),
        child: Row(children: [
          Expanded(child: Text(s.t('mk_filters'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600))),
          TextButton(
            key: const ValueKey('mk-filter-reset'),
            onPressed: () => Navigator.pop(context, MarketFilter(category: widget.filter.category, q: widget.filter.q)),
            child: Text(s.t('mk_reset'), style: TextStyle(fontSize: 16, color: AppColors.accent)),
          ),
        ]),
      ),
      Expanded(
      child: SingleChildScrollView(
        controller: widget.scrollController,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (popular.isNotEmpty) ...[
              label('mk_popular_brands'),
              GridView.count(
                key: const ValueKey('mk-filter-popular'),
                crossAxisCount: 4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
                childAspectRatio: 0.95,
                children: [
                  for (final b in popular) _PopularBrand(brand: b, selected: picked == b, onTap: () => pick(b)),
                ],
              ),
              // "Bütün markaları göstər" (owner's Turbo.az pictures,
              // 12.12.2026): opens the full-screen Marka page (Populyar +
              // every brand) → Model → "Hazırdır", back to this sheet.
              const SizedBox(height: 8),
              SizedBox(
                height: 50,
                child: OutlinedButton(
                  key: const ValueKey('mk-filter-all-brands'),
                  onPressed: () => _pickBrandAndModels(s),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.accent,
                    side: BorderSide(color: AppColors.accent, width: 1.4),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Text(s.t('mk_show_all_brands'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
                ),
              ),
              const SizedBox(height: 12),
            ],
            // Marka and Model are only picked, never typed (owner,
            // 23.11.2026); a tap opens Marka → Model → "Hazırdır", which
            // comes back here (owner's Turbo.az pictures, 30.11.2026).
            _PickField(
              key: const ValueKey('mk-filter-brand'),
              label: s.t('mk_brand'),
              value: picked ?? s.t('svc_all'),
              leading: picked == null ? null : BrandBadge(picked, size: 30),
              onTap: () => _pickBrandAndModels(s),
            ),
            const SizedBox(height: 10),
            _PickField(
              key: const ValueKey('mk-filter-model'),
              label: s.t('mk_model'),
              value: _models.isEmpty ? s.t(picked == null ? 'svc_all' : 'mk_all_models') : _models.join(', '),
              onTap: picked == null ? null : () => _pickModels(s, picked),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String?>(
              key: const ValueKey('mk-filter-body'),
              initialValue: _body,
              isExpanded: true,
              decoration: InputDecoration(labelText: s.t('mk_body_type'), isDense: true),
              items: [
                DropdownMenuItem(value: null, child: Text(s.t('svc_all'))),
                for (final b in kMarketBodyTypes) DropdownMenuItem(value: b, child: Text(s.t('mk_body_$b'))),
              ],
              onChanged: (v) => setState(() => _body = v),
            ),
            // In stock / on order (owner, 25.10.2026, 0065); none = all.
            const SizedBox(height: 12),
            label('mk_availability'),
            Wrap(spacing: 6, runSpacing: 6, children: [
              ChoiceChip(
                key: const ValueKey('mk-filter-avail-all'),
                label: Text(s.t('svc_all')),
                selected: _avail == null,
                onSelected: (_) => setState(() => _avail = null),
              ),
              for (final a in kMarketAvailability)
                ChoiceChip(
                  key: ValueKey('mk-filter-avail-$a'),
                  label: Text(s.t('mk_avail_$a')),
                  selected: _avail == a,
                  onSelected: (_) => setState(() => _avail = a),
                ),
            ]),
            // Wheel formula (not for trailers), equipment (the ad has all
            // chosen), damage — owner, 25.10.2026, 0065.
            if (marketHasAxleFormula(cat)) ...[
              const SizedBox(height: 12),
              label('mk_axle_formula'),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final a in kMarketAxleFormulas)
                  ChoiceChip(
                    key: ValueKey('mk-filter-axle-$a'),
                    label: Text(a),
                    selected: _axle == a,
                    onSelected: (on) => setState(() => _axle = on ? a : null),
                  ),
              ]),
            ],
            const SizedBox(height: 12),
            label('mk_equipment'),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final e in kMarketEquipment)
                FilterChip(
                  key: ValueKey('mk-filter-eq-$e'),
                  label: Text(s.t('mk_eq_$e')),
                  selected: _equip.contains(e),
                  onSelected: (on) => setState(() => on ? _equip.add(e) : _equip.remove(e)),
                ),
            ]),
            const SizedBox(height: 12),
            label('mk_condition'),
            Wrap(spacing: 6, runSpacing: 6, children: [
              ChoiceChip(
                key: const ValueKey('mk-filter-damage-all'),
                label: Text(s.t('svc_all')),
                selected: _damaged == null,
                onSelected: (_) => setState(() => _damaged = null),
              ),
              for (final d in const [false, true])
                ChoiceChip(
                  key: ValueKey('mk-filter-damage-$d'),
                  label: Text(s.t(d ? 'mk_damage_yes' : 'mk_damage_no')),
                  selected: _damaged == d,
                  onSelected: (_) => setState(() => _damaged = d),
                ),
            ]),
            const SizedBox(height: 10),
            // Picked from the city list, never typed (owner, 06.12.2026).
            MarketCityField(
              key: const ValueKey('mk-filter-city'),
              s: s,
              city: _city,
              decoration: InputDecoration(labelText: s.t('mk_city'), isDense: true),
              onChanged: (v) => setState(() => _city = v),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: field(_minPrice, s.t('mk_price_from'), number: true)),
              const SizedBox(width: 10),
              Expanded(child: field(_maxPrice, s.t('mk_price_to'), number: true)),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              // The year wheel (owner, 06.12.2026): picked, never typed.
              Expanded(
                  child: MarketYearField(
                      key: const ValueKey('mk-filter-year-from'),
                      s: s,
                      label: s.t('mk_year_from'),
                      value: _yearFrom,
                      decoration: InputDecoration(labelText: s.t('mk_year_from'), isDense: true),
                      onChanged: (v) => setState(() => _yearFrom = v))),
              const SizedBox(width: 10),
              Expanded(
                  child: MarketYearField(
                      key: const ValueKey('mk-filter-year-to'),
                      s: s,
                      label: s.t('mk_year_to'),
                      value: _yearTo,
                      decoration: InputDecoration(labelText: s.t('mk_year_to'), isDense: true),
                      onChanged: (v) => setState(() => _yearTo = v))),
            ]),
            const SizedBox(height: 10),
            field(_maxKm, s.t('mk_max_km'), number: true),
          ],
        ),
      ),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 12 + MediaQuery.viewInsetsOf(context).bottom),
          child: FilledButton(
            key: const ValueKey('mk-filter-show'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: () => Navigator.pop(
              context,
              widget.filter.copyWith(
                brand: () => _t(_brand),
                models: () => _t(_brand) == null ? const [] : _models,
                bodyType: () => _body,
                availability: () => _avail,
                axleFormula: () => marketHasAxleFormula(cat) ? _axle : null,
                equipment: () => [for (final e in kMarketEquipment) if (_equip.contains(e)) e],
                damaged: () => _damaged,
                city: () => (_city ?? '').trim().isEmpty ? null : _city!.trim(),
                minPrice: () => _i(_minPrice)?.toDouble(),
                maxPrice: () => _i(_maxPrice)?.toDouble(),
                yearFrom: () => marketYearRange(_yearFrom, _yearTo).$1,
                yearTo: () => marketYearRange(_yearFrom, _yearTo).$2,
                maxMileage: () => _i(_maxKm),
              ),
            ),
            child: Text(s.t('mk_show_ads'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500)),
          ),
        ),
      ),
    ]);
  }
}

/// A popular brand in the filter: its logo (or letters) and its name.
class _PopularBrand extends StatelessWidget {
  final String brand;
  final bool selected;
  final VoidCallback onTap;
  const _PopularBrand({required this.brand, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.accentFill.withValues(alpha: AppColors.isDay ? 0.12 : 0.16) : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: selected ? AppColors.accentFill : Colors.transparent),
      ),
      child: InkWell(
        key: ValueKey('mk-pop-brand-$brand'),
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            BrandBadge(brand, size: 44),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(brand,
                  maxLines: 1,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                      color: selected ? AppColors.accent : AppColors.text)),
            ),
          ]),
        ),
      ),
    );
  }
}

class MarketFloatingFilters extends StatelessWidget {
  const MarketFloatingFilters({super.key, required this.s, required this.onTap, this.active = false});
  final AppStrings s;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Material(
      key: const ValueKey('mk-float-filters'),
      color: AppColors.accentFill,
      elevation: 6,
      shadowColor: Colors.black54,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.tune, color: Colors.white, size: 22),
            const SizedBox(width: 8),
            Text(s.t('mk_filters'), style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w500)),
            if (active) ...[
              const SizedBox(width: 6),
              Container(width: 8, height: 8, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
            ],
          ]),
        ),
      ),
    );
  }
}

/// A closed field of the filter sheet (Marka / Model): its label, the chosen
/// value (or "Hamısı") and a ›; a tap opens the picking page. Never typed.
class _PickField extends StatelessWidget {
  const _PickField({super.key, required this.label, required this.value, required this.onTap, this.leading});
  final String label;
  final String? value;
  final VoidCallback? onTap;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final off = onTap == null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(labelText: label, isDense: true, enabled: !off),
        child: Row(children: [
          if (leading != null) ...[leading!, const SizedBox(width: 10)],
          Expanded(
            child: Text(value ?? '—',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 16, color: off || value == null ? AppColors.textSoft : AppColors.text)),
          ),
          Icon(Icons.chevron_right, color: AppColors.textSoft),
        ]),
      ),
    );
  }
}
