import '../../../core/widgets/neu_surface.dart';
import '../../cargo/presentation/widgets/cargo_picture.dart' show HeaderCircle;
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
import '../../../core/widgets/mouse_drag_scroll.dart';
import '../../../core/widgets/page_hero.dart';
import '../../auth/data/activities_repository.dart';
import '../../auth/domain/activities.dart';
import '../../auth/presentation/providers/auth_providers.dart' show currentUserIdProvider;
import '../../cargo/domain/vip_rows.dart' show vipRotation;
import '../domain/market_catalog.dart';
import '../domain/market_models.dart';
import 'market_brand_picker.dart';
import 'market_card.dart';
import 'market_home_desktop.dart';
import 'market_providers.dart';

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

  @override
  void initState() {
    super.initState();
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
    final columns = ((MediaQuery.sizeOf(context).width - 32) / (260 + 12)).ceil().clamp(1, 8);
    final entries = marketFeedWithPremium(
        premium,
        vipChessboard([for (final l in feed.items) if (!l.vipActive() && !premiumIds.contains(l.id)) l], vip,
            columns: columns, rotation: vipRotation(DateTime.now())),
        id: (l) => l.id,
        rotation: vipRotation(DateTime.now()));
    // Filter changed elsewhere ("Hamısına bax", reset): show its text.
    ref.listen<MarketFilter>(marketFilterProvider, (_, next) {
      final label = _searchLabel(next);
      if (_search.text != label) _search.text = label;
    });

    return Scaffold(
      body: Stack(children: [
      SafeArea(
        bottom: false,
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.pixels > n.metrics.maxScrollExtent - 600) ref.read(marketFeedProvider.notifier).loadMore();
            if (n.metrics.axis == Axis.vertical && n.depth == 0) _checkFloatFilters(n.metrics);
            return false;
          },
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  sliver: SliverList.list(children: [
                    Row(
                      children: [
                        if (!AppColors.neumorph) ...[
                        Icon(Icons.local_shipping, color: AppColors.accent, size: 26),
                        const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: AppColors.neumorph
                              ? Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                                  Text(s.t('nav_market'),
                                      style: TextStyle(fontSize: 28, fontWeight: FontWeight.w600, color: AppColors.text)),
                                  Text(s.t('mk_buy_sell'), style: TextStyle(fontSize: 13.5, color: AppColors.textSoft)),
                                ])
                              : Text(s.t('nav_market'),
                                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: AppColors.text)),
                        ),
                        // "Bildirişlər" left of the heart (owner, 17.11.2026).
                        // Neumorf (0137): the same two buttons, raised round.
                        if (AppColors.neumorph) ...[
                          NoticeBell(
                            strings: s,
                            size: 21,
                            frame: (icon, onTap, tip) => HeaderCircle(tooltip: tip, onTap: onTap, child: icon),
                          ),
                          const SizedBox(width: 10),
                          HeaderCircle(
                            tooltip: s.t('mk_favorites'),
                            onTap: () => openFavorites(context, FavTab.market),
                            child: Icon(Icons.favorite, size: 20, color: AppColors.accent),
                          ),
                        ] else ...[
                        NoticeBell(strings: s, size: 28, frame: NoticeBell.plain),
                        IconButton(
                          tooltip: s.t('mk_favorites'),
                          onPressed: () => openFavorites(context, FavTab.market),
                          icon: const Icon(Icons.favorite_border, size: 28),
                        ),
                        ],
                      ],
                    ),
                    // Banner (owner, 21.10.2026): the same as on the computer,
                    // night / day picture, the admin changes it here too.
                    const SizedBox(height: 8),
                    // Neumorf (0137): the banner in a pressed-in frame (kept, B).
                    NeuInsetFrame(
                      child: PageHeroBanner(
                        page: 'market',
                        strings: s,
                        kicker: s.t('nav_market'),
                        defaultTitle: s.t('mk_hero_title'),
                        defaultAccent: s.t('mk_hero_accent'),
                        defaultSubtitle: s.t('mk_hero_subtitle'),
                        icon: Icons.local_shipping,
                        height: 150,
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Neumorf (0137), approved picture B: the search and
                    // "+ Elan yerləşdir" on one line (the same field and the
                    // same button), then the types and the popular brands.
                    if (AppColors.neumorph) ...[
                      Row(key: _searchKey, children: [
                        Expanded(
                          child: _SearchBox(
                            controller: _search,
                            hint: s.t('mk_search_hint'),
                            highlighted: filter.hasDetails,
                            onOpen: () => _openSearch(context, s, filter),
                            onClear: filter.brand != null || filter.model != null || (filter.q ?? '').isNotEmpty
                                ? () => _setFilter(filter.copyWith(q: () => null, brand: () => null, model: () => null))
                                : null,
                            onFilters: () => _openFilters(context, s, filter),
                          ),
                        ),
                        const SizedBox(width: 10),
                        FilledButton(
                          key: const ValueKey('mk-new-ad'),
                          onPressed: () => openNewMarketAd(context, ref, s),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 52),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                          ),
                          child: Text('+ ${s.t('mk_new_ad_short')}'),
                        ),
                      ]),
                      const SizedBox(height: 14),
                    ] else ...[
                    MarketNewAdButton(s: s, onTap: () => openNewMarketAd(context, ref, s)),
                    const SizedBox(height: 14),
                    ],
                    // The type pills stay only in Neumorf (owner's picture,
                    // 30.11.2026: the classic page has the button, then the
                    // search).
                    if (AppColors.neumorph) ...[
                    SizedBox(
                      height: AppColors.neumorph ? 56 : 44,
                      child: MouseDragScroll(child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: AppColors.neumorph ? const EdgeInsets.fromLTRB(2, 4, 2, 8) : null,
                        children: [
                          for (final c in MarketCategory.values)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: _CategoryChip(
                                icon: marketCategoryIcon(c),
                                label: s.t(c.labelKey),
                                selected: filter.category == c,
                                onTap: () => _setFilter(filter.copyWith(
                                  category: () => filter.category == c ? null : c,
                                  brand: () => null,
                                  model: () => null,
                                )),
                              ),
                            ),
                        ],
                      )),
                    ),
                    const SizedBox(height: 12),
                    ],
                    if (AppColors.neumorph)
                      // The popular brands as round raised buttons (the same
                      // list and choice as the filter's popular brands).
                      SizedBox(
                        key: const ValueKey('mk-neu-brands'),
                        height: 96,
                        child: MouseDragScroll(child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.fromLTRB(2, 4, 2, 4),
                          children: [
                            for (final b in [
                              for (final b in kMarketPopularBrands)
                                if (filter.category == null || marketBrands(filter.category!).contains(b)) b
                            ])
                              Padding(
                                padding: const EdgeInsets.only(right: 14),
                                child: _NeuBrand(
                                  brand: b,
                                  selected: filter.brand == b,
                                  onTap: () => _setFilter(filter.copyWith(
                                    brand: () => filter.brand == b ? null : b,
                                    model: () => null,
                                  )),
                                ),
                              ),
                          ],
                        )),
                      )
                    else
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
                    // The ad card of the parks, services and shops whose Premium
                    // chose TIR Bazarı (owner's picture, 07.11.2026, 0103).
                    PlaceCrossStrip(s: s, place: 'market'),
                    // Loads whose Premium chose TIR Bazarı (owner, 07.11.2026, 0101).
                    CrossPremiumLoadsStrip(s: s),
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
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    sliver: SliverGrid(
                      // Rows as tall as the card at the chosen text size, a
                      // little more room between them (owner, 25.10.2026).
                      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 260,
                        mainAxisSpacing: 18,
                        crossAxisSpacing: 12,
                        mainAxisExtent: MarketFeedCard.extentFor(context),
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, i) => MarketFeedCard(
                            // A VIP ad can come again further down: keys by place.
                            key: ValueKey('${entries[i].$2 ? 'vip' : 'ad'}-$i-${entries[i].$1.id}'),
                            l: entries[i].$1),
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
      Positioned(
        right: 16,
        bottom: MediaQuery.paddingOf(context).bottom + 12,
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

class _CategoryChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _CategoryChip({required this.icon, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.accent : AppColors.text;
    // Neumorf (0137): a raised pill; the chosen one orange (approved picture).
    if (AppColors.neumorph) {
      return InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: selected
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(colors: [AppColors.accent, AppColors.accentFill]),
                  boxShadow: [BoxShadow(color: AppColors.accent.withValues(alpha: 0.4), blurRadius: 10, offset: const Offset(0, 4))],
                )
              : neuRaisedDecoration(radius: 16, depth: 0.6),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 18, color: selected ? Colors.white : AppColors.textSoft),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(color: selected ? Colors.white : AppColors.text, fontWeight: FontWeight.w400)),
          ]),
        ),
      );
    }
    return Material(
      color: selected ? AppColors.accent.withValues(alpha: 0.10) : AppColors.card,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? AppColors.accent : AppColors.line, width: selected ? 1.5 : 1),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 18, color: fg),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(color: fg, fontWeight: FontWeight.w400)),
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
    final neu = AppColors.neumorph;
    final noLine = OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none);
    Widget field = Focus(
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
          filled: !neu,
          fillColor: AppColors.card,
          border: neu ? noLine : OutlineInputBorder(
              borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppColors.line)),
          enabledBorder: neu ? noLine : OutlineInputBorder(
              borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppColors.line)),
          focusedBorder: neu ? noLine : null,
        ),
      ),
    );
    // Neumorf (0137): the search field pressed in (approved picture).
    if (neu) field = Container(key: const ValueKey('mk-search-neu'), decoration: neuInsetDecoration(radius: 18), child: field);
    return field;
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
  late final _city = TextEditingController(text: widget.filter.city ?? '');
  late final _minPrice = TextEditingController(text: widget.filter.minPrice?.round().toString() ?? '');
  late final _maxPrice = TextEditingController(text: widget.filter.maxPrice?.round().toString() ?? '');
  late final _yearFrom = TextEditingController(text: widget.filter.yearFrom?.toString() ?? '');
  late final _yearTo = TextEditingController(text: widget.filter.yearTo?.toString() ?? '');
  late final _maxKm = TextEditingController(text: widget.filter.maxMileage?.toString() ?? '');
  late String? _body = widget.filter.bodyType;
  late String? _avail = widget.filter.availability;
  late String? _axle = widget.filter.axleFormula;
  late final _equip = {...widget.filter.equipment};
  late bool? _damaged = widget.filter.damaged;

  @override
  void dispose() {
    for (final c in [_brand, _city, _minPrice, _maxPrice, _yearFrom, _yearTo, _maxKm]) {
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
              const SizedBox(height: 10),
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
            field(_city, s.t('mk_city')),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: field(_minPrice, s.t('mk_price_from'), number: true)),
              const SizedBox(width: 10),
              Expanded(child: field(_maxPrice, s.t('mk_price_to'), number: true)),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: field(_yearFrom, s.t('mk_year_from'), number: true)),
              const SizedBox(width: 10),
              Expanded(child: field(_yearTo, s.t('mk_year_to'), number: true)),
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
                city: () => _t(_city),
                minPrice: () => _i(_minPrice)?.toDouble(),
                maxPrice: () => _i(_maxPrice)?.toDouble(),
                yearFrom: () => _i(_yearFrom),
                yearTo: () => _i(_yearTo),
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

/// Neumorf (0137): a popular brand as a round raised button with its logo
/// (or letters) and its name under it; pressed in and orange when chosen.
class _NeuBrand extends StatelessWidget {
  final String brand;
  final bool selected;
  final VoidCallback onTap;
  const _NeuBrand({required this.brand, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: ValueKey('mk-neu-brand-$brand'),
      borderRadius: BorderRadius.circular(30),
      onTap: onTap,
      child: SizedBox(
        width: 62,
        child: Column(children: [
          Container(
            width: 58,
            height: 58,
            decoration: selected
                ? neuInsetDecoration(radius: 29)
                : BoxDecoration(color: AppColors.card, shape: BoxShape.circle, boxShadow: AppColors.neuRaised(depth: 0.7)),
            alignment: Alignment.center,
            child: ClipOval(child: BrandBadge(brand, size: 38)),
          ),
          const SizedBox(height: 6),
          Text(brand,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: selected ? AppColors.accent : AppColors.textSoft)),
        ]),
      ),
    );
  }
}

/// The floating "Filtrlər" pill (owner's Turbo.az pictures, 30.11.2026): the
/// filter icon + the word, orange, raised; a dot when a filter is on.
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
