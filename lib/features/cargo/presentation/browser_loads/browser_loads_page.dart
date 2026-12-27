import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/brand/site_logos.dart';
import '../../../../core/constants/cities.dart';
import '../../../../core/constants/countries.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/localization/locale_controller.dart';
import '../../../../core/perf/startup_meter.dart';
import '../../../../core/router/floating_nav.dart';
import '../../../../core/router/guest_access.dart';
import '../../../../core/router/safe_navigation.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/light_image.dart';
import '../../../../core/widgets/framed_image.dart';
import '../../../../core/widgets/tirlink_wordmark.dart';
import '../../../../models/cargo_model.dart';
import '../../../../repositories/profile_repository.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../empty_trucks/data/empty_truck_repository.dart';
import '../../../favorites/favorites.dart' show FavTab, openFavorites;
import '../../../market/domain/market_models.dart' show MarketPromoKind, MarketPromoKindX;
import '../../../notices/notices.dart';
import '../../domain/cargo_categories.dart';
import '../../domain/cargo_pictures.dart' show cargoPictureCategory;
import '../../domain/truck_types.dart';
import '../cargo_marketplace_screen.dart';
import '../providers/cargo_media_providers.dart';
import '../providers/cargo_providers.dart';
import '../providers/category_providers.dart';
import '../providers/route_filter.dart';
import '../widgets/cargo_card.dart';
import '../widgets/cargo_share_sheet.dart';
import '../widgets/live_map_day_geo.dart' show kDayImgH, kDayImgW;
import '../widgets/live_map_night_geo.dart' show kNightImgH, kNightImgW;
import '../widgets/wheel_feed.dart';
import 'browser_loads_html.dart';
import 'browser_loads_state.dart';
import 'browser_view_stub.dart' if (dart.library.js_interop) 'browser_view_web.dart';

/// "#RRGGBBAA".
String cssColor(Color c, [double? alpha]) {
  String two(double v) => (v * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
  return '#${two(c.r)}${two(c.g)}${two(c.b)}${two(alpha ?? c.a)}';
}

/// Yüklər on the phone with the browser's own scrolling (owner, 27.12.2026,
/// stage 1 — the admins' trial): the look, data, order and actions of
/// CargoMarketplaceScreen, whose own list stays the page for everybody else.
class BrowserLoadsPage extends ConsumerStatefulWidget {
  final BrowserLoadsState state;
  const BrowserLoadsPage({super.key, required this.state});

  @override
  ConsumerState<BrowserLoadsPage> createState() => _BrowserLoadsPageState();
}

class _BrowserLoadsPageState extends ConsumerState<BrowserLoadsPage> {
  /// Cards put on the page at once; the rest as the end comes near.
  static const _step = 40;
  int _limit = _step;
  late final String _css = browserPageCss(asset: browserAssetUrl);

  BrowserLoadsState get _s => widget.state;

  int get _cards => _s.rows.fold(0, (n, r) => n + r.length);

  CargoModel? _load(String id) => _s.loads.where((c) => c.id == id).firstOrNull;

  void _more() {
    if (!mounted) return;
    if (_cards > _limit) {
      setState(() => _limit += _step);
    } else {
      _s.onMore?.call();
    }
  }

  ({String route, String weight, String? type, String? icon, String date, String price}) _texts(CargoModel c, AppStrings s, String lang) {
    final from = Countries.find(c.pickupCountry), to = Countries.find(c.destinationCountry);
    final tons = c.weightKg / 1000;
    final kind = cargoPictureCategory(truckType: c.truckType, groupage: c.groupage);
    final truck = (c.truckType ?? '').trim();
    return (
      route:
          '${from?.flag ?? ''} ${Cities.label(c.pickupCity, lang)} → ${to?.flag ?? ''} ${Cities.label(c.destinationCity, lang)}'.trim(),
      weight: c.weightKg < 1000 ? '${loadNumber(c.weightKg)} kg' : '${tons.toStringAsFixed(tons == tons.roundToDouble() ? 0 : 1)} T',
      type: kind != null ? rowKindLabel(s, kind, lang) : (truck.isEmpty ? null : truckTypeLabel(s, truck)),
      icon: kind == null ? null : browserAssetUrl(categoryIconAsset(kind, night: !AppColors.isDay)),
      date: DateFormat('d MMM', lang).format(c.pickupDate),
      price: loadNumber(c.offeredPrice),
    );
  }

  String _avatar(String? url, String initials, double radius) {
    final f = ImageFraming.of(url);
    return avatarHtml(
      url: url,
      lightUrl: url == null ? null : avatarLightUrl(url, (radius * 6 * f.z).round().clamp(1, 1600)),
      initials: initials,
      radius: radius,
      ax: f.ax,
      ay: f.ay,
      z: f.z,
    );
  }

  Future<void> _tap(String action, String value) async {
    final s = ref.read(stringsProvider);
    switch (action) {
      case 'open':
        context.pushOnce('/cargo/$value');
      case 'like':
        if (askSignIn(context)) return;
        ref.read(cargoFavoriteIdsProvider.notifier).toggle(value).catchError((_) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('fav_cargo_failed'))));
        });
      case 'share':
        final c = _load(value);
        if (c == null) return;
        final t = _texts(c, s, ref.read(currentLocaleProvider).languageCode);
        await shareCargo(context, ref,
            cargoId: c.id,
            strings: s,
            text: cargoShareText(
              route: t.route,
              details: [t.weight, if (t.type != null) t.type!, t.date].join(' · '),
              price: '${t.price} ${c.currency}',
            ));
      case 'bell':
        if (askSignIn(context)) return;
        context.pushOnce('/notifications');
      case 'favorites':
        openFavorites(context, FavTab.loads);
      case 'profile':
        context.go('/profile');
      case 'jobs':
        context.pushOnce('/jobs');
      case 'add':
        context.pushOnce('/cargo/create');
      case 'carriers':
        _s.onCarriers();
      case 'section-carriers':
        ref.read(loadsSectionProvider.notifier).state = LoadsSection.carriers;
      case 'type':
        final n = ref.read(cargoCategoryFilterProvider.notifier);
        n.state = value == 'groupage' ? n.state.tapGroupage() : n.state.tapTruck(value);
      case 'enroute':
        context.pushOnce('/cargo/en-route');
      case 'from' || 'to':
        await pickRouteEnd(context, ref, s, isFrom: action == 'from');
      case 'swap':
        final n = ref.read(routeFilterProvider.notifier);
        n.state = n.state.swapped;
      case 'route-clear':
        ref.read(routeFilterProvider.notifier).state = const RouteFilter();
      case 'route-save':
        final key = ref.read(routeFilterProvider).key;
        final n = ref.read(savedRoutesProvider.notifier);
        ref.read(savedRoutesProvider).contains(key) ? n.remove(key) : n.add(key);
      case 'route-pick':
        final f = RouteFilter.fromKey(value);
        if (f != null) ref.read(routeFilterProvider.notifier).state = f;
      case 'route-drop':
        ref.read(savedRoutesProvider.notifier).remove(value);
      case 'reset':
        _s.onReset();
      case 'retry':
        _s.onRetry?.call();
    }
  }

  Map<String, String> _vars(BuildContext context, double height) {
    final mq = MediaQuery.of(context);
    final day = AppColors.isDay;
    return {
      '--ts': '${MediaQuery.textScalerOf(context).scale(100) / 100}',
      '--vh': '${height}px',
      '--pt': '${mq.padding.top + 10}px',
      '--pb': '${math.max(96.0, mq.padding.bottom + 16)}px',
      '--road': 'url("${browserAssetUrl(HomeRoadScene.assetFor(day: day))}")',
      '--room': day ? '$kDayImgW/$kDayImgH' : '$kNightImgW/$kNightImgH',
      '--bg': cssColor(AppColors.background),
      '--bg0': cssColor(AppColors.background, 0),
      '--bg95': cssColor(AppColors.background, 0.95),
      '--bg80': cssColor(AppColors.background, 0.8),
      '--hero': cssColor(AppColors.hero),
      '--card': cssColor(AppColors.card),
      '--card92': cssColor(AppColors.card, 0.92),
      '--alt': cssColor(AppColors.cardAlt),
      '--ln': cssColor(AppColors.line),
      '--tl': cssColor(AppColors.tileLine),
      '--tx': cssColor(AppColors.text),
      '--base': cssColor(TirLinkWordmark.baseColor),
      '--soft': cssColor(AppColors.textSoft),
      '--ac': cssColor(AppColors.accent),
      '--ac20': cssColor(AppColors.accent, 0.2),
      '--ac32': cssColor(AppColors.accent, 0.32),
      '--ac60': cssColor(AppColors.accent, 0.6),
      '--af': cssColor(AppColors.accentFill),
      '--glass': day ? cssColor(AppColors.tileBg, 0.92) : cssColor(AppColors.card, 0.82),
      '--jobs': day ? cssColor(AppColors.tileBg, 0.92) : cssColor(AppColors.card, 0.72),
    };
  }

  String _heroHtml(AppStrings s, String? homeLogo) {
    final uid = ref.watch(currentUserIdProvider);
    final me = ref.watch(currentUserProvider);
    final profile = uid == null ? null : ref.watch(publicProfileProvider(uid)).valueOrNull;
    final notices = ref.watch(unreadNoticesProvider);
    final favs = ref.watch(cargoFavoriteIdsProvider).length;
    final users = ref.watch(registeredUsersCountProvider).whenOrNull(data: statCount) ?? '—';
    final carriers = ref.watch(truckAdsCountProvider).whenOrNull(data: statCount) ?? '—';
    final logo = homeLogo == null
        ? browserAssetUrl(TirLinkWordmark.themedLogoAsset)
        : safeImageUrl(storageLightUrl(homeLogo, 256) ?? homeLogo) ?? '';
    String badge(String text, Color c) => '<span class="bdg" style="background:${cssColor(c)}">${esc(text)}</span>';
    return '<div class="hero"><div class="hd"><div><div data-fit>'
        '<div class="brand"><span><img src="${esc(logo)}"${homeLogo == null ? '' : ' data-o="${esc(safeImageUrl(homeLogo) ?? '')}"'} alt=""></span>'
        '<div><div class="wm">Tır<b>Link</b></div><div class="site">$kTirLinkSite</div></div></div>'
        '<div class="slog">${esc(s.t('home_hero_1'))} <b>${esc(s.t('home_hero_2'))}</b> ${esc(s.t('home_hero_3'))}</div></div></div>'
        '<div class="circles">'
        '<button type="button" class="hc tap" aria-label="${esc(s.t('ntf_title'))}" ${tapAttr('bell')}>'
        '${iconHtml((notices > 0 ? Icons.notifications : Icons.notifications_none).codePoint, 21)}'
        '${notices > 0 ? badge(noticeBadgeLabel(notices), AppColors.danger) : ''}</button>'
        '<button type="button" class="hc tap" aria-label="${esc(s.t('fav_cargo_title'))}" ${tapAttr('favorites')}>'
        '${iconHtml((favs > 0 ? Icons.favorite : Icons.favorite_border).codePoint, 21, color: 'var(--ac)')}'
        '${favs > 0 ? badge(favs > 99 ? '99+' : '$favs', AppColors.accentFill) : ''}</button>'
        '<button type="button" class="hc me tap" aria-label="${esc(s.t('nav_profile'))}" ${tapAttr('profile')}>'
        '${_avatar(profile?.avatarUrl, posterInitials((profile?.fullName ?? me?.fullName ?? '').trim()), 20.7)}'
        '${profile?.isVerified == true ? '<span class="ver">${iconHtml(Icons.verified.codePoint, 18, color: cssColor(AppColors.blue))}</span>' : ''}'
        '</button></div></div>'
        '<div class="stats" data-fit=".slog"><div>'
        '${statHtml(icon: Icons.local_shipping.codePoint, color: cssColor(AppColors.accent), value: _s.openLoads, label: s.t('home_stat_active'), action: 'top-list')}'
        '${statHtml(icon: Icons.groups_2_outlined.codePoint, color: cssColor(AppColors.blue), value: users, label: s.t('home_stat_users'))}'
        '${statHtml(icon: Icons.local_shipping_outlined.codePoint, color: cssColor(AppColors.online), value: carriers, label: s.t('et_section_carriers'), action: 'carriers')}'
        '</div></div><div class="room"></div><div class="acts">'
        '<button type="button" class="jobs tap" ${tapAttr('jobs')}>'
        '<img src="${esc(browserAssetUrl('assets/images/jobs/job_center_${AppColors.isDay ? 'day' : 'night'}.png'))}" alt="">${esc(s.t('job_center'))}</button>'
        '<button type="button" class="add tap" ${tapAttr('add')}><span>${esc(s.t('home_add_load'))}</span>'
        '<em>${iconHtml(Icons.add.codePoint, 24)}</em></button></div></div>';
  }

  String _typesHtml(AppStrings s) {
    final f = ref.watch(cargoCategoryFilterProvider);
    return '<div class="types">${[
      for (final c in kCategoryChoices)
        '<button type="button" class="tap${(c == 'groupage' ? f.groupage : f.truckType == c) ? ' on' : ''}" ${tapAttr('type', c)}>'
            '<em style="--m:url(&quot;${esc(browserAssetUrl(categoryIconAsset(c, night: !AppColors.isDay)))}&quot;)"></em>'
            '<div data-fit><span>${esc(s.t('cat_$c'))}</span></div><u></u></button>',
    ].join()}</div>';
  }

  String _searchHtml(AppStrings s, String lang) {
    final f = ref.watch(routeFilterProvider);
    final saved = ref.watch(savedRoutesProvider);
    String end(String action, String title, String? code, String? city) =>
        '<button type="button" class="end tap${code != null ? ' on' : ''}" ${tapAttr(action)}><small>${esc(s.t(title))}</small>'
        '<span>${esc(routeEndLabel(code, city, lang, s.t('route_any_country')))}</span></button>';
    final kept = saved.contains(f.key);
    return '<div class="srch"><div class="t">${iconHtml(Icons.search.codePoint, 18, color: 'var(--ac)')}<span>${esc(s.t('route_search_title'))}</span>'
        '${f.isActive ? '<button type="button" class="lnk tap" ${tapAttr('route-clear')}>${esc(s.t('route_clear'))}</button>' : ''}</div>'
        '<div class="ends">${end('from', 'route_from', f.from, f.fromCity)}'
        '<button type="button" class="swap tap" aria-label="${esc(s.t('route_swap'))}" ${tapAttr('swap')}>${iconHtml(Icons.swap_horiz.codePoint, 24)}</button>'
        '${end('to', 'route_to', f.to, f.toCity)}</div>'
        '${f.isActive ? '<button type="button" class="lnk tap" ${tapAttr('route-save')}>${iconHtml((kept ? Icons.star : Icons.star_border).codePoint, 18)}'
            '${esc(s.t(kept ? 'route_saved' : 'route_save'))}</button>' : ''}'
        '${saved.isEmpty ? '' : '<div class="mine">${esc(s.t('route_my_routes'))}</div><div class="chips">${[
            for (final k in saved)
              '<span class="chip${k == f.key ? ' on' : ''}"><button type="button" class="tap" ${tapAttr('route-pick', k)}>${esc(savedRouteLabel(k, lang))}</button>'
                  '<button type="button" class="tap" ${tapAttr('route-drop', k)}>${iconHtml(Icons.clear.codePoint, 18)}</button></span>',
          ].join()}</div>'}</div>';
  }

  String _message(IconData icon, double size, {String? title, required String text, String? button, String action = ''}) =>
      '<div class="msg">${iconHtml(icon.codePoint, size, color: 'var(--soft)')}${title == null ? '' : '<h2>${esc(title)}</h2>'}'
      '<p>${esc(text)}</p>${button == null ? '' : '<button type="button" class="out tap" ${tapAttr(action)}>${esc(button)}</button>'}</div>';

  List<PageBlock> _listBlocks(AppStrings s, String lang) {
    switch (_s.phase) {
      case BrowserLoadsPhase.loading:
        return const [PageBlock('wait', '<div class="wait"><i></i></div>')];
      case BrowserLoadsPhase.error:
        return [
          PageBlock('msg', _message(Icons.error_outline, 44, text: s.t('home_error_loading'), button: s.t('home_retry'), action: 'retry'))
        ];
      case BrowserLoadsPhase.noResults:
        return [PageBlock('msg', _message(Icons.search_off, 40, text: s.t('route_no_results'), button: s.t('cat_reset'), action: 'reset'))];
      case BrowserLoadsPhase.empty:
        return [
          PageBlock('msg', _message(Icons.local_shipping_outlined, 48, title: s.t('home_empty_title'), text: s.t('home_empty_body')))
        ];
      case BrowserLoadsPhase.list:
        break;
    }
    final now = DateTime.now();
    final liked = ref.watch(cargoFavoriteIdsProvider);
    final look = LoadCardLook(
      calendar: Icons.calendar_today_outlined.codePoint,
      truck: Icons.local_shipping_outlined.codePoint,
      chevron: Icons.chevron_right.codePoint,
      heart: Icons.favorite.codePoint,
      heartEmpty: Icons.favorite_border.codePoint,
      share: Icons.ios_share.codePoint,
      premiumIcon: browserAssetUrl(MarketPromoKind.premium.asset),
      vipIcon: browserAssetUrl(MarketPromoKind.vip.asset),
      likeLabel: s.t('fav_cargo_title'),
      shareLabel: s.t('row_share'),
    );
    final blocks = <PageBlock>[const PageBlock('gap', '<div class="gap"></div>')];
    for (final cell in _s.rows.expand((r) => r).take(_limit)) {
      final c = _s.loads[cell.index];
      final t = _texts(c, s, lang);
      final poster = ref.watch(publicProfileProvider(c.ownerId)).valueOrNull;
      blocks.add(PageBlock(
          'load-${c.id}',
          loadCardHtml(
            LoadCardData(
              id: c.id,
              route: t.route,
              weight: t.weight,
              type: t.type,
              typeIcon: t.icon,
              date: t.date,
              price: t.price,
              currency: c.currency,
              avatar: _avatar(poster?.avatarUrl, posterInitials((poster?.fullName ?? '').trim()), (CargoListRow.sideSize - 7) / 2),
              premium: c.isPremiumAt(now),
              vip: cell.vip || c.isVipAt(now),
              liked: liked.contains(c.id),
            ),
            look,
          )));
    }
    if (_s.more || _cards > _limit) {
      blocks.add(const PageBlock('wait', '<div class="wait" data-more><i></i></div>'));
    }
    return blocks;
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final lang = ref.watch(currentLocaleProvider).languageCode;
    final groupage = ref.watch(cargoCategoryFilterProvider).groupage;
    if (_s.phase == BrowserLoadsPhase.list) {
      SchedulerBinding.instance.addPostFrameCallback((_) => StartupMeter.mark('cards'));
    }
    return Scaffold(
      body: ValueListenableBuilder<String?>(
        valueListenable: SiteLogos.homeLogo,
        builder: (context, homeLogo, _) => LayoutBuilder(
          builder: (context, box) => BrowserPageView(
            key: const ValueKey('browser-loads'),
            css: _css,
            vars: _vars(context, box.maxHeight),
            day: AppColors.isDay,
            guardHeight: FloatingNavScope.of(context),
            onTap: _tap,
            onNearEnd: _more,
            onScrolling: (on) => WheelSignals.scrolling.value = on,
            blocks: [
              PageBlock('hero', _heroHtml(s, homeLogo)),
              PageBlock('types', _typesHtml(s)),
              PageBlock('search', _searchHtml(s, lang)),
              PageBlock(
                  'section',
                  '<div class="sect"><button type="button" class="on">${esc(s.t('et_section_loads'))}</button>'
                      '<button type="button" class="tap" ${tapAttr('section-carriers')}>${esc(s.t('et_section_carriers'))}</button></div>'),
              if (groupage)
                PageBlock(
                    'enroute',
                    '<div class="enr tap" role="button" ${tapAttr('enroute')}>${iconHtml(Icons.alt_route.codePoint, 24, color: 'var(--ac)')}'
                        '<div><b>${esc(s.t('enroute_title'))}</b><small>${esc(s.t('enroute_sub'))}</small></div>'
                        '${iconHtml(Icons.chevron_right.codePoint, 24, color: 'var(--soft)')}</div>'),
              PageBlock(
                  'head',
                  '<div class="head"><h1>${esc(s.t('home_open_loads'))}</h1>'
                      '${_s.anyFilter ? '<button type="button" class="lnk tap" ${tapAttr('reset')}>${esc(s.t('cat_reset'))}</button>' : ''}'
                      '${_s.results == null ? '' : '<small>${esc(_s.results)}</small>'}</div>'),
              ..._listBlocks(s, lang),
            ],
          ),
        ),
      ),
    );
  }
}
