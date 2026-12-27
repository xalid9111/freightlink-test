import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/cities.dart';
import '../../../../core/constants/countries.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/localization/locale_controller.dart';
import '../../../../core/perf/scroll_perf.dart';
import '../../../../core/router/floating_nav.dart';
import '../../../../core/router/guest_access.dart';
import '../../../../core/router/safe_navigation.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/image_decode.dart';
import '../../../../core/utils/light_image.dart';
import '../../../../core/widgets/page_hero.dart';
import '../../../cargo/presentation/browser_loads/browser_loads_html.dart';
import '../../../cargo/presentation/browser_loads/browser_parts.dart';
import '../../../cargo/presentation/browser_loads/browser_view_stub.dart'
    if (dart.library.js_interop) '../../../cargo/presentation/browser_loads/browser_view_web.dart';
import '../../../cargo/presentation/providers/cargo_providers.dart' show cargoDetailProvider;
import '../../../favorites/favorites.dart' show FavTab, openFavorites;
import '../../../notices/notices.dart';
import '../../../promo/promo_cross.dart' show promoCrossProvider;
import '../../domain/market_models.dart';
import '../market_card.dart' show marketCardDetails;
import '../market_providers.dart';
import 'browser_market_html.dart';
import 'browser_market_state.dart';

/// TIR Bazarı on the phone with the browser's own scrolling (owner,
/// 27.12.2026 — the admins' trial, the same switch as Yüklər): the look, data,
/// order and actions of MarketHomeScreen, whose own list stays the page for
/// everybody else.
class BrowserMarketPage extends ConsumerWidget {
  final BrowserMarketState state;
  const BrowserMarketPage({super.key, required this.state});

  static final _css = browserPageCss(asset: browserAssetUrl) + marketPageCss;

  static const _heroIcon = Icons.local_shipping;

  void _tap(BuildContext context, WidgetRef ref, String action, String value) {
    final s = ref.read(stringsProvider);
    switch (action) {
      case 'open':
        context.pushOnce('/market/l/$value');
      case 'like':
        if (askSignIn(context)) return;
        ref.read(marketFavoriteIdsProvider.notifier).toggle(value).catchError((_) {});
      case 'bell':
        if (askSignIn(context)) return;
        context.pushOnce('/notifications');
      case 'favorites':
        openFavorites(context, FavTab.market);
      case 'hero-edit':
        showPageHeroEditor(context, strings: s, page: 'market', hero: ref.read(pageHeroShownProvider('market')).hero, icon: _heroIcon);
      case 'new':
        state.onNewAd();
      case 'search':
        state.onSearch();
      case 'search-clear':
        state.onClearSearch();
      case 'filters':
        state.onFilters();
      case 'brand-clear':
        state.onClearBrand();
      case 'mine':
        context.pushOnce('/market/mine');
      case 'place':
        context.pushOnce(value);
      case 'load':
        context.pushOnce('/load/$value');
      case 'retry':
        state.onRefresh();
    }
  }

  String _topHtml(WidgetRef ref, AppStrings s) {
    final notices = ref.watch(unreadNoticesProvider);
    return '<div class="top">${iconHtml(_heroIcon.codePoint, 26, color: 'var(--ac)')}<h1>${esc(s.t('nav_market'))}</h1>'
        '<button type="button" class="ib tap" aria-label="${esc(s.t('ntf_title'))}" ${tapAttr('bell')}>'
        '${iconHtml((notices > 0 ? Icons.notifications : Icons.notifications_none).codePoint, 28)}'
        '${notices > 0 ? '<span class="bdg" style="background:${cssColor(AppColors.danger)}">${esc(noticeBadgeLabel(notices))}</span>' : ''}</button>'
        '<button type="button" class="ib fv tap" aria-label="${esc(s.t('mk_favorites'))}" ${tapAttr('favorites')}>'
        '${iconHtml(Icons.favorite_border.codePoint, 28)}</button></div>';
  }

  String _bannerHtml(WidgetRef ref, AppStrings s, double width, double dpr) {
    final day = AppColors.isDay;
    final shown = ref.watch(pageHeroShownProvider('market'));
    final hero = shown.hero;
    final img = hero?.imageFor(day: day);
    final at = hero?.alignmentFor(day: day) ?? Alignment.center;
    final zoom = hero?.zoomFor(day: day) ?? 1;
    final box = BoxConstraints.tightFor(width: width, height: 150);
    return marketBannerHtml(
      photo: img,
      light: img == null ? null : lightImageUrl(img, heroDecodeWidth(box, dpr, zoom) ?? kLightWidths.last),
      place: '${((at.x + 1) * 50).toStringAsFixed(2)}% ${((at.y + 1) * 50).toStringAsFixed(2)}%',
      zoom: zoom,
      known: shown.known,
      texts: shown.known && (img == null || (hero?.showText ?? true)),
      kicker: s.t('nav_market'),
      title: hero?.title ?? s.t('mk_hero_title'),
      accent: hero?.titleAccent ?? s.t('mk_hero_accent'),
      subtitle: hero?.subtitle ?? s.t('mk_hero_subtitle'),
      icon: _heroIcon.codePoint,
      pencil: Icons.edit_outlined.codePoint,
      editLabel: isAdminUser(ref) ? s.t('mk_hero_edit') : null,
    );
  }

  String _searchHtml(AppStrings s) {
    final f = state.filter;
    final chosen = state.searchLabel.isNotEmpty;
    final clear = f.brand != null || f.model != null || (f.q ?? '').isNotEmpty;
    return '<div class="sb"><button type="button" class="q" ${tapAttr('search')}>${iconHtml(Icons.search.codePoint, 24, color: 'var(--ac)')}'
        '<span${chosen ? '' : ' class="hint"'}>${esc(chosen ? state.searchLabel : s.t('mk_search_hint'))}</span></button>'
        '${clear ? '<button type="button" class="ib x tap" aria-label="${esc(s.t('cat_reset'))}" ${tapAttr('search-clear')}>${iconHtml(Icons.close.codePoint, 24)}</button>' : ''}'
        '<button type="button" class="ib tap${f.hasDetails ? ' on' : ''}" aria-label="${esc(s.t('mk_filters'))}" ${tapAttr('filters')}>'
        '${iconHtml(Icons.tune.codePoint, 24)}</button></div>';
  }

  /// Loads whose Premium chose TIR Bazarı (CrossPremiumLoadsStrip, 0101).
  PageBlock? _loadsBlock(WidgetRef ref, AppStrings s, String lang) {
    final cards = [
      for (final id in ref.watch(promoCrossProvider('market')).valueOrNull ?? const <String>[])
        if (ref.watch(cargoDetailProvider(id)).valueOrNull case final c?)
          '<div class="xc tap" role="button" ${tapAttr('load', c.id)}>'
              '<div>${esc('${Countries.label(c.pickupCountry, lang)} → ${Countries.label(c.destinationCountry, lang)}')}</div>'
              '<small>${esc('${c.pickupCity} → ${c.destinationCity}')}</small>'
              '${c.offeredPrice > 0 ? '<b>${esc('${c.offeredPrice.toStringAsFixed(0)} ${c.currency}')}</b>' : ''}</div>',
    ];
    if (cards.isEmpty) return null;
    return PageBlock(
        'cross-loads',
        '<div class="xl"><div><img src="${esc(browserAssetUrl(MarketPromoKind.premium.asset))}" alt="">${esc(s.t('promo_cross_loads'))}</div>'
            '<div class="xs">${cards.join()}</div></div>');
  }

  List<PageBlock> _adBlocks(WidgetRef ref, AppStrings s, String lang, int photoPx) {
    final feed = state.feed;
    if (feed.items.isEmpty) {
      if (feed.loading) return const [PageBlock('wait', '<div class="wait big"><i></i></div>')];
      if (feed.error != null) {
        return [
          PageBlock(
              'msg',
              '<div class="none er">${esc(s.t('home_error_loading'))}<br>'
                  '<button type="button" class="lnk tap" ${tapAttr('retry')}>${esc(s.t('common_try_again'))}</button></div>')
        ];
      }
      return [PageBlock('msg', '<div class="none">${esc(s.t('mk_empty'))}</div>')];
    }
    final liked = ref.watch(marketFavoriteIdsProvider);
    final photos = !PerfFlags.noImages.value;
    final look = MarketCardLook(
      truck: Icons.local_shipping_outlined.codePoint,
      heart: Icons.favorite.codePoint,
      heartEmpty: Icons.favorite_border.codePoint,
      swap: Icons.swap_horiz.codePoint,
      percent: Icons.percent.codePoint,
      premiumIcon: browserAssetUrl(MarketPromoKind.premium.asset),
      vipIcon: browserAssetUrl(MarketPromoKind.vip.asset),
      onOrderLabel: s.t('mk_avail_on_order'),
      soldLabel: s.t('mk_sold'),
      likeLabel: s.t('mk_favorites'),
    );
    final seen = <String, int>{}; // a VIP ad can come again further down
    return [
      for (final (l, _) in state.entries)
        PageBlock('ad-${l.id}-${seen[l.id] = (seen[l.id] ?? 0) + 1}', cls: 'c1', marketCardHtml(_card(l, s, lang, photos ? photoPx : null, liked.contains(l.id)), look)),
      if (feed.loading) const PageBlock('wait', '<div class="wait"><i></i></div>'),
      if (!feed.loading && feed.hasMore) PageBlock('more', '<div data-more="${feed.error == null ? '' : 'scroll'}"></div>'),
    ];
  }

  MarketCardData _card(MarketListing l, AppStrings s, String lang, int? photoPx, bool liked) {
    final city = (l.city ?? '').trim().isNotEmpty
        ? Cities.label(l.city!, lang)
        : ((l.country ?? '').trim().isNotEmpty ? Countries.find(l.country)?.name(lang) ?? l.country! : '');
    final (agoKey, agoN) = marketAgo(l.publishedAt ?? l.createdAt);
    final cover = photoPx == null ? null : l.cover;
    return MarketCardData(
      id: l.id,
      price: marketPrice(l.price, l.currency),
      name: [l.brand, l.model].whereType<String>().join(' '),
      details: marketCardDetails(l),
      place: [if (city.isNotEmpty) city, s.t(agoKey, {'n': '$agoN'})].join(', '),
      photo: cover,
      light: cover == null ? null : lightImageUrl(cover, photoPx!, photo: true),
      liked: liked,
      barter: l.barter,
      credit: l.credit,
      onOrder: l.onOrder,
      sold: l.status == MarketStatus.sold,
      premium: l.premiumActive(),
      vip: l.vipActive(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final lang = ref.watch(currentLocaleProvider).languageCode;
    final mq = MediaQuery.of(context);
    final width = mq.size.width - 32;
    final f = state.filter;
    final card = BoxConstraints.tightFor(width: (width - 12 * (state.columns - 1)) / state.columns, height: 140);
    final ads = placeAdsBlock(ref, s, 'market');
    final loads = _loadsBlock(ref, s, lang);
    final brand = [f.brand, if (f.chosenModels.isNotEmpty) f.chosenModels.join(', ')].whereType<String>().join(' ');
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: BrowserPageView(
          key: const ValueKey('browser-market'),
          cls: 'mkt',
          css: _css,
          vars: {
            ...browserColorVars(context),
            '--cols': '${state.columns}',
            '--ch': '${state.cardHeight}px',
            '--pb': '${40 + mq.padding.bottom}px',
            '--fb': '${12 + mq.padding.bottom}px',
            '--g18': cssColor(Color.lerp(AppColors.card, AppColors.accentFill, 0.18)!),
            '--pv': cssColor(AppColors.promoVip),
            '--pp': cssColor(AppColors.promoPremium, 0.8),
          },
          day: AppColors.isDay,
          guardHeight: FloatingNavScope.of(context),
          onTap: (a, v) => _tap(context, ref, a, v),
          onNearEnd: state.onMore,
          onRefresh: state.onRefresh,
          onScrolling: state.onScrolling,
          floatAfter: 'search',
          floating: '<button type="button" class="tap" ${tapAttr('filters')}>${iconHtml(Icons.tune.codePoint, 22)}'
              '<span>${esc(s.t('mk_filters'))}</span>${f.hasDetails ? '<u></u>' : ''}</button>',
          blocks: [
            PageBlock('top', _topHtml(ref, s)),
            PageBlock('banner', _bannerHtml(ref, s, width, mq.devicePixelRatio)),
            PageBlock(
                'new',
                '<button type="button" class="new tap" ${tapAttr('new')}><div data-fit><span>'
                    '${iconHtml(Icons.add_circle_outline.codePoint, 26)}${esc(s.t('mk_place_ad'))}</span></div></button>'),
            PageBlock('search', _searchHtml(s)),
            const PageBlock('sp', '<div class="sp"></div>'),
            if (ads != null) ads,
            if (loads != null) loads,
            PageBlock(
                'head',
                '<div class="ah"><h2>${esc(s.t('mk_ads_title'))}</h2><button type="button" class="tap" ${tapAttr('mine')}>'
                    '${esc(s.t('mk_my_ads'))}${iconHtml(Icons.chevron_right.codePoint, 18)}</button></div>'),
            if (f.brand != null || f.model != null)
              PageBlock(
                  'brand',
                  '<div class="bc"><span>${esc(brand)}</span><button type="button" class="tap" ${tapAttr('brand-clear')}>'
                      '${iconHtml(Icons.clear.codePoint, 18)}</button></div>'),
            ..._adBlocks(ref, s, lang, decodeWidthFor(card, mq.devicePixelRatio)),
          ],
        ),
      ),
    );
  }
}
