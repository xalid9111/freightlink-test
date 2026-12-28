import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/cities.dart';
import '../../../../core/constants/countries.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/localization/locale_controller.dart';
import '../../../../core/perf/scroll_perf.dart';
import '../../../../core/presence/online_users.dart';
import '../../../../core/router/guest_access.dart';
import '../../../../core/router/safe_navigation.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/image_decode.dart';
import '../../../../core/widgets/framed_image.dart';
import '../../../../core/utils/light_image.dart';
import '../../../../repositories/profile_repository.dart';
import '../../../cargo/presentation/browser_loads/browser_detail_html.dart';
import '../../../cargo/presentation/browser_loads/browser_loads_html.dart';
import '../../../cargo/presentation/browser_loads/browser_parts.dart';
import '../../../cargo/presentation/browser_loads/browser_view_stub.dart'
    if (dart.library.js_interop) '../../../cargo/presentation/browser_loads/browser_view_web.dart';
import '../../../chat/presentation/widgets/location_message.dart';
import '../../domain/market_models.dart';
import '../market_card.dart' show kMarketPreviewWidth, kVipGold;
import '../market_detail_screen.dart' show marketDetailSpecs;
import '../market_narrow_layout.dart';
import '../market_promo.dart';
import '../market_providers.dart';
import 'browser_ad_html.dart';
import 'browser_market_html.dart' show photoHtml;

/// A TIR Bazarı ad's page on the phone with the browser's own scrolling (owner,
/// 27.12.2026 — the admins' trial, the same switch as Yüklər): between the same
/// top line and bottom buttons, the look, data and actions of
/// MarketDetailScreen's own list, which stays the page for everybody else.
class BrowserAdPage extends ConsumerStatefulWidget {
  final MarketListing l;
  final bool isOwner, signedIn;
  final String place;
  final int views;
  final void Function(int at) onPhoto;
  final VoidCallback onReport;
  const BrowserAdPage({
    super.key,
    required this.l,
    required this.isOwner,
    required this.signedIn,
    required this.place,
    required this.views,
    required this.onPhoto,
    required this.onReport,
  });

  @override
  ConsumerState<BrowserAdPage> createState() => _BrowserAdPageState();
}

class _BrowserAdPageState extends ConsumerState<BrowserAdPage> {
  static final _css = browserPageCss(asset: browserAssetUrl) + browserDetailCss(asset: browserAssetUrl) + adPageCss;

  bool _open = false; // the whole description

  void _tap(String action, String value) {
    final s = ref.read(stringsProvider);
    final l = widget.l;
    switch (action) {
      case 'photo':
        if (l.photos.isNotEmpty) widget.onPhoto(int.parse(value));
      case 'copy-no':
        Clipboard.setData(ClipboardData(text: '#${l.listingNo}'));
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('mk_no_copied'))));
      case 'desc':
        setState(() => _open = !_open);
      case 'seller':
        context.pushOnce('/user/${l.ownerId}');
      case 'promo':
        showPromoSheet(context, s, MarketPromoTarget(l), MarketPromoKind.values.byName(value));
      case 'map':
        showNavigationPicker(context, s, ChatLocation(url: 'https://maps.google.com/?q=${l.lat},${l.lng}', lat: l.lat, lng: l.lng));
      case 'report':
        widget.onReport();
      case 'open':
        context.pushOnce('/market/l/$value');
      case 'like':
        if (askSignIn(context)) return;
        ref.read(marketFavoriteIdsProvider.notifier).toggle(value).catchError((_) {});
      case 'all':
        ref.read(marketFilterProvider.notifier).state = MarketFilter(category: l.category, brand: l.brand);
        context.go('/market');
    }
  }

  String _gallery(MarketListing l) {
    final n = l.photos.length;
    String round(String cls, String action, IconData icon, [String value = '']) =>
        '<button type="button" class="rb1 $cls tap" ${tapAttr(action, value)}>${iconHtml(icon.codePoint, 24)}</button>';
    return galleryHtml(
      [
        if (!PerfFlags.noImages.value)
          for (final u in l.photos) GalleryPhoto(u, light: lightImageUrl(u, kMarketPreviewWidth, photo: true), original: true),
      ],
      icon: Icons.local_shipping_outlined.codePoint,
      over: '${l.vipActive() ? vipBadgeHtml(Icons.workspace_premium.codePoint, big: true) : ''}'
          '${n == 0 ? '' : '<div class="pill">${iconHtml(Icons.photo_outlined.codePoint, 16)}<span data-at>1</span>&nbsp;/ $n</div>'}'
          '${n > 1 ? round('lt', 'step', Icons.chevron_left, '-1') + round('rg', 'step', Icons.chevron_right, '1') : ''}'
          '${n == 0 ? '' : round('fs', 'photo-now', Icons.fullscreen)}',
    );
  }

  String _seller(AppStrings s, String ownerId) {
    final p = ref.watch(publicProfileProvider(ownerId)).valueOrNull;
    final online = ref.watch(isUserOnlineProvider(ownerId));
    final name = (p?.fullName ?? '').trim();
    final url = p?.avatarUrl;
    final f = ImageFraming.of(url);
    return adSellerHtml(
      avatar: avatarHtml(
        url: url,
        lightUrl: url == null ? null : avatarLightUrl(url, (19 * 6 * f.z).round().clamp(1, 1600)),
        initials: name.isEmpty ? '?' : name[0].toUpperCase(),
        radius: 19,
        ax: f.ax,
        ay: f.ay,
        z: f.z,
      ),
      online: online,
      name: name.isEmpty ? '—' : name,
      onlineLabel: online ? s.t('mk_online') : null,
      verifiedLabel: p?.isVerified == true ? s.t('mk_verified') : null,
      dot: Icons.circle.codePoint,
      verified: Icons.verified.codePoint,
      chevron: Icons.chevron_right.codePoint,
    );
  }

  String? _similar(AppStrings s, String lang, double dpr) {
    final items = ref.watch(marketSimilarProvider(widget.l.id)).valueOrNull ?? const <MarketListing>[];
    if (items.isEmpty) return null;
    final liked = ref.watch(marketFavoriteIdsProvider);
    final px = decodeWidthFor(const BoxConstraints.tightFor(width: 178, height: 178 / 1.45), dpr);
    String card(MarketListing l) {
      final place = [
        if ((l.city ?? '').trim().isNotEmpty) Cities.label(l.city!, lang),
        if ((l.country ?? '').trim().isNotEmpty) Countries.find(l.country)?.name(lang) ?? l.country!,
      ].join(', ');
      final cover = PerfFlags.noImages.value ? null : l.cover;
      return similarAdHtml(
        SimilarAdData(
          id: l.id,
          name: [l.brand, l.model].whereType<String>().join(' '),
          year: l.year?.toString(),
          price: marketPrice(l.price, l.currency),
          details: [if (l.mileageKm != null) marketKm(l.mileageKm), if (place.isNotEmpty) place].join(' · '),
          photo: photoHtml(cover, cover == null ? null : lightImageUrl(cover, px, photo: true)),
          liked: liked.contains(l.id),
          barter: l.barter,
          credit: l.credit,
          onOrder: l.onOrder,
          sold: l.status == MarketStatus.sold,
          premium: l.premiumActive(),
          vip: l.vipActive(),
        ),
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
    }

    return '<div class="smh"><h2>${esc(s.t('mk_similar'))}</h2><button type="button" class="tap" ${tapAttr('all')}>${esc(s.t('mk_see_all'))}'
        '${iconHtml(Icons.arrow_forward.codePoint, 18)}</button></div><div class="side">${items.map(card).join()}</div>';
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final lang = ref.watch(currentLocaleProvider).languageCode;
    final l = widget.l;
    final mq = MediaQuery.of(context);
    final (agoKey, agoN) = marketAgo(l.publishedAt ?? l.createdAt);
    final note = (l.adminNote ?? '').trim();
    final specs = marketDetailSpecs(s, l);
    final text = (l.description ?? '').trim();
    final onMap = l.lat != null && l.lng != null;
    final mapLabel = s.t('mk_show_on_map');
    final similar = _similar(s, lang, mq.devicePixelRatio);
    return BrowserPageView(
      key: const ValueKey('browser-ad'),
      cls: 'dtl adp',
      css: _css,
      vars: {
        ...browserColorVars(context),
        '--ptop': '4px',
        '--pb': '${24 + mq.padding.bottom}px',
        '--gold': cssColor(kVipGold),
        '--sq': cssColor(AppColors.textSoft, AppColors.isDay ? 0.10 : 0.14),
        '--so35': cssColor(AppColors.textSoft, 0.35),
        '--blue': cssColor(AppColors.blue),
        '--err': cssColor(AppColors.danger),
        '--pv': cssColor(AppColors.promoVip),
        '--ic0': cssColor(IconTheme.of(context).color ?? AppColors.text),
      },
      day: AppColors.isDay,
      guardHeight: 0,
      onNearEnd: () {},
      onScrolling: (_) {},
      onTap: _tap,
      blocks: [
        PageBlock('photos', cls: 'gw', _gallery(l)),
        PageBlock(
            'head',
            cls: 'hd1',
            adHeadHtml(
              banner: widget.isOwner && l.status != MarketStatus.active
                  ? '${s.t('mk_status_${l.status.name}')}${note.isEmpty ? '' : '\n${s.t('mk_rejected_note')}: $note'}'
                  : null,
              title: l.title,
              vip: l.vipActive(),
              vipIcon: Icons.workspace_premium.codePoint,
              price: marketPrice(l.price, l.currency),
              number: '${s.t('mk_ad_no')}: #${l.listingNo}',
              copy: Icons.copy.codePoint,
              meta: [
                (Icons.visibility_outlined.codePoint, s.t('mk_views', {'n': '${widget.views}'})),
                (Icons.calendar_today_outlined.codePoint, s.t(agoKey, {'n': '$agoN'})),
                (Icons.location_on_outlined.codePoint, widget.place),
              ],
            )),
        if (specs.isNotEmpty) PageBlock('specs', adSpecsHtml([for (final (_, icon, label, value) in specs) (icon.codePoint, label, value)])),
        PageBlock('seller', _seller(s, l.ownerId)),
        if (widget.signedIn && l.status == MarketStatus.active)
          PageBlock(
              'promo',
              cls: 'pro',
              adPromoHtml(
                hint: widget.isOwner ? null : s.t('mk_promo_friend_hint'),
                title: s.t('mk_promo_title'),
                cards: [
                  for (final k in MarketPromoKind.values)
                    (
                      k.name,
                      s.t('mk_promo_${k.name}'),
                      browserAssetUrl(k.asset),
                      switch (marketPromoFrom(ref.watch(MarketPromoTarget(l).plans(k)).valueOrNull ?? const [])) {
                        final from? => s.t('mk_promo_from', {'price': promoFromPrice(from)}),
                        null => null,
                      },
                      s.t('mk_promo_soon'),
                    ),
                ],
              )),
        if (text.isNotEmpty)
          PageBlock(
              'text',
              cls: 'dsc',
              adTextHtml(
                  title: s.t('mk_s_description'), text: text, open: _open, icon: (_open ? Icons.expand_less : Icons.expand_more).codePoint)),
        PageBlock(
            'place',
            cls: 'plc',
            adPlaceHtml(
              title: s.t('mk_location'),
              place: widget.place,
              note: s.t(l.locationExact ? 'mk_location_exact' : 'mk_location_city_only'),
              pin: Icons.location_on.codePoint,
              button: onMap ? signButtonHtml('fbt', 'map', Icons.map_outlined.codePoint, mapLabel) : null,
              stacked: onMap && marketLocationStacked(innerWidth: mq.size.width - 32 - 30, buttonWidth: marketButtonWidth(context, mapLabel)),
            )),
        if (!widget.isOwner)
          PageBlock('report', cls: 'rep', signButtonHtml('tb', 'report', Icons.flag_outlined.codePoint, s.t('report_button'), color: 'var(--soft)')),
        if (similar != null) PageBlock('similar', cls: 'sim', similar),
      ],
    );
  }
}
