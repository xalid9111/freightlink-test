import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/localization/app_strings.dart';
import '../../core/localization/locale_controller.dart';
import '../../core/perf/scroll_perf.dart';
import '../../core/router/guest_access.dart';
import '../../core/router/safe_navigation.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/light_image.dart' show avatarLightUrl, lightImageUrl, storageLightUrl;
import '../../core/widgets/framed_image.dart' show ImageFraming;
import '../../models/service_models.dart';
import '../../repositories/profile_page_repository.dart' show CatalogItem;
import '../../repositories/profile_repository.dart';
import '../ads/presentation/profile_catalog.dart' show CatalogViewer, addCatalogPhoto;
import '../ads/presentation/public_profile_screen.dart' show profileCoverGround;
import '../auth/presentation/browser_profile/browser_profile_html.dart' show profileCoverHtml, profilePageCss, profilePillHtml;
import '../auth/presentation/providers/auth_providers.dart';
import '../cargo/presentation/browser_loads/browser_detail_html.dart';
import '../cargo/presentation/browser_loads/browser_loads_html.dart';
import '../cargo/presentation/browser_loads/browser_parts.dart';
import '../cargo/presentation/browser_loads/browser_view_stub.dart'
    if (dart.library.js_interop) '../cargo/presentation/browser_loads/browser_view_web.dart';
import '../cargo/presentation/providers/cargo_media_providers.dart';
import '../cargo/presentation/widgets/cargo_card.dart' show cargoCompactTexts;
import '../chat/presentation/widgets/call_options.dart';
import '../covers/profile_covers.dart';
import '../favorites/browser_lists/browser_lists_html.dart';
import '../favorites/favorites.dart';
import '../market/domain/market_models.dart';
import '../market/presentation/browser_market/browser_ad_html.dart' show adPageCss, adPromoHtml;
import '../market/presentation/market_lists_screens.dart' show marketStatusColor;
import '../market/presentation/market_promo.dart';
import '../promo/place_promo.dart';
import '../reports/report_user.dart';
import '../chat/data/user_blocks.dart';
import '../services/presentation/service_detail_screen.dart';
import '../services/presentation/service_search_logic.dart' show hasRealCoords;
import '../services/presentation/service_widgets.dart';
import '../services/presentation/services_providers.dart';
import '../tirpark/domain/tir_park.dart';
import '../tirpark/presentation/tir_park_detail_screen.dart';
import '../tirpark/presentation/tir_park_widgets.dart' show tirParkAmenityColor, tirParkAmenityIcon;
import 'pages_html.dart';
import 'user_page_data.dart';

int _px(BuildContext context, double width, [double zoom = 1]) => (width * MediaQuery.devicePixelRatioOf(context) * zoom).round().clamp(1, 2400);

Map<String, String> _vars(BuildContext context, {required double top, required double bottom}) {
  final scale = MediaQuery.textScalerOf(context).scale(100);
  return {
    ...browserColorVars(context),
    '--pt0': '${top}px',
    '--ptop': '${top}px',
    '--pb': '${bottom}px',
    '--dn': scale > 100.5 ? '1' : scale < 99.5 ? '-1' : '0',
    '--bl': cssColor(AppColors.blue),
    '--blue': cssColor(AppColors.blue),
    '--so14': cssColor(AppColors.textSoft, 0.14),
    '--so35': cssColor(AppColors.textSoft, 0.35),
    '--tx12': cssColor(AppColors.text, 0.12),
    '--tx38': cssColor(AppColors.text, 0.38),
  };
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

String _framed(BuildContext context, String? url, double width) {
  if ((url ?? '').isEmpty) return '';
  final f = ImageFraming.of(url);
  return fillPhotoHtml(url, storageLightUrl(url!, _px(context, width, f.z)), ax: f.ax, ay: f.ay, z: f.z);
}

/// The app's own picture, shown only without a [photo] (or when it failed).
String _orAsset(String photo, String asset) =>
    '$photo<img class="dfl" src="${esc(browserAssetUrl(asset))}"${photo.isEmpty ? '' : ' loading="lazy"'} alt="">';

// ---------------------------------------------------------------- Elanlarım

/// "Mənim elanlarım" on the phone with the browser's own scrolling (owner,
/// 28.12.2026 — the admins' trial, the same switch as Yüklər). The look, data
/// and actions of MyMarketListingsScreen; its top line stays the classic one.
class BrowserMyAds extends StatelessWidget {
  static final _css = browserPageCss(asset: browserAssetUrl) + browserListsCss + listPagesCss;
  final AppStrings strings;
  final AsyncValue<List<MarketListing>> ads;
  final VoidCallback onNew;
  final Future<void> Function() onRefresh;
  const BrowserMyAds({super.key, required this.strings, required this.ads, required this.onNew, required this.onRefresh});

  PageBlock _ad(BuildContext context, MarketListing l) {
    final s = strings, color = marketStatusColor(l.status);
    final cover = PerfFlags.noImages.value ? null : l.cover;
    return PageBlock(
      'a-${l.id}',
      cls: 'g',
      myAdHtml(
        id: l.id,
        photo: fillPhotoHtml(cover, cover == null ? null : lightImageUrl(cover, _px(context, 92), photo: true), lazy: true),
        title: l.title.isEmpty ? s.t('mk_untitled') : l.title,
        price: marketPrice(l.price, l.currency),
        status: s.t('mk_state_${l.status.name}'),
        statusColor: cssColor(color),
        statusGround: cssColor(color, 0.14),
        vip: l.vipActive(),
        views: '${l.views}',
        edit: l.status == MarketStatus.sold ? null : s.t('mk_edit'),
        icons: (
          truck: Icons.local_shipping_outlined.codePoint,
          crown: Icons.workspace_premium.codePoint,
          eye: Icons.visibility_outlined.codePoint,
          pencil: Icons.edit_outlined.codePoint,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => BrowserPageView(
        key: const ValueKey('browser-my-ads'),
        cls: MediaQuery.textScalerOf(context).scale(100) > 100.5 ? 'lst big mya' : 'lst mya',
        css: _css,
        vars: {
          ..._vars(context, top: ads.valueOrNull?.isNotEmpty == true ? 12 : 0, bottom: 90),
          '--fb': '${16 + MediaQuery.paddingOf(context).bottom}px',
        },
        day: AppColors.isDay,
        guardHeight: 0,
        onNearEnd: () {},
        onScrolling: (_) {},
        onRefresh: onRefresh,
        onTap: (action, id) {
          if (action == 'new') onNew();
          if (action == 'open') context.pushOnce('/market/l/$id');
          if (action == 'edit') context.pushOnce('/market/edit/$id');
        },
        floating: newAdButtonHtml(Icons.add.codePoint, strings.t('mk_new_ad')),
        blocks: ads.when(
          loading: () => const [PageBlock('wait', cls: 'mid', listWaitHtml)],
          error: (_, __) => [PageBlock('say', '<div class="ert">${esc(strings.t('home_error_loading'))}</div>')],
          data: (list) => list.isEmpty
              ? [PageBlock('say', cls: 'emp', listSayHtml(strings.t('mk_my_empty')))]
              : [for (final l in list) _ad(context, l)],
        ),
      );
}

// ---------------------------------------------------------- a person's page

/// Another person's (or one's own) page, the same way; what the rows do comes
/// from PublicProfileScreen.
class BrowserUserPage extends ConsumerStatefulWidget {
  final UserPageData data;
  const BrowserUserPage({super.key, required this.data});

  @override
  ConsumerState<BrowserUserPage> createState() => _BrowserUserPageState();
}

class _BrowserUserPageState extends ConsumerState<BrowserUserPage> {
  static final _css = browserPageCss(asset: browserAssetUrl) + browserListsCss + profilePageCss + listPagesCss;

  /// The heart just tapped, until the server answers (LikeHeart).
  bool? _shown;
  bool _busy = false;

  Future<void> _like() async {
    if (_busy) return;
    if (askSignIn(context)) return;
    final d = widget.data;
    final now = _shown ?? isFavorite(ref, FavKind.user, d.userId);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _shown = !now;
    });
    try {
      await ref.read(favoritesRepositoryProvider).set(FavKind.user, d.userId, !now);
      ref.invalidate(userFavoritesProvider);
      await ref.read(userFavoritesProvider.future);
    } catch (_) {
      if (mounted) messenger.showSnackBar(SnackBar(content: Text(d.s.t('fav_failed'))));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _shown = null;
        });
      }
    }
  }

  void _likeLoad(String id) {
    if (askSignIn(context)) return;
    ref.read(cargoFavoriteIdsProvider.notifier).toggle(id).catchError((_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.data.s.t('fav_cargo_failed'))));
    });
  }

  void _tap(String action, String value, double aspect) {
    final d = widget.data;
    switch (action) {
      case 'back':
        d.onBack();
      case 'share':
        d.onShare();
      case 'like-user':
        unawaited(_like());
      case 'cover':
        d.onCover(aspect);
      case 'message':
        d.onMessage();
      case 'call':
        showCallOptions(context, d.s, d.phone!);
      case 'catalog':
        context.pushOnce('/user/${d.userId}/catalog');
      case 'edit-info':
        d.onEditInfo();
      case 'service':
        context.pushOnce('/service/$value');
      case 'add-photo':
        unawaited(addCatalogPhoto(context, ref, d.s));
      case 'photo':
        Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => CatalogViewer(userId: d.userId, initialIndex: int.parse(value)),
        ));
      case 'open':
        context.pushOnce('/load/$value');
      case 'owner':
        context.pushOnce('/user/${d.userId}');
      case 'like':
        _likeLoad(value);
      case 'report':
        reportUser(context: context, strings: d.s, userId: d.userId);
      case 'block':
        confirmAndSetUserBlock(
            context: context, ref: ref, s: d.s, userId: d.userId, block: !d.blocked, name: d.profile.fullName);
    }
  }

  UserRowHtml _row(String action, IconData icon, Color color, String title, String? sub, {String value = '', bool busy = false}) => UserRowHtml(
        action: action,
        value: value,
        icon: icon.codePoint,
        color: cssColor(color),
        ground: cssColor(color, 0.12),
        title: title,
        subtitle: sub,
        busy: busy,
      );

  String _rows(List<UserRowHtml> rows) => userRowsHtml(rows, Icons.chevron_right.codePoint);

  String _message(UserPageData d) =>
      _rows([_row('message', Icons.chat_bubble_outline, AppColors.online, d.s.t('detail_message_button'), d.s.t('pf_message_sub'), busy: d.opening)]);

  String _end(UserPageData d) => _rows([
        _row('report', Icons.flag_outlined, AppColors.textSoft, d.s.t('report_button'), d.s.t('rpt_sub')),
        _row('block', d.blocked ? Icons.lock_open_outlined : Icons.block, d.blocked ? AppColors.online : AppColors.danger,
            d.s.t(d.blocked ? 'ub_unblock' : 'ub_block'), d.s.t(d.blocked ? 'ub_unblock_sub' : 'ub_block_sub')),
      ]);

  String _card(UserPageData d, double width) {
    final s = d.s, p = d.profile;
    final name = p.fullName.isEmpty ? '—' : p.fullName;
    if (d.emptyForMe) {
      return userCardHtml(cover: '<i class="pgr"></i>', avatar: _avatar(null, p.initials, 44), name: name);
    }
    final url = (d.details?.coverUrl ?? '').isEmpty ? null : d.details!.coverUrl;
    final f = ImageFraming.of(url);
    return userCardHtml(
      cover: profileCoverHtml(
          url: url, light: url == null ? null : storageLightUrl(url, _px(context, width, f.z)), ax: f.ax, ay: f.ay, z: f.z),
      change: d.isMe ? coverChangeHtml(Icons.image_outlined.codePoint, s.t('cover_change')) : null,
      avatar: _avatar(p.avatarUrl, p.initials, 44),
      tick: p.isVerified ? iconHtml(Icons.verified.codePoint, 26) : null,
      name: name,
      lines: [
        if (d.role != null) (text: d.role!, icon: null, dot: false),
        if (d.age != null) (text: s.t('job_age', {'n': '${d.age}'}), icon: null, dot: d.role != null),
        if (d.country != null) (text: d.country!, icon: Icons.location_on_outlined.codePoint, dot: d.role != null),
      ],
      badges: presenceHtml(d.online, s.t(d.online ? 'presence_online' : 'presence_offline')) +
          (p.isEarlyMember
              ? profilePillHtml(Icons.star_rounded.codePoint, s.t('badge_early_member'), 'var(--ac)', cssColor(AppColors.accent, 0.14))
              : ''),
    );
  }

  String _catalog(UserPageData d, double width) {
    final s = d.s;
    final shown = d.catalog.take(d.isMe ? 5 : 6).toList();
    final px = _px(context, (width - 32 - 16) / 3);
    String photo(CatalogItem c) => fillPhotoHtml(c.imageUrl, storageLightUrl(c.imageUrl, px), lazy: true);
    return userSectionHtml(
      s.t('profile_catalog'),
      '${d.isMe && d.catalog.isEmpty ? '<p class="hnt b10">${esc(s.t('catalog_empty_me'))}</p>' : ''}'
      '${catalogHtml(
        photos: shown.map(photo).toList(),
        add: d.isMe ? (icon: Icons.add_a_photo_outlined.codePoint, label: s.t('catalog_add')) : null,
        broken: Icons.broken_image_outlined.codePoint,
      )}',
      trailing: d.catalog.isEmpty ? '' : '<button type="button" class="tap" ${tapAttr('catalog')}>${esc(s.t('catalog_see_all'))} ›</button>',
    );
  }

  String _info(UserPageData d) {
    final s = d.s, i = d.details;
    return userSectionHtml(
        s.t('profile_info'),
        [
          if ((i?.about ?? '').isNotEmpty) '<p class="abt">${esc(i!.about)}</p>',
          if ((i?.workHours ?? '').isNotEmpty) userInfoHtml(Icons.schedule_outlined.codePoint, i!.workHours!),
          if ((i?.address ?? '').isNotEmpty) userInfoHtml(Icons.place_outlined.codePoint, i!.address!),
          if (d.phone != null) userInfoHtml(Icons.call_outlined.codePoint, d.phone!),
          if (d.email != null) userInfoHtml(Icons.mail_outline.codePoint, d.email!),
          if (d.isMe && (i?.isEmpty ?? true)) '<p class="hnt">${esc(s.t('profile_info_empty_me'))}</p>',
        ].join());
  }

  String _loads(UserPageData d) {
    final s = d.s;
    final liked = ref.watch(cargoFavoriteIdsProvider);
    final owner = d.profile;
    return userSectionHtml(
      s.t('profile_open_loads'),
      d.loads.when(
        loading: () => listWaitHtml,
        error: (_, __) => '<p>${esc(s.t('home_error_loading'))}</p>',
        data: (list) => list.isEmpty
            ? '<p class="sft">${esc(s.t('profile_no_open_loads'))}</p>'
            : '<div class="ulo lst">${[
                for (final c in list)
                  if (cargoCompactTexts(c, d.lang) case final t)
                    favoriteLoadHtml(
                      id: c.id,
                      route: t.route,
                      meta: t.meta,
                      price: t.price,
                      currency: c.currency,
                      liked: liked.contains(c.id),
                      likeLabel: s.t('fav_cargo_title'),
                      icons: (
                        heart: Icons.favorite.codePoint,
                        empty: Icons.favorite_border.codePoint,
                        tick: Icons.verified.codePoint,
                        chevron: Icons.chevron_right.codePoint,
                      ),
                      owner: owner.fullName.isEmpty ? null : (name: owner.fullName, verified: owner.isVerified),
                    ),
              ].join()}</div>',
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final d = widget.data, s = d.s;
        final width = box.maxWidth - 34; // the page's 16 + the card's line, twice
        final ground = profileCoverGround();
        final liked = _shown ?? isFavorite(ref, FavKind.user, d.userId);
        final back = (icon: Icons.arrow_back.codePoint, label: MaterialLocalizations.of(context).backButtonTooltip);
        return BrowserPageView(
          key: ValueKey(d.emptyForMe ? 'browser-user-empty' : 'browser-user'),
          cls: 'prf usr',
          css: _css,
          vars: {
            ..._vars(context, top: 0, bottom: d.emptyForMe ? 40 : 64),
            '--cv': 'linear-gradient(${(90 + math.atan2(120, width) * 180 / math.pi).toStringAsFixed(2)}deg,${ground.map(cssColor).join(',')})',
          },
          day: AppColors.isDay,
          guardHeight: 0,
          onNearEnd: () {},
          onScrolling: (_) {},
          onRefresh: d.emptyForMe ? null : d.onRefresh,
          onTap: (a, v) => _tap(a, v, width / 120),
          blocks: [
            PageBlock(
                'top',
                cls: 'm0',
                userTopHtml(
                  title: s.t('profile_title'),
                  back: back,
                  heart: d.isMe || d.emptyForMe
                      ? null
                      : (on: liked, icon: (liked ? Icons.favorite : Icons.favorite_border).codePoint, label: s.t(liked ? 'fav_remove' : 'fav_add')),
                  share: d.emptyForMe ? null : (icon: Icons.share_outlined.codePoint, label: s.t('profile_share')),
                )),
            PageBlock('card', cls: 'm0', _card(d, width)),
            if (d.emptyForMe) ...[
              PageBlock('rows', cls: 'm14', _message(d)),
              PageBlock('end', cls: 'm14', _end(d)),
            ] else ...[
              PageBlock(
                  'rows',
                  cls: 'm14',
                  _rows([
                    if (!d.isMe)
                      _row('message', Icons.chat_bubble_outline, AppColors.online, s.t('detail_message_button'), s.t('pf_message_sub'), busy: d.opening),
                    if (!d.isMe && d.phone != null) _row('call', Icons.call_outlined, AppColors.online, s.t('chat_call'), d.phone),
                    _row('catalog', Icons.storefront_outlined, AppColors.accent, s.t('profile_catalog'),
                        s.t('pf_catalog_sub', {'n': '${d.catalog.length}'})),
                    if (d.isMe) _row('edit-info', Icons.edit_note, AppColors.blue, s.t('profile_edit_info'), s.t('pf_edit_info_sub')),
                    _row('share', Icons.share_outlined, AppColors.text, s.t('profile_share'), s.t('pf_share_sub')),
                  ])),
              if (d.catalog.isNotEmpty || d.isMe) PageBlock('catalog', cls: 'm14', _catalog(d, width)),
              if (!(d.details?.isEmpty ?? true) || d.isMe || d.phone != null || d.email != null)
                PageBlock('info', cls: d.catalog.isNotEmpty || d.isMe ? '' : 'm14', _info(d)),
              if (d.services.isNotEmpty)
                PageBlock(
                    'services',
                    _rows([
                      for (final v in d.services)
                        _row('service', Icons.home_repair_service_outlined, AppColors.accent, v.name, s.t('profile_services'), value: v.id),
                    ])),
              PageBlock('loads', _loads(d)),
              if (!d.isMe && d.signedIn) PageBlock('end', cls: 'm26', _end(d)),
            ],
          ],
        );
      });
}

// --------------------------------------------- a service / shop / park page

const _stars = (full: Icons.star_rounded, half: Icons.star_half_rounded, empty: Icons.star_outline_rounded);
final _starIcons = (full: _stars.full.codePoint, half: _stars.half.codePoint, empty: _stars.empty.codePoint);

final _placeCss = browserPageCss(asset: browserAssetUrl) + browserDetailCss(asset: browserAssetUrl) + adPageCss + placePagesCss;

Widget _placeView(
  BuildContext context, {
  required Key key,
  String cls = '',
  required double top,
  required List<PageBlock> blocks,
  required void Function(String, String) onTap,
  Future<void> Function()? onRefresh,
}) =>
    BrowserPageView(
      key: key,
      cls: 'dtl adp plp$cls',
      css: _placeCss,
      vars: {
        ..._vars(context, top: top, bottom: 40),
        '--ubg': cssColor(AppColors.urgentBg),
        '--ufg': cssColor(AppColors.urgentFg),
        '--ic0': cssColor(IconTheme.of(context).color ?? AppColors.text),
      },
      day: AppColors.isDay,
      guardHeight: 0,
      onNearEnd: () {},
      onScrolling: (_) {},
      onRefresh: onRefresh,
      onTap: onTap,
      blocks: blocks,
    );

/// "Önə çıxar" of a service / park (PlacePromoSection).
String _promo(WidgetRef ref, AppStrings s, PlaceTarget target, String id, {required bool open, String? closedKey}) {
  final promo = watchPlacePromos(ref, target, [id])[id];
  final String body;
  if (!open) {
    body = '<h4 class="tcl">${esc(s.t('mk_promo_title'))}</h4><p class="cls">${esc(s.t(closedKey ?? 'pp_not_open_${target.wire}'))}</p>';
  } else {
    final to = PlacePromoTarget(target, id, promo);
    final running = promo != null && promo.isVip
        ? '<div class="ppr">${promo.isPremium ? '<img src="${esc(browserAssetUrl(MarketPromoKind.premium.asset))}" alt="">' : ''}'
            '<img src="${esc(browserAssetUrl(MarketPromoKind.vip.asset))}" alt=""><span>${esc(placePromoUntil(s, promo))}</span></div>'
        : promo?.bumpLeft != null
            ? '<p class="ppl">${esc(s.t('pp_bump_left', {'n': '${promo!.bumpLeft}'}))}</p>'
            : '';
    body = adPromoHtml(
          hint: null,
          title: s.t('mk_promo_title'),
          cards: [
            for (final k in MarketPromoKind.values)
              (
                k.name,
                s.t('mk_promo_${k.name}'),
                browserAssetUrl(k.asset),
                switch (marketPromoFrom(ref.watch(to.plans(k)).valueOrNull ?? const [])) {
                  final from? => s.t('mk_promo_from', {'price': promoFromPrice(from)}),
                  null => null,
                },
                s.t('mk_promo_soon'),
              ),
          ],
        ) +
        running;
  }
  return '<div class="pps">$body<div class="ppi">${iconHtml(Icons.info_outline.codePoint, 16)}'
      '<span>${esc(s.t(target == PlaceTarget.service ? 'pp_area_service' : 'pp_area_tirpark'))}</span></div></div>';
}

void _openPromo(BuildContext context, WidgetRef ref, AppStrings s, PlaceTarget target, String id, String kind) =>
    showPromoSheet(context, s, PlacePromoTarget(target, id, ref.read(placePromoStateProvider(placePromoKey(target, [id]))).valueOrNull?[id]), MarketPromoKind.values.byName(kind));

class BrowserServicePage extends ConsumerStatefulWidget {
  final ServiceProvider p;
  final bool isOwner, write;
  final List<ServiceCategory> categories;
  final Future<void> Function() onRefresh;
  const BrowserServicePage(
      {super.key, required this.p, required this.isOwner, required this.write, required this.categories, required this.onRefresh});

  @override
  ConsumerState<BrowserServicePage> createState() => _BrowserServicePageState();
}

class _BrowserServicePageState extends ConsumerState<BrowserServicePage> {
  bool _opening = false, _busy = false, _claimed = false, _wrote = false;

  AppStrings get s => ref.read(stringsProvider);
  ServiceProvider get p => widget.p;

  ServiceReview? get _mine {
    final me = ref.read(currentUserIdProvider);
    return (ref.read(serviceReviewsProvider(p.id)).valueOrNull ?? const <ServiceReview>[]).where((r) => r.userId == me).lastOrNull;
  }

  Future<void> _switch() async {
    if (_busy) return;
    setState(() => _busy = true);
    await setServiceActive(context, ref, p, s, !p.isActive);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _claim() async {
    if (await claimService(context, ref, p, s) && mounted) setState(() => _claimed = true);
  }

  void _tap(String action, String value) {
    switch (action) {
      case 'cover':
        changeServiceCover(context, ref, p, s, ref.read(placeMediaProvider((CoverSection.service, p.id))).valueOrNull?.cover);
      case 'photo':
        launchUrl(Uri.parse(p.photos[int.parse(value)]), mode: LaunchMode.externalApplication);
      case 'user':
        context.pushOnce('/user/${p.ownerId}');
      case 'call':
        if (!askSignIn(context)) showCallOptions(context, s, (p.phone ?? '').trim());
      case 'message':
        serviceMessageOptions(context, ref, p, s,
            canChat: p.ownerId != null && !widget.isOwner && p.ownerId != ref.read(currentUserIdProvider), onOpening: (v) {
          if (mounted) setState(() => _opening = v);
        });
      case 'route':
        openServiceRoute(context, p, s);
      case 'active':
        unawaited(_switch());
      case 'edit':
        context.pushOnce('/service-edit/${p.id}');
      case 'promo':
        _openPromo(context, ref, s, PlaceTarget.service, p.id, value);
      case 'signin':
        askSignIn(context);
      case 'whatsapp':
        launchUrl(Uri.parse('https://wa.me/${p.whatsapp!.replaceAll(RegExp(r'[^0-9]'), '')}'), mode: LaunchMode.externalApplication);
      case 'write':
        writeServiceReview(context, ref, p, s, _mine);
      case 'claim':
        unawaited(_claim());
      case 'report':
        reportService(context, ref, p, s);
    }
  }

  String _head(AppStrings s) {
    final media = ref.watch(placeMediaProvider((CoverSection.service, p.id))).valueOrNull ?? const PlaceMedia();
    final shop = p.categories.contains('spare_parts');
    return placeHeadHtml(
      cover: _orAsset(_framed(context, media.cover, MediaQuery.sizeOf(context).width - 32), defaultServiceCover(shop: shop)),
      logo: _orAsset(_framed(context, media.logo, 384 / MediaQuery.devicePixelRatioOf(context)), defaultServiceLogo(shop: shop)),
      corner: widget.isOwner ? coverChangeHtml(Icons.image_outlined.codePoint, s.t('cover_change')) : '',
      name: p.name,
      subtitle: '${p.isVerified ? iconHtml(Icons.verified.codePoint, 18, color: 'var(--bl)') : '<span class="unv">${esc(s.t('svc_unverified'))}</span>'}'
          '${p.isPro ? '<span class="pro1">${iconHtml(Icons.workspace_premium.codePoint, 14)}PRO</span>' : ''}'
          '<span>${esc(s.t(p.isShop ? 'svc_shop' : (p.isCenter ? 'svc_kind_center' : 'svc_kind_individual')))}</span>'
          '${p.isMobile ? '<span class="acc">· ${esc(s.t('svc_mobile_service'))}</span>' : ''}',
    );
  }

  String _contact(AppStrings s) {
    final phone = (p.phone ?? '').trim(), owner = p.ownerId;
    final hidden = !isSignedOut() && phone.isEmpty && owner != null && (ref.watch(phoneHiddenProvider(owner)).valueOrNull ?? false);
    return contactBarHtml(
      [
        if (!hidden) (action: 'call', icon: Icons.call.codePoint, label: s.t('svc_call'), primary: true, on: phone.isNotEmpty || isSignedOut()),
        (action: 'message', icon: Icons.chat_bubble_outline.codePoint, label: s.t('svc_message'), primary: false, on: !_opening),
        (action: 'route', icon: Icons.directions.codePoint, label: s.t('svc_route'), primary: false, on: hasRealCoords(p.lat, p.lng)),
      ],
      note: hidden ? (icon: Icons.phone_disabled_outlined.codePoint, text: s.t('phone_hidden_note')) : null,
    );
  }

  String _infoRows(AppStrings s) {
    final at = [p.address, p.city, p.country].where((e) => (e ?? '').trim().isNotEmpty).join(', ');
    final phone = p.phone ?? '', wa = p.whatsapp ?? '';
    return [
      if ((p.specialty ?? '').isNotEmpty) placeInfoHtml(Icons.workspace_premium_outlined.codePoint, s.t('svc_specialty'), p.specialty!),
      if ((p.description ?? '').isNotEmpty) placeInfoHtml(Icons.notes.codePoint, s.t('svc_description'), p.description!),
      placeInfoHtml(Icons.schedule.codePoint, s.t('svc_hours'),
          p.is24h ? s.t('svc_24h') : ((p.workingHours ?? '').isEmpty ? '—' : p.workingHours!)),
      if (p.isMobile && p.serviceRadiusKm != null) placeInfoHtml(Icons.radar.codePoint, s.t('svc_radius'), '${p.serviceRadiusKm} km'),
      placeInfoHtml(Icons.place_outlined.codePoint, s.t('svc_location'), at.isEmpty ? '—' : at),
      // A visitor sees no number: one sign-in button instead (0107).
      if (isSignedOut()) ...[
        if (phone.isNotEmpty || wa.isNotEmpty) '<div class="gst">${_guest(s)}</div>',
      ] else ...[
        if (phone.isNotEmpty) placeInfoHtml(Icons.phone_outlined.codePoint, s.t('svc_phone'), phone),
        if (wa.isNotEmpty) placeInfoHtml(Icons.chat.codePoint, 'WhatsApp', wa, action: 'whatsapp'),
      ],
    ].join();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final lang = ref.watch(currentLocaleProvider).languageCode;
    final me = ref.watch(currentUserIdProvider);
    final reviews = ref.watch(serviceReviewsProvider(p.id));
    final list = reviews.valueOrNull ?? const <ServiceReview>[];
    final owner = widget.isOwner;
    if (widget.write && !_wrote && !owner && reviews.hasValue) {
      _wrote = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) writeServiceReview(context, ref, p, s, _mine);
      });
    }
    final bad = p.status == 'rejected' || p.status == 'suspended';
    final chips = [
      for (final id in p.categories)
        for (final c in widget.categories.where((c) => c.id == id))
          '<span class="chx"><span>${iconHtml(serviceCategoryIcon(c.icon).codePoint, 16, color: 'var(--ac)')}${esc(c.name(lang))}</span></span>',
    ];
    final wide = MediaQuery.sizeOf(context).width - 32;
    final one = p.photos.length == 1;
    final hasMine = list.any((r) => r.userId == me);
    String day(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
    return _placeView(
      context,
      key: const ValueKey('browser-service'),
      top: 8,
      onTap: _tap,
      onRefresh: widget.onRefresh,
      blocks: [
        PageBlock('head', _head(s)),
        if (p.isPro)
          PageBlock('pro', cls: 't10', '<div class="prb">${iconHtml(Icons.workspace_premium.codePoint, 22)}<span>${esc(s.t('svc_pro_banner'))}</span></div>'),
        if (p.photos.isNotEmpty)
          PageBlock(
              'photos',
              cls: 't14',
              photoStripHtml([
                for (final (i, u) in p.photos.indexed)
                  photoTileHtml('photo', i, fillPhotoHtml(u, storageLightUrl(u, _px(context, one ? wide : 260)), lazy: i > 1),
                      broken: Icons.broken_image_outlined.codePoint),
              ], size: one ? 'one' : '')),
        if (p.ownerId != null) PageBlock('user', cls: 't10', signButtonHtml('ob', 'user', Icons.storefront_outlined.codePoint, s.t('svc_open_profile'))),
        if (owner && p.status != 'approved')
          PageBlock(
              'status',
              cls: 't12',
              '<div class="stn${bad ? ' bad1' : ''}">${iconHtml((bad ? Icons.block : Icons.hourglass_top).codePoint, 18)}'
                  '<span>${esc([s.t('svc_status_${p.status}'), if ((p.adminNote ?? '').isNotEmpty) p.adminNote!].join('\n'))}</span></div>'),
        PageBlock(
            'rating',
            cls: 't12',
            '<div class="rtr">${starsHtml(p.ratingAvg, 18, _starIcons)}<span>'
                '${esc(p.ratingCount == 0 ? s.t('svc_no_reviews') : '${p.ratingAvg.toStringAsFixed(1)} · ${s.t('svc_reviews_n', {'n': '${p.ratingCount}'})}')}'
                '</span><s></s>${iconHtml(Icons.circle.codePoint, 9, color: p.isActive ? 'var(--on)' : 'var(--soft)')}'
                '<span>${esc(s.t(p.isActive ? 'svc_active' : 'svc_inactive'))}</span></div>'),
        PageBlock('contact', cls: 't14', _contact(s)),
        if (owner) ...[
          PageBlock(
              'tools',
              cls: 't12',
              '<div class="own1"><button type="button" class="sw1${p.isActive ? ' on' : ''}" role="switch" aria-checked="${p.isActive}"${_busy ? ' disabled' : ' ${tapAttr('active')}'}>'
                  '<span>${esc(s.t('svc_available_now'))}</span><i></i></button>${signButtonHtml('fbt', 'edit', Icons.edit.codePoint, s.t('svc_edit'), size: 16)}</div>'),
          PageBlock(
              'promo',
              cls: 't10',
              _promo(ref, s, PlaceTarget.service, p.id,
                  open: p.status == 'approved' && p.isActive && hasRealCoords(p.lat, p.lng),
                  closedKey: p.status == 'approved' && p.isActive && !hasRealCoords(p.lat, p.lng) ? 'pp_no_area' : null)),
        ],
        if (p.categories.isNotEmpty) PageBlock('kinds', cls: 't18', '<div class="chs">${chips.join()}</div>'),
        PageBlock('info', cls: p.categories.isEmpty ? 't18' : 't12', _infoRows(s)),
        PageBlock(
            'reviews',
            cls: 't32',
            '<div class="rvt${owner ? ' nob' : ''}"><b>${esc(s.t('svc_reviews').toUpperCase())}</b>'
                '${owner ? '' : signButtonHtml('tb', 'write', (hasMine ? Icons.edit : Icons.rate_review_outlined).codePoint, s.t(hasMine ? 'svc_edit_review' : 'svc_write_review'))}</div>'
                '${reviews.isLoading && list.isEmpty ? listWaitHtml : list.isEmpty ? '<p class="non">${esc(s.t('svc_no_reviews_yet'))}</p>' : [
                    for (final r in list)
                      serviceReviewHtml(
                        stars: starsHtml(r.rating.toDouble(), 14, _starIcons),
                        date: day(r.createdAt.toLocal()),
                        mine: r.userId == me ? s.t('svc_your_review') : null,
                        comment: r.comment,
                      ),
                  ].join()}'),
        if (!owner && p.isUnclaimed)
          PageBlock(
              'claim',
              cls: 't16 clm',
              signButtonHtml('ob', 'claim', Icons.how_to_reg_outlined.codePoint, s.t(_claimed ? 'svc_claim_sent_short' : 'svc_claim_button'), on: !_claimed)),
        if (!owner)
          PageBlock(
              'report',
              cls: p.isUnclaimed ? 't6' : 't16',
              signButtonHtml('tb', 'report', Icons.flag_outlined.codePoint, s.t('report_button'), color: 'var(--soft)')),
      ],
    );
  }
}

String _guest(AppStrings s) => signButtonHtml('fbt fwd', 'signin', Icons.login.codePoint, s.t('guest_contact_sign_in'));

/// A TIR park's page; its pictures and comments are changed by
/// TirParkDetailScreen's own functions.
class BrowserParkPage extends ConsumerWidget {
  final AppStrings strings;
  final TirPark park;
  final LatLng? here;
  final bool canEdit, busy, manager, isAdmin;
  final String? me;
  final AsyncValue<List<TirParkReview>> reviews;
  final VoidCallback onWrite, onAddPhoto;
  final ValueChanged<int> onPhotoMenu;
  final ValueChanged<TirParkReview> onDelete;
  const BrowserParkPage({
    super.key,
    required this.strings,
    required this.park,
    required this.here,
    required this.canEdit,
    required this.busy,
    required this.manager,
    required this.isAdmin,
    required this.me,
    required this.reviews,
    required this.onWrite,
    required this.onAddPhoto,
    required this.onPhotoMenu,
    required this.onDelete,
  });

  void _tap(BuildContext context, WidgetRef ref, String action, String value) {
    final s = strings;
    switch (action) {
      case 'cover':
        changeParkCover(context, ref, park, s, ref.read(placeMediaProvider((CoverSection.park, park.id))).valueOrNull?.cover);
      case 'logo':
        changeParkLogo(context, ref, park, s);
      case 'view':
        showParkPhotos(context, park.photoUrls, int.parse(value));
      case 'photo-menu':
        onPhotoMenu(int.parse(value));
      case 'photo-add':
        onAddPhoto();
      case 'signin':
        askSignIn(context);
      case 'call':
        launchUrl(Uri(scheme: 'tel', path: park.phone!.replaceAll(' ', '')));
      case 'route':
        openParkRoute(context, park, s);
      case 'promo':
        _openPromo(context, ref, s, PlaceTarget.tirpark, park.id, value);
      case 'write':
        onWrite();
      case 'review-delete':
        final r = (reviews.valueOrNull ?? const <TirParkReview>[]).where((r) => r.id == value).firstOrNull;
        if (r != null) onDelete(r);
      case 'report':
        reportPark(context, s, parkId: park.id, name: park.name);
    }
  }

  String _head(BuildContext context, WidgetRef ref) {
    final s = strings, urls = park.photoUrls;
    final media = ref.watch(placeMediaProvider((CoverSection.park, park.id))).valueOrNull ?? const PlaceMedia();
    final where = [
      if ((park.city ?? '').isNotEmpty) park.city!,
      if (here != null) distanceLabel(distanceKm(here!.latitude, here!.longitude, park.lat, park.lng)),
    ].join(' · ');
    return placeHeadHtml(
      cover: _orAsset(_framed(context, media.cover, MediaQuery.sizeOf(context).width - 32), 'assets/images/tirpark/banner.jpg'),
      logo: '${_framed(context, media.logo, 384 / MediaQuery.devicePixelRatioOf(context))}<b class="pk">${iconHtml(Icons.local_parking.codePoint, 52)}</b>',
      corner: manager
          ? coverChangeHtml(Icons.image_outlined.codePoint, s.t('cover_change'))
          : urls.isEmpty
              ? ''
              : '<button type="button" class="cnt tap" ${tapAttr('view', '0')}>${iconHtml(Icons.image_outlined.codePoint, 18)}<span>1/${urls.length}</span></button>',
      editLogo: manager ? (icon: Icons.photo_camera.codePoint, label: s.t('cover_change')) : null,
      name: park.name,
      subtitle: '${iconHtml(Icons.place_outlined.codePoint, 18)}<span>${where.isEmpty ? '&#8203;' : esc(where)}</span>'
          '${park.ratingCount > 0 ? '${iconHtml(Icons.star_rounded.codePoint, 18, color: cssColor(AppColors.promoPremium))}<span class="txx">${park.ratingAvg.toStringAsFixed(1)}</span>' : ''}',
    );
  }

  String _photos(BuildContext context) {
    final s = strings, urls = park.photoUrls;
    String tile(int i, double w) => photoTileHtml(canEdit ? (busy ? 'busy' : 'photo-menu') : 'view', i, fillPhotoHtml(urls[i], storageLightUrl(urls[i], _px(context, w)), lazy: i > 4));
    return '<p class="pht">${esc(s.t('tp_photos_title'))}<span>  ·  ${urls.length}/$kTirParkMaxPhotos</span></p>'
        '${!canEdit ? photoStripHtml([for (var i = 0; i < urls.length; i++) tile(i, 104)], size: 'p104') : '${photoStripHtml([
              for (var i = 0; i < urls.length; i++) tile(i, 64),
              if (urls.length < kTirParkMaxPhotos)
                '<div class="add1${busy ? '' : ' tap'}" role="button" ${busy ? '' : tapAttr('photo-add')}>${busy ? '<i class="spin"></i>' : iconHtml(Icons.add_a_photo_outlined.codePoint, 24, color: 'var(--ac)')}</div>',
            ], size: 'p64')}<p class="phh">${esc(s.t('tp_photos_hint'))}</p>'}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = strings;
    final list = reviews.valueOrNull ?? const <TirParkReview>[];
    final mine = list.any((r) => r.userId == me);
    final gold = cssColor(AppColors.promoPremium);
    return _placeView(
      context,
      key: const ValueKey('browser-park'),
      cls: ' prk',
      top: 12,
      onTap: (a, v) => _tap(context, ref, a, v),
      blocks: [
        PageBlock('head', _head(context, ref)),
        if (park.photoUrls.isNotEmpty || canEdit) PageBlock('photos', cls: 't14', _photos(context)),
        if (park.isPending)
          PageBlock('pending', cls: park.photoUrls.isNotEmpty || canEdit ? 't6' : 't20', '<p class="lh" style="color:${cssColor(AppColors.promoVip)}">${esc(s.t('tp_pending'))}</p>'),
        if (park.amenities.isNotEmpty)
          PageBlock(
              'amenities',
              cls: _after(park.photoUrls.isNotEmpty || canEdit || park.isPending),
              '<div class="chs">${[
                for (final a in park.amenities)
                  if (tirParkAmenityColor(a) case final c)
                    '<span class="amp" style="color:${cssColor(c)};background:${cssColor(c, 0.12)};box-shadow:inset 0 0 0 1px ${cssColor(c, 0.35)}">'
                        '${iconHtml(tirParkAmenityIcon(a).codePoint, 15)}<span>${esc(s.t('tp_am_$a'))}</span></span>',
              ].join()}</div>'),
        if ((park.note ?? '').isNotEmpty)
          PageBlock('note', cls: _after(park.photoUrls.isNotEmpty || canEdit || park.isPending || park.amenities.isNotEmpty), '<p class="nte">${esc(park.note)}</p>'),
        if ((park.phone ?? '').isNotEmpty)
          PageBlock(
              'phone',
              cls: _after(_above),
              // A visitor sees no number (0107).
              isSignedOut()
                  ? _guest(s)
                  : signCardHtml(
                      icon: Icons.phone.codePoint,
                      color: 'var(--on)',
                      ground: 'var(--on14)',
                      text: park.phone!,
                      big: true,
                      button: signButtonHtml('ob acb', 'call', Icons.call_outlined.codePoint, s.t('svc_call'), color: 'var(--ac)'),
                    )),
        PageBlock(
            'way',
            cls: _after(_above || (park.phone ?? '').isNotEmpty),
            signCardHtml(
              icon: Icons.route.codePoint,
              color: cssColor(AppColors.route),
              ground: cssColor(AppColors.routeSoft),
              text: watchParkRoute(ref, park, s),
              button: signButtonHtml('fbt', 'route', Icons.near_me.codePoint, s.t('svc_route')),
            )),
        if (manager) PageBlock('promo', cls: 't16', _promo(ref, s, PlaceTarget.tirpark, park.id, open: park.isApproved)),
        PageBlock(
            'reviews',
            cls: 't20',
            '<div class="prt${park.isApproved ? '' : ' nob'}"><h3>${esc(s.t('tp_reviews_n', {'n': '${list.length}'}))}</h3>'
                '${park.isApproved ? signButtonHtml('ob acb', 'write', Icons.edit_outlined.codePoint, s.t(mine ? 'tp_review_edit' : 'tp_write'), color: 'var(--ac)') : ''}</div>'
                '<div class="rls">${reviews.isLoading && !reviews.hasValue ? listWaitHtml : list.isEmpty ? '<p class="sft lh">${esc(s.t(park.isApproved ? 'tp_reviews_none' : 'tp_reviews_after_approval'))}</p>' : [
                    for (final r in list)
                      if ((r.name ?? '').trim() case final name)
                        parkReviewHtml(
                          id: r.id,
                          avatar: _avatar(r.avatarUrl, name.isEmpty ? '—' : name.characters.first.toUpperCase(), 18),
                          name: name.isEmpty ? '—' : name,
                          stars: starsHtml(r.rating.toDouble(), 16, _starIcons, color: gold),
                          comment: r.comment,
                          date: r.createdAt?.toLocal().toString().substring(0, 10),
                          delete: r.userId == me || isAdmin ? (icon: Icons.delete_outline.codePoint, label: s.t('tp_delete')) : null,
                        ),
                  ].join()}</div>'),
        if (!(me != null && (park.managerId == me || park.createdBy == me)))
          PageBlock('report', cls: 't6', signButtonHtml('tb', 'report', Icons.flag_outlined.codePoint, s.t('report_button'), color: 'var(--soft)')),
      ],
    );
  }

  bool get _above =>
      park.photoUrls.isNotEmpty || canEdit || park.isPending || park.amenities.isNotEmpty || (park.note ?? '').isNotEmpty;

  /// The classic page keeps 14 under the header also with no pictures.
  static String _after(bool something) => something ? 't12' : 't26';
}
