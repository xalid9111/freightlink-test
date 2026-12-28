import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/constants/cities.dart';
import '../../../../core/constants/countries.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/localization/locale_controller.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/light_image.dart';
import '../../../../core/widgets/map_tiles.dart';
import '../../../../services/geo_service.dart';
import '../../../../models/offer_model.dart';
import '../../../../repositories/offer_repository.dart';
import '../widgets/cargo_route_map.dart';
import 'browser_detail_html.dart';
import 'browser_load_html.dart';
import 'browser_load_state.dart';
import 'browser_loads_html.dart';
import 'browser_parts.dart';
import 'browser_view_stub.dart' if (dart.library.js_interop) 'browser_view_web.dart';

/// A load's page on the phone with the browser's own scrolling (owner,
/// 27.12.2026 — the admins' trial, the same switch as Yüklər): between the
/// same top line and bottom panel, the look, values and actions of
/// CargoDetailScreen's own list, which stays the page for everybody else.
class BrowserLoadPage extends ConsumerWidget {
  final BrowserLoadState state;
  const BrowserLoadPage({super.key, required this.state});

  static final _css = browserPageCss(asset: browserAssetUrl) + browserDetailCss(asset: browserAssetUrl) + loadPageCss;
  static const _mapHeight = 210.0;

  String _gallery(AppStrings s) {
    final p = state.pictures;
    // "{i} / {n}" of the language, with the number the browser keeps.
    final count = esc(s.t('detail_gallery_count', {'i': '\u0001', 'n': '${p.length}'})).replaceFirst('\u0001', '<span data-at>1</span>');
    return galleryHtml(
      [for (final u in p) GalleryPhoto(u, light: lightImageUrl(u, 1200))],
      icon: Icons.broken_image_outlined.codePoint,
      over: '${p.length > 1 ? '<div class="cnt">$count</div>' : ''}'
          '<button type="button" class="fs tap" ${tapAttr('photo-now')}>${iconHtml(Icons.fullscreen.codePoint, 24)}</button>',
    );
  }

  /// The still map the classic card draws: the same place, size, road and pins.
  static String stillMap(LatLng a, LatLng b, RouteInfo? route, double width) {
    final same = (a.latitude - b.latitude).abs() < 1e-6 && (a.longitude - b.longitude).abs() < 1e-6;
    var camera = MapCamera(crs: const Epsg3857(), center: a, zoom: 6, rotation: 0, nonRotatedSize: math.Point(width, _mapHeight));
    if (!same) camera = CameraFit.bounds(bounds: LatLngBounds(a, b), padding: const EdgeInsets.all(48)).fit(camera);
    final origin = camera.pixelOrigin;
    final z = camera.zoom.round().clamp(0, 19);
    final size = 256 * camera.getZoomScale(camera.zoom, z.toDouble());
    final count = 1 << z;
    String url(String template, int x, int y) => template
        .replaceFirst('{s}', const ['a', 'b', 'c', 'd'][(x + y) % 4])
        .replaceFirst('{z}', '$z')
        .replaceFirst('{x}', '${x % count}')
        .replaceFirst('{y}', '$y');
    final first = MapTiles.useBackup.value ? MapTiles.backup : MapTiles.osm;
    final tiles = [
      for (var y = math.max(0, (origin.y / size).floor()); y < count && y * size < origin.y + _mapHeight; y++)
        for (var x = (origin.x / size).floor(); x * size < origin.x + width; x++)
          MapTileBox(url(first, x, y), url(MapTiles.backup, x, y), x * size - origin.x, y * size - origin.y, size),
    ];
    (double, double) at(LatLng p) {
      final o = camera.getOffsetFromOrigin(p);
      return (o.dx, o.dy);
    }

    // A long road has thousands of points: those within a pixel say nothing.
    final line = <(double, double)>[];
    final points = route?.points ?? [a, b];
    for (final (i, p) in points.indexed) {
      final to = at(p);
      if (line.isNotEmpty && i < points.length - 1 && (to.$1 - line.last.$1).abs() + (to.$2 - line.last.$2).abs() < 1) continue;
      line.add(to);
    }
    return stillMapHtml(
      tiles: tiles,
      line: line,
      a: at(a),
      b: at(b),
      logo: browserAssetUrl('packages/flutter_map/lib/assets/flutter_map_logo.png'),
      info: Icons.info_outlined.codePoint,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final lang = ref.watch(currentLocaleProvider).languageCode;
    final cargo = state.cargo;
    final width = MediaQuery.sizeOf(context).width - 32;

    final endsAsync = ref.watch(cargoEndpointsProvider(cargoEndpointsKey(cargo)));
    final ends = endsAsync.valueOrNull;
    final a = ends?.pickup, b = ends?.destination;
    final known = a != null && b != null;
    final route = known
        ? ref.watch(routeInfoProvider((aLat: a.latitude, aLng: a.longitude, bLat: b.latitude, bLng: b.longitude))).valueOrNull
        : null;
    final offers = state.offers == null ? null : ref.watch(offersForCargoProvider(cargo.id));

    String end(String country, String city, bool right) {
      final c = Countries.find(country);
      return routeEndHtml(flag: c?.flag, country: (c?.name(lang) ?? country).toUpperCase(), city: Cities.label(city, lang), end: right);
    }

    final blocks = <PageBlock>[
      if (state.onAddPicture != null)
        PageBlock('add', cls: 'add1w', signButtonHtml('ob add1', 'add-picture', Icons.add_photo_alternate_outlined.codePoint, s.t('cargo_pic_add'), iconColor: 'var(--ac)')),
      if (state.pictures.isNotEmpty) PageBlock('photos', _gallery(s)),
      if (state.onClearPicture != null)
        PageBlock('clear', cls: 'clr',
            signButtonHtml('tb', 'clear-picture', Icons.hide_image_outlined.codePoint, s.t('cargo_pic_admin_remove'), color: 'var(--err)')),
      PageBlock(
          'route',
          cls: state.pictures.isEmpty ? 'first' : '',
          routeCardHtml(
            from: end(cargo.pickupCountry, cargo.pickupCity, false),
            to: end(cargo.destinationCountry, cargo.destinationCity, true),
            km: cargo.distanceKm == null ? null : '${cargo.distanceKm!.toStringAsFixed(0)} km',
            arrow: Icons.arrow_forward.codePoint,
            price: cargo.offeredPrice.toStringAsFixed(0),
            currency: cargo.currency,
            priceLabel: s.t('detail_offered_price'),
          )),
      PageBlock('info', '<div class="cd">${infoRowsHtml(state.info)}</div>'),
      if (state.terms case final terms?) PageBlock('terms', '<div class="cd"><h3>${esc(s.t('cargo_terms_title'))}</h3>${infoRowsHtml(terms)}</div>'),
      if ((cargo.description ?? '').trim().isNotEmpty)
        PageBlock('notes', '<div class="cd"><h3>${esc(s.t('detail_description_label'))}</h3><p class="nt">${esc(cargo.description!.trim())}</p></div>'),
      PageBlock(
          'map',
          mapCardHtml(
            title: s.t('map_title'),
            km: route == null ? null : '≈ ${routeKm(route.distanceKm)} km',
            map: known
                ? stillMap(a, b, route, width)
                : endsAsync.isLoading
                    ? '<div class="mp off"><div class="wait"><i></i></div></div>'
                    : '<div class="mp off">${esc(s.t('map_unavailable'))}</div>',
            road: route == null
                ? null
                : route.isRoad
                    ? '${s.t('map_road_distance')}: ${routeKm(route.distanceKm)} km'
                        '${route.durationMin != null ? ' · ${routeDuration(route.durationMin!, s)}' : ''}'
                    : '${s.t('map_straight_distance')}: ${routeKm(route.distanceKm)} km',
            note: ends != null && (!ends.pickupExact || !ends.destinationExact) ? s.t('map_approx_note') : null,
            button: signButtonHtml('tb', 'map', (state.isOwner ? Icons.edit_location_alt_outlined : Icons.fullscreen).codePoint,
                s.t(state.isOwner ? 'map_edit_points' : 'map_open_full'),
                size: 18, on: known),
          )),
      if (_nav(s) case final nav when nav.isNotEmpty) PageBlock('nav', cls: 'nav', nav),
      if (state.onReport != null) PageBlock('report', cls: 'rep', signButtonHtml('tb', 'report', Icons.flag_outlined.codePoint, s.t('report_button'), color: 'var(--soft)')),
      if (offers != null) PageBlock('offers', cls: 'ow', _offers(s, offers)),
    ];

    return BrowserPageView(
      key: const ValueKey('browser-load'),
      cls: 'dtl ldp',
      css: _css,
      vars: {
        ...browserColorVars(context),
        '--ptop': '16px',
        '--pb': '${32 + MediaQuery.paddingOf(context).bottom}px',
        '--tile': cssColor(AppColors.tileBg),
        '--route': cssColor(AppColors.route),
        '--err': cssColor(AppColors.danger),
        '--error': cssColor(Theme.of(context).colorScheme.error),
      },
      day: AppColors.isDay,
      guardHeight: 0,
      onNearEnd: () {},
      onScrolling: (_) {},
      onTap: (action, value) {
        switch (action) {
          case 'photo':
            state.onPhoto(int.parse(value));
          case 'add-picture':
            state.onAddPicture?.call();
          case 'clear-picture':
            state.onClearPicture?.call();
          case 'report':
            state.onReport?.call();
          case 'nav':
            value == 'a'
                ? state.onNavigate(cargo.pickupLatitude!, cargo.pickupLongitude!, cargo.pickupCity)
                : state.onNavigate(cargo.destinationLatitude!, cargo.destinationLongitude!, cargo.destinationCity);
          case 'map':
            if (!known) return;
            Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => RouteMapScreen(cargo: cargo, strings: s, canEdit: state.isOwner, start: a, end: b),
            ));
          case 'offer-chat':
            state.offers?.onMessage(value);
          case 'offer-yes' || 'offer-no':
            for (final o in offers?.valueOrNull ?? const <OfferModel>[]) {
              if (o.id == value) state.offers?.onRespond(o, action == 'offer-yes' ? 'accepted' : 'rejected');
            }
        }
      },
      blocks: blocks,
    );
  }

  /// "Naviqasiyaya başla — …" (_NavigationButtons), only for exact points.
  String _nav(AppStrings s) {
    final c = state.cargo;
    String button(String v, String city) =>
        signButtonHtml('ob', 'nav', Icons.navigation_outlined.codePoint, '${s.t('detail_start_navigation')} — $city', value: v);
    return [
      if (c.pickupLatitude != null && c.pickupLongitude != null) button('a', c.pickupCity),
      if (c.destinationLatitude != null && c.destinationLongitude != null) button('b', c.destinationCity),
    ].join();
  }

  String _offers(AppStrings s, AsyncValue<List<OfferModel>> offers) {
    final o = state.offers!;
    final list = offers.isLoading && !offers.hasValue
        ? '<div class="wait"><i></i></div>'
        : offers.hasError && !offers.hasValue
            ? ''
            : (offers.value ?? const []).isEmpty
                ? esc(s.t('detail_no_offers_yet'))
                : [
                    for (final x in offers.value!)
                      offerRowHtml(
                        id: x.id,
                        carrierId: x.carrierId,
                        price: '${x.offeredPrice.toStringAsFixed(0)} ${x.currency}',
                        status: s.t('offer_status_${x.status}'),
                        message: x.message,
                        pending: x.status == 'pending',
                        busy: o.busy.contains(x.id),
                        openingChat: o.openingChat,
                        chat: Icons.chat_bubble_outline.codePoint,
                        yes: Icons.check_circle_outline.codePoint,
                        no: Icons.cancel_outlined.codePoint,
                        chatLabel: s.t('detail_message_carrier'),
                        yesLabel: s.t('detail_accept_offer'),
                        noLabel: s.t('detail_reject_offer'),
                      ),
                  ].join();
    return '<div class="cd ofs"><h4>${esc(s.t('detail_offers_received_title'))}</h4>'
        '${o.error == null ? '' : '<div class="err">${esc(o.error)}</div>'}$list</div>';
  }
}
