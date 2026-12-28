import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/widgets/phone_hidden_note.dart';
import '../../../core/autofix/autofix.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/localization/locale_controller.dart';
import '../../../core/config/supabase_config.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/cities.dart';
import '../../../core/constants/countries.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../../core/presence/online_users.dart';
import '../../../repositories/profile_repository.dart';
import '../../chat/presentation/widgets/call_options.dart';
import '../../../models/cargo_model.dart';
import '../../../models/offer_model.dart';
import '../../../repositories/credits_repository.dart';
import '../../../repositories/offer_repository.dart';
import '../../../repositories/shipment_repository.dart';
import '../../../services/navigation_service.dart';
import '../../auth/data/activities_repository.dart';
import '../../auth/domain/activities.dart';
import '../../auth/presentation/providers/auth_providers.dart';
import '../../carrier/presentation/providers/carrier_providers.dart';
import '../../chat/presentation/providers/chat_providers.dart';
import 'providers/cargo_media_providers.dart';
import 'providers/cargo_providers.dart';
import '../domain/truck_types.dart';
import '../../../core/utils/phone_utils.dart';
import 'widgets/cargo_picture.dart';
import 'widgets/cargo_picture_field.dart';
import '../domain/cargo_pictures.dart';
import '../data/cargo_media_repository.dart';
import 'widgets/cargo_route_map.dart';
import 'browser_loads/browser_load_page.dart' deferred as browser;
import 'browser_loads/browser_load_state.dart';
import 'browser_loads/browser_loads_switch.dart';
import 'browser_loads/browser_part.dart';
import '../../../core/layout/desktop_layout.dart';
import '../../../core/router/safe_navigation.dart';
import '../../../core/router/guest_access.dart';
import '../../../core/widgets/guest_sign_in.dart';
import '../../../core/utils/light_image.dart';
import 'providers/cargo_feed_pager.dart';

/// The browser-scrolled load page's part, read ahead from the Yüklər page.
void warmBrowserLoadPage() => BrowserPart.warm('load', browser.loadLibrary);

class CargoDetailScreen extends ConsumerWidget {
  final String cargoId;
  const CargoDetailScreen({super.key, required this.cargoId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(stringsProvider);
    final cargoAsync = ref.watch(cargoDetailProvider(cargoId));

    return Scaffold(
      appBar: AppBar(title: Text(strings.t('detail_title')), actions: [
        // "Seçilmiş yüklər" (0058).
        CargoFavoriteHeart(cargoId: cargoId, size: 24),
        const SizedBox(width: 8),
      ]),
      body: cargoAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(strings.t('detail_not_found'))),
        data: (cargo) => _DetailBody(cargo: cargo),
      ),
      // Contact panel at the bottom like a TIR Bazarı ad (owner's picture,
      // 20.12.2026): Zəng et · Mesaj yaz · Təklif et — on the phone, for a
      // load that is not one's own; the computer keeps its page as before.
      // One's own load: the management buttons there instead (owner's
      // choice, 20.12.2026: "Redaktə et və digər idarə düymələri").
      bottomNavigationBar: switch (cargoAsync) {
        AsyncData(value: final cargo) when !isDesktopLayout(context) =>
          ref.watch(currentUserProvider)?.id == cargo.ownerId
              ? CargoBottomPanel(key: const ValueKey('cargo-owner-bar'), child: _OwnerActions(cargo: cargo, strings: strings))
              : CargoContactBar(cargo: cargo, strings: strings),
        _ => null,
      },
    );
  }
}

class _RouteEnd extends StatelessWidget {
  final String value;
  final String city;
  final String localeCode;
  final bool alignEnd;
  const _RouteEnd({required this.value, required this.city, required this.localeCode, required this.alignEnd});

  @override
  Widget build(BuildContext context) {
    final c = Countries.find(value);
    final align = alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    return Column(
      crossAxisAlignment: align,
      children: [
        if (c != null) Text(c.flag, style: const TextStyle(fontSize: 26, height: 1)),
        const SizedBox(height: 4),
        // One line, shrunk to fit — a long name never breaks in the middle
        // ("AZƏRBAYCA / N", owner 23.10.2026).
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: alignEnd ? Alignment.centerRight : Alignment.centerLeft,
          child: Text(
            (c?.name(localeCode) ?? value).toUpperCase(),
            maxLines: 1,
            style: AppFonts.display(size: 24, color: AppColors.text, height: 1.05),
          ),
        ),
        Text(Cities.label(city, localeCode),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: alignEnd ? TextAlign.end : TextAlign.start,
            style: TextStyle(fontSize: 16, color: AppColors.textSoft)),
      ],
    );
  }
}

/// Price and currency, as on the load card.
class _PriceLine extends StatelessWidget {
  final CargoModel cargo;
  final AppStrings strings;
  const _PriceLine({required this.cargo, required this.strings});

  @override
  Widget build(BuildContext context) {
    // Price + currency keep most of the line; the label takes the rest
    // (two lines if needed) — with a big text size the price stays big.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Flexible(
          flex: 3,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(cargo.offeredPrice.toStringAsFixed(0), style: AppFonts.display(size: 36, color: AppColors.text, height: 1)),
                const SizedBox(width: 6),
                Text(cargo.currency, style: TextStyle(fontSize: 16, color: AppColors.textSoft)),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          flex: 2,
          child: Text(strings.t('detail_offered_price'),
              maxLines: 2,
              textAlign: TextAlign.end,
              style: TextStyle(fontSize: 14, color: AppColors.textSoft)),
        ),
      ],
    );
  }
}

/// Load pictures (0060): swipe through them; a tap opens them full
/// screen (zoomable). Pictures keep their shape (cover here, contain full
/// screen) — never stretched.
class _Gallery extends StatefulWidget {
  final List<String> pictures;
  final AppStrings strings;
  const _Gallery({required this.pictures, required this.strings});

  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  int _page = 0;

  void _full() {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black,
      builder: (_) => _FullScreenPictures(pictures: widget.pictures, initial: _page, strings: widget.strings),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.pictures;
    return ClipRRect(
      key: const ValueKey('detail-gallery'),
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: 4 / 3,
        child: Stack(fit: StackFit.expand, children: [
          PageView.builder(
            itemCount: p.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (_, i) => GestureDetector(
              onTap: _full,
              child: LightImage(
                  url: p[i],
                  px: 1200,
                  onError: (_, __, ___) => Container(
                        color: AppColors.tileBg,
                        alignment: Alignment.center,
                        child: Icon(Icons.broken_image_outlined, color: AppColors.textSoft, size: 36),
                      ),
                  builder: (_, s, headers, onError) =>
                      Image.network(s, headers: headers, fit: BoxFit.cover, cacheWidth: 1200, errorBuilder: onError)),
            ),
          ),
          if (p.length > 1)
            Positioned(
              right: 10,
              bottom: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(12)),
                child: Text(widget.strings.t('detail_gallery_count', {'i': '${_page + 1}', 'n': '${p.length}'}),
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500)),
              ),
            ),
          Positioned(
            right: 10,
            top: 10,
            child: Material(
              color: Colors.black.withValues(alpha: 0.45),
              shape: const CircleBorder(),
              child: IconButton(
                key: const ValueKey('detail-gallery-full'),
                onPressed: _full,
                icon: const Icon(Icons.fullscreen, color: Colors.white),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _FullScreenPictures extends StatefulWidget {
  final List<String> pictures;
  final int initial;
  final AppStrings strings;
  const _FullScreenPictures({required this.pictures, required this.initial, required this.strings});

  @override
  State<_FullScreenPictures> createState() => _FullScreenPicturesState();
}

class _FullScreenPicturesState extends State<_FullScreenPictures> {
  late final PageController _ctrl = PageController(initialPage: widget.initial);
  late int _page = widget.initial;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.pictures;
    return Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(children: [
        PageView.builder(
          controller: _ctrl,
          itemCount: p.length,
          onPageChanged: (i) => setState(() => _page = i),
          itemBuilder: (_, i) => InteractiveViewer(
            maxScale: 4,
            child: Center(
                child: LightImage(
                    url: p[i],
                    px: 1920,
                    onError: (_, __, ___) => const SizedBox.shrink(),
                    builder: (_, s, headers, onError) =>
                        Image.network(s, headers: headers, fit: BoxFit.contain, errorBuilder: onError))),
          ),
        ),
        SafeArea(
          child: Align(
            alignment: Alignment.topRight,
            child: IconButton(
              key: const ValueKey('detail-gallery-close'),
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close, color: Colors.white, size: 28),
            ),
          ),
        ),
        if (p.length > 1)
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(widget.strings.t('detail_gallery_count', {'i': '${_page + 1}', 'n': '${p.length}'}),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500)),
              ),
            ),
          ),
      ]),
    );
  }
}

class _DetailBody extends ConsumerWidget {
  final CargoModel cargo;
  const _DetailBody({required this.cargo});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(stringsProvider);
    final user = ref.watch(currentUserProvider);
    final isOwner = user != null && user.id == cargo.ownerId;
    final localeCode = ref.watch(currentLocaleProvider).languageCode;
    final dateFmt = DateFormat('d MMM yyyy', localeCode);

    final isAdmin = user?.role == AppConstants.roleAdmin;
    final pictures = cargo.pictures;
    final templateCat = cargoPictureCategory(truckType: cargo.truckType, groupage: cargo.groupage);
    final template = pictures.isNotEmpty || templateCat == null
        ? null
        : templateFor([
            for (final t in ref.watch(cargoTemplatesProvider(templateCat)).valueOrNull ?? const <CargoTemplate>[]) t.imageUrl
          ], cargo.id);
    final tons = cargo.weightKg / 1000;
    final weight = cargo.weightKg < 1000
        ? '${cargo.weightKg.toStringAsFixed(0)} kg'
        : '${tons == tons.roundToDouble() ? tons.toStringAsFixed(0) : tons.toStringAsFixed(1)} t (${cargo.weightKg.toStringAsFixed(0)} kg)';
    final kind = cargo.groupage
        ? strings.t('cargo_groupage_label')
        : ((cargo.cargoType ?? '').trim().isEmpty ? null : cargo.cargoType!.trim());

    final info = <(String, String)>[
      if (kind != null) (strings.t('detail_cargo_kind'), kind),
      (strings.t('detail_weight_label'), weight),
      if (cargo.volumeM3 != null) (strings.t('detail_volume_label'), '${cargo.volumeM3} m³'),
      if (cargo.palletCount != null) (strings.t('detail_pallets_label'), '${cargo.palletCount}'),
      if (cargo.truckType != null) (strings.t('detail_truck_type_label'), truckTypeLabel(strings, cargo.truckType!)),
      (strings.t('detail_pickup_date_label'), dateFmt.format(cargo.pickupDate)),
      if (cargo.deliveryDeadline != null)
        (strings.t('detail_delivery_deadline_label'), dateFmt.format(cargo.deliveryDeadline!)),
      (strings.t('detail_status_label'), _statusLabel(strings, cargo.status)),
    ];
    final termRows = <(String, String)>[
      for (final (key, amount) in cargo.paymentTerms)
        // Only the advance has an amount; the others are just ticked.
        (strings.t(key), amount == null ? '✓' : '${_amount(amount)} ${cargo.currency}'),
      if (cargo.freeWaitHours != null)
        (strings.t('cargo_wait_short'), strings.t('cargo_wait_hours', {'n': '${cargo.freeWaitHours}'})),
    ];

    // Owner, 27.12.2026: behind the admin's trial switch the page is scrolled
    // by the phone's own browser. Everybody else has the page below.
    if (!isDesktopLayout(context) && ref.watch(browserLoadsOnProvider)) {
      final shown = pictures.isNotEmpty ? pictures : [if (template != null) template];
      Widget page(BrowserOffers? offers) => BrowserPart(
            name: 'load',
            load: browser.loadLibrary,
            builder: (_) => browser.BrowserLoadPage(
              state: BrowserLoadState(
                cargo: cargo,
                isOwner: isOwner,
                pictures: shown,
                info: info,
                terms: cargo.hasTerms ? termRows : null,
                offers: offers,
                onPhoto: (i) => showDialog<void>(
                  context: context,
                  barrierColor: Colors.black,
                  builder: (_) => _FullScreenPictures(pictures: shown, initial: i, strings: strings),
                ),
                onClearPicture: isAdmin && pictures.isNotEmpty ? () => _clearPicture(context, ref, cargo, strings) : null,
                onAddPicture: isOwner && pictures.isEmpty ? () => _addPicture(context, ref, cargo, strings) : null,
                onNavigate: (lat, lng, label) =>
                    _NavigationButtons(cargo: cargo, strings: strings)._showAppPicker(context, ref, lat: lat, lng: lng, label: label),
                onReport: !isOwner && !isSignedOut() ? () => _ReportCargoButton(cargo: cargo, strings: strings)._open(context) : null,
              ),
            ),
          );
      return isOwner ? _OffersReceivedSection(cargo: cargo, strings: strings, page: page) : page(null);
    }

    // Blocks (owner, 23.10.2026): gallery → route → load → price / payment
    // → free waiting → notes → poster and contact. Phone: one column;
    // computer: gallery and load on the left, price and contact on the right.
    Widget gap() => const SizedBox(height: 16);
    final gallery = <Widget>[
      if (pictures.isNotEmpty) ...[
        _Gallery(pictures: pictures, strings: strings),
        if (isAdmin)
          Align(alignment: Alignment.centerRight, child: _AdminClearPicture(cargo: cargo, strings: strings)),
        gap(),
      ] else if (template != null) ...[
        // No own picture: the admin template of its type (owner, 24.10.2026).
        _Gallery(pictures: [template], strings: strings),
        gap(),
      ],
    ];
    Widget routeCard({required bool withPrice}) => Card(
          key: const ValueKey('detail-route'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: _RouteEnd(value: cargo.pickupCountry, city: cargo.pickupCity, localeCode: localeCode, alignEnd: false)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Column(
                        children: [
                          if (cargo.distanceKm != null)
                            Text('${cargo.distanceKm!.toStringAsFixed(0)} km', style: AppFonts.mono(color: AppColors.route)),
                          const SizedBox(height: 4),
                          Icon(Icons.arrow_forward, color: AppColors.route, size: 22),
                        ],
                      ),
                    ),
                    Expanded(child: _RouteEnd(value: cargo.destinationCountry, city: cargo.destinationCity, localeCode: localeCode, alignEnd: true)),
                  ],
                ),
                if (withPrice) ...[
                  const SizedBox(height: 14),
                  const Divider(height: 1),
                  const SizedBox(height: 12),
                  _PriceLine(cargo: cargo, strings: strings),
                ],
              ],
            ),
          ),
        );
    final loadCard = Card(
      key: const ValueKey('detail-load'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (label, value) in info) _InfoRow(label, value),
          ],
        ),
      ),
    );
    // Payment terms and free waiting time (0046); only what the owner filled.
    final terms = <Widget>[
      if (cargo.hasTerms) ...[
        gap(),
        Card(
          key: const ValueKey('cargo-terms'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(strings.t('cargo_terms_title'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                for (final (label, value) in termRows) _InfoRow(label, value),
              ],
            ),
          ),
        ),
      ],
    ];
    final notes = <Widget>[
      if ((cargo.description ?? '').trim().isNotEmpty) ...[
        gap(),
        Card(
          key: const ValueKey('detail-notes'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(strings.t('detail_description_label'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Text(cargo.description!.trim(), style: TextStyle(fontSize: 17, color: AppColors.text, height: 1.35)),
            ]),
          ),
        ),
      ],
    ];
    // Route map (A loading → B unloading) with road distance; the owner can
    // fine-tune the points. (The delivery-stage stepper lives on Shipments.)
    final map = <Widget>[
      const SizedBox(height: 12),
      CargoRouteMap(cargo: cargo, strings: strings, isOwner: isOwner),
      gap(),
      _NavigationButtons(cargo: cargo, strings: strings),
    ];
    // With the bottom panel (phone; owner, 20.12.2026: "təkrarçılıq olmasın
    // və yığışdırılsın") the page has no second contact card, message
    // button, offer form or edit / delete row — the panel does all that.
    // The computer keeps its page exactly as before.
    final withBar = !isDesktopLayout(context);
    final contact = <Widget>[
      if (!isOwner) ...[
        if (!withBar) ...[
          _OwnerContactSection(cargo: cargo, strings: strings),
          gap(),
          _MessageOwnerButton(cargo: cargo, strings: strings),
        ],
        // Offers and complaints need an account (a visitor signs in via the
        // contact / message buttons above, 0107).
        if (!isSignedOut()) ...[
          if (!withBar) ...[
            gap(),
            _CarrierOfferSection(cargo: cargo, strings: strings),
          ],
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerLeft, child: _ReportCargoButton(cargo: cargo, strings: strings)),
        ],
      ],
      if (isOwner) _OffersReceivedSection(cargo: cargo, strings: strings),
    ];
    // Owner tools first, so editing is easy to find.
    final ownerTools = <Widget>[
      if (isOwner) ...[
        if (!withBar) ...[
          _OwnerActions(cargo: cargo, strings: strings),
          const SizedBox(height: 12),
        ],
        // No "Önə çıxar" on a load any more (owner, 07.11.2026): Yüklər takes
        // no advertising; promotions already paid run to their end.
        // No picture yet: add pictures straight from here (owner, 23.10.2026).
        if (pictures.isEmpty) ...[
          OutlinedButton.icon(
            key: const ValueKey('cargo-add-picture'),
            onPressed: () => _addPicture(context, ref, cargo, strings),
            icon: Icon(Icons.add_photo_alternate_outlined, color: AppColors.accent),
            label: Text(strings.t('cargo_pic_add')),
          ),
          const SizedBox(height: 12),
        ],
      ],
    ];

    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < 900) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            ...ownerTools,
            ...gallery,
            routeCard(withPrice: true),
            gap(),
            loadCard,
            ...terms,
            ...notes,
            ...map,
            gap(),
            ...contact,
          ],
        );
      }
      // Computer: two columns, the right one keeps price and contact.
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 40),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ...ownerTools,
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  flex: 3,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    ...gallery,
                    routeCard(withPrice: false),
                    gap(),
                    loadCard,
                    ...terms,
                    ...notes,
                    ...map,
                  ]),
                ),
                const SizedBox(width: 20),
                Expanded(
                  flex: 2,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Card(
                      key: const ValueKey('detail-price'),
                      child: Padding(padding: const EdgeInsets.all(16), child: _PriceLine(cargo: cargo, strings: strings)),
                    ),
                    gap(),
                    ...contact,
                  ]),
                ),
              ]),
            ]),
          ),
        ),
      );
    });
  }

  static String _amount(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  String _statusLabel(AppStrings strings, String status) {
    // cargo.status uses the same vocabulary as shipments
    // (new/carrier_found/.../completed/cancelled — see migration
    // 0001), hence shipment_status_* keys here, not offer_status_*
    // (which is a different, offer-specific vocabulary).
    final key = 'shipment_status_$status';
    final label = strings.t(key);
    return label == key ? status : label;
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    // Bigger, easy to read on a phone (owner, 24.10.2026).
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The label column grows with the chosen text size (1–5).
          SizedBox(
              width: MediaQuery.textScalerOf(context).scale(140).clamp(140.0, 190.0),
              child: Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Text(label, style: TextStyle(fontSize: 15, color: AppColors.textSoft, height: 1.3)),
              )),
          Expanded(
              child: Text(value,
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w400, color: AppColors.text, height: 1.3))),
        ],
      ),
    );
  }
}

/// External maps hand-off (brief §10) — the one real, wired use of
/// NavigationService. Only shown when the cargo actually has
/// coordinates (optional fields on the create form); otherwise an
/// honest "not available" note instead of a dead button.
class _NavigationButtons extends ConsumerWidget {
  final CargoModel cargo;
  final AppStrings strings;
  const _NavigationButtons({required this.cargo, required this.strings});

  Future<void> _showAppPicker(BuildContext context, WidgetRef ref, {required double lat, required double lng, required String label}) async {
    final apps = navigationService.availableApps();
    final chosen = await showModalBottomSheet<NavApp>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(padding: const EdgeInsets.all(16), child: Text(strings.t('nav_sheet_title'), style: Theme.of(context).textTheme.titleMedium)),
            for (final app in apps)
              ListTile(
                title: Text(_appLabel(app)),
                onTap: () => Navigator.of(context).pop(app),
              ),
            ListTile(title: Text(strings.t('nav_sheet_cancel')), onTap: () => Navigator.of(context).pop()),
          ],
        ),
      ),
    );
    if (chosen == null) return;
    await navigationService.startNavigation(chosen, lat: lat, lng: lng, label: label);
  }

  String _appLabel(NavApp app) => switch (app) {
        NavApp.googleMaps => strings.t('nav_sheet_google'),
        NavApp.appleMaps => strings.t('nav_sheet_apple'),
        NavApp.waze => strings.t('nav_sheet_waze'),
        NavApp.sygic => 'Sygic',
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasPickup = cargo.pickupLatitude != null && cargo.pickupLongitude != null;
    final hasDest = cargo.destinationLatitude != null && cargo.destinationLongitude != null;
    // No exact points yet: the route map above already shows the
    // approximate (city) locations, so no extra note here.
    if (!hasPickup && !hasDest) return const SizedBox.shrink();
    return Wrap(
      spacing: 10,
      children: [
        if (hasPickup)
          OutlinedButton.icon(
            icon: const Icon(Icons.navigation_outlined),
            label: Text('${strings.t('detail_start_navigation')} — ${cargo.pickupCity}'),
            onPressed: () => _showAppPicker(context, ref, lat: cargo.pickupLatitude!, lng: cargo.pickupLongitude!, label: cargo.pickupCity),
          ),
        if (hasDest)
          OutlinedButton.icon(
            icon: const Icon(Icons.navigation_outlined),
            label: Text('${strings.t('detail_start_navigation')} — ${cargo.destinationCity}'),
            onPressed: () => _showAppPicker(context, ref, lat: cargo.destinationLatitude!, lng: cargo.destinationLongitude!, label: cargo.destinationCity),
          ),
      ],
    );
  }
}

/// The cargo owner's contact details, shown FREE to anyone viewing a
/// cargo they don't own. Credits/payments are switched off for the
/// launch period (product decision): the old unlock_contact() credit
/// gate in the database (migration 0006) is left untouched and simply
/// not used. The data comes from the server function get_cargo_contact()
/// (migration 0019), which releases the poster's contact only for a load
/// the viewer can see — see CreditsRepository.fetchCargoContact.
class _OwnerContactSection extends ConsumerWidget {
  final CargoModel cargo;
  final AppStrings strings;
  const _OwnerContactSection({required this.cargo, required this.strings});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A visitor sees no number: one "sign in" button instead (0107).
    if (isSignedOut()) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(strings.t('detail_owner_contact_title'), style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 10),
            GuestSignInButton(s: strings),
          ]),
        ),
      );
    }
    final contactAsync = ref.watch(ownerContactProvider((cargoId: cargo.id, ownerId: cargo.ownerId)));
    final profile = ref.watch(publicProfileProvider(cargo.ownerId)).valueOrNull;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(strings.t('detail_owner_contact_title'), style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 6),
            contactAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(8),
                child: SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)),
              ),
              error: (_, __) => Text(strings.t('error_generic')),
              data: (contact) {
                final name = contact['full_name'];
                // The load's own number (0060) or the registered one.
                final phone = cargoContactNumber(contactPhone: contact['contact_phone'], registeredPhone: contact['phone']);
                final email = contact['email'];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (name != null && name.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        // Tap the photo / name → the owner's profile page.
                        child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => context.pushOnce('/user/${cargo.ownerId}'),
                        child: Row(
                          children: [
                            UserAvatar(
                              imageUrl: profile?.avatarUrl,
                              initials: profile?.initials ?? name[0].toUpperCase(),
                              radius: 20,
                              online: ref.watch(isUserOnlineProvider(cargo.ownerId)),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
                                      ),
                                      if (profile?.isVerified == true) ...[
                                        const SizedBox(width: 4),
                                        const VerifiedTick(),
                                      ],
                                    ],
                                  ),
                                  if (profile?.isEarlyMember == true)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 3),
                                      child: EarlyMemberChip(label: strings.t('badge_early_member')),
                                    ),
                                ],
                              ),
                            ),
                            Icon(Icons.chevron_right, color: AppColors.textSoft),
                          ],
                        ),
                        ),
                      ),
                    if (phone != null) ...[
                      // One tap on the number or "Əlaqə saxla": number, copy,
                      // phone call and WhatsApp at once (owner, 23.10.2026).
                      InkWell(
                        key: const ValueKey('detail-phone'),
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => showCallOptions(context, strings, phone),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 44),
                          child: Row(
                            children: [
                              Icon(Icons.phone_outlined, size: 20, color: AppColors.accent),
                              const SizedBox(width: 10),
                              Expanded(child: Text(phone, style: TextStyle(fontSize: 15, color: AppColors.text))),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      FilledButton.icon(
                        key: const ValueKey('detail-contact'),
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                        onPressed: () => showCallOptions(context, strings, phone),
                        icon: const Icon(Icons.call),
                        label: Text(strings.t('contact_owner_btn')),
                      ),
                      const SizedBox(height: 6),
                    ] else if (contact['phone_hidden'] == '1')
                      PhoneHiddenNote(strings: strings)
                    else
                      Padding(
                        key: const ValueKey('detail-no-phone'),
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(strings.t('contact_no_phone'), style: TextStyle(color: AppColors.textSoft)),
                      ),
                    if (email != null && email.isNotEmpty)
                      _ContactLine(icon: Icons.mail_outline, value: email, uri: Uri(scheme: 'mailto', path: email)),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// One tappable contact line (opens the phone dialer / mail app).
class _ContactLine extends StatelessWidget {
  final IconData icon;
  final String value;
  final Uri uri;
  const _ContactLine({required this.icon, required this.value, required this.uri});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => launchUrl(uri),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.accent),
            const SizedBox(width: 10),
            Expanded(child: Text(value, style: TextStyle(fontSize: 15, color: AppColors.text))),
          ],
        ),
      ),
    );
  }
}

/// Poster contact details for one load (cached; re-fetched on account
/// switch like every other user-scoped provider). Keyed by the load, not
/// the owner: the server releases contact data per visible load (0019).
final ownerContactProvider = FutureProvider.family<Map<String, String?>, ({String cargoId, String ownerId})>((ref, key) {
  ref.watch(currentUserIdProvider);
  return ref.watch(creditsRepositoryProvider).fetchCargoContact(key.cargoId, key.ownerId);
});

/// Opens (or creates, exactly once) the chat between the signed-in
/// carrier and THIS cargo's owner. The server derives the owner from the
/// cargo (RPC get_or_create_conversation, migration 0011), so a chat can
/// never be opened with the wrong person. Busy-guarded against double
/// taps; errors are shown, never swallowed. Free — no credit/contact
/// unlock check (monetization is off).
class _MessageOwnerButton extends ConsumerStatefulWidget {
  final CargoModel cargo;
  final AppStrings strings;
  const _MessageOwnerButton({required this.cargo, required this.strings});

  @override
  ConsumerState<_MessageOwnerButton> createState() => _MessageOwnerButtonState();
}

class _MessageOwnerButtonState extends ConsumerState<_MessageOwnerButton> {
  bool _busy = false;

  Future<void> _open() async {
    if (_busy) return;
    if (askSignIn(context)) return; // a visitor signs in first (0107)
    setState(() => _busy = true);
    await openCargoChat(context, ref, widget.cargo, widget.strings);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      icon: _busy
          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.chat_bubble_outline),
      label: Text(widget.strings.t('detail_message_button')),
      onPressed: _busy ? null : _open,
    );
  }
}

/// Carrier's own offer on this cargo — submit / update / withdraw.
/// Enforces the one-active-pending-offer rule (migration 0004) by
/// finding the current pending offer (if any) and showing "update /
/// withdraw" instead of a second submit form.
class _CarrierOfferSection extends ConsumerStatefulWidget {
  final CargoModel cargo;
  final AppStrings strings;
  const _CarrierOfferSection({required this.cargo, required this.strings});

  @override
  ConsumerState<_CarrierOfferSection> createState() => _CarrierOfferSectionState();
}

class _CarrierOfferSectionState extends ConsumerState<_CarrierOfferSection> {
  final _priceCtrl = TextEditingController();
  final _messageCtrl = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _priceCtrl.dispose();
    _messageCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitNew(String carrierId) async {
    final price = double.tryParse(_priceCtrl.text.trim());
    if (price == null) {
      setState(() => _error = widget.strings.t('field_invalid_number'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(offerRepositoryProvider).submit(OfferModel(
            id: '',
            cargoId: widget.cargo.id,
            carrierId: carrierId,
            offeredPrice: price,
            currency: widget.cargo.currency,
            message: _messageCtrl.text.trim().isEmpty ? null : _messageCtrl.text.trim(),
          ));
      _invalidateOffers(carrierId);
    } on AppException catch (e) {
      if (mounted) setState(() => _error = widget.strings.error(e.code));
    } catch (_) {
      if (mounted) setState(() => _error = widget.strings.t('error_generic'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _update(String offerId, String carrierId) async {
    final price = double.tryParse(_priceCtrl.text.trim());
    if (price == null) {
      setState(() => _error = widget.strings.t('field_invalid_number'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(offerRepositoryProvider).updatePendingOffer(
            offerId: offerId,
            newOfferedPrice: price,
            newMessage: _messageCtrl.text.trim().isEmpty ? null : _messageCtrl.text.trim(),
          );
      _invalidateOffers(carrierId);
    } on AppException catch (e) {
      if (mounted) setState(() => _error = widget.strings.error(e.code));
    } catch (_) {
      if (mounted) setState(() => _error = widget.strings.t('error_generic'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _withdraw(String offerId, String carrierId) async {
    setState(() => _busy = true);
    try {
      await ref.read(offerRepositoryProvider).withdraw(offerId);
      _invalidateOffers(carrierId);
    } on AppException catch (e) {
      if (mounted) setState(() => _error = widget.strings.error(e.code));
    } catch (_) {
      // Was unhandled: a failed withdraw now says so.
      if (mounted) setState(() => _error = widget.strings.t('error_generic'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _invalidateOffers(String carrierId) {
    if (!mounted) return; // the page was closed meanwhile ("ref" would throw)
    ref.invalidate(myOfferHistoryProvider(CarrierCargoKey(widget.cargo.id, carrierId)));
    ref.invalidate(offersForCargoProvider(widget.cargo.id));
  }

  @override
  Widget build(BuildContext context) {
    final carrierIdAsync = ref.watch(myCarrierIdProvider);
    // "Daşıyıcı" in Profil (0039) turns the offer form on; any account can.
    final activities = ref.watch(myActivitiesProvider);
    final carrierOn = (activities.valueOrNull ?? const <Activity>{}).contains(Activity.carrier);
    return carrierIdAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (carrierId) {
        if (!activities.hasValue) return const SizedBox.shrink();
        // Not a carrier (yet): one tap turns "Daşıyıcı" on.
        if (carrierId == null) return _BecomeCarrier(strings: widget.strings);
        if (!carrierOn) {
          // Turned off: earlier offers on this load stay visible.
          final past = ref.watch(myOfferHistoryProvider(CarrierCargoKey(widget.cargo.id, carrierId))).valueOrNull ?? const [];
          if (past.isEmpty) return _BecomeCarrier(strings: widget.strings);
        }
        final historyAsync = ref.watch(myOfferHistoryProvider(CarrierCargoKey(widget.cargo.id, carrierId)));

        return historyAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => const SizedBox.shrink(),
          data: (history) {
            final pending = history.where((o) => o.status == 'pending').toList();
            final hasPending = pending.isNotEmpty;
            if (hasPending && _priceCtrl.text.isEmpty) {
              _priceCtrl.text = pending.first.offeredPrice.toStringAsFixed(0);
            }

            return Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.strings.t('detail_your_offer_title'), style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _priceCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: widget.strings.t('detail_offer_price_label'), border: const OutlineInputBorder()),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _messageCtrl,
                      decoration: InputDecoration(labelText: widget.strings.t('detail_offer_message_label'), border: const OutlineInputBorder()),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: [
                        FilledButton(
                          onPressed: _busy
                              ? null
                              : () => hasPending ? _update(pending.first.id, carrierId) : _submitNew(carrierId),
                          child: Text(hasPending ? widget.strings.t('detail_update_offer') : widget.strings.t('detail_submit_offer')),
                        ),
                        if (hasPending)
                          OutlinedButton(
                            onPressed: _busy ? null : () => _withdraw(pending.first.id, carrierId),
                            child: Text(widget.strings.t('detail_withdraw_offer')),
                          ),
                      ],
                    ),
                    if (history.isNotEmpty) ...[
                      const Divider(height: 24),
                      ...history.map((o) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Text(
                              '${o.offeredPrice.toStringAsFixed(0)} ${o.currency} — ${widget.strings.t('offer_status_${o.status}')}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          )),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// Cargo owner's view: every offer received, with accept/reject.
/// Accepting an offer also creates the shipment (ShipmentRepository) —
/// the acceptance test's "owner responds" step needs the offer to
/// actually move the workflow forward, not just flip a status flag.
/// "Təklif vermək üçün Daşıyıcı fəaliyyətini aktiv edin" — one tap turns
/// it on (Profil, 0039) and the offer form appears.
class _BecomeCarrier extends ConsumerStatefulWidget {
  final AppStrings strings;
  const _BecomeCarrier({required this.strings});

  @override
  ConsumerState<_BecomeCarrier> createState() => _BecomeCarrierState();
}

class _BecomeCarrierState extends ConsumerState<_BecomeCarrier> {
  bool _busy = false;

  Future<void> _enable() async {
    setState(() => _busy = true);
    try {
      await ref.read(myActivitiesProvider.notifier).enable(Activity.carrier);
      ref.invalidate(myCarrierIdProvider);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.strings.t('act_save_failed'))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(Icons.local_shipping_outlined, color: AppColors.accent),
            const SizedBox(width: 10),
            Expanded(child: Text(s.t('act_offer_need_carrier'), style: const TextStyle(fontSize: 13.5))),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _busy ? null : _enable,
              child: _busy
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(s.t('act_enable')),
            ),
          ],
        ),
      ),
    );
  }
}

class _OffersReceivedSection extends ConsumerStatefulWidget {
  final CargoModel cargo;
  final AppStrings strings;

  /// The browser-scrolled page draws the offers itself; the answers stay here.
  final Widget Function(BrowserOffers offers)? page;
  const _OffersReceivedSection({required this.cargo, required this.strings, this.page});

  @override
  ConsumerState<_OffersReceivedSection> createState() => _OffersReceivedSectionState();
}

class _OffersReceivedSectionState extends ConsumerState<_OffersReceivedSection> {
  bool _openingChat = false;

  /// Owner → carrier chat from an offer (owner can start the conversation).
  Future<void> _messageCarrier(String carrierId) async {
    setState(() => _openingChat = true);
    try {
      final conv = await ref
          .read(messageRepositoryProvider)
          .openConversationAsOwner(cargoId: widget.cargo.id, carrierId: carrierId);
      ref.invalidate(conversationByIdProvider(conv.id));
      ref.invalidate(myConversationsProvider);
      if (mounted) context.pushOnce('/chat/${conv.id}');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.strings.t('chat_open_failed'))));
      }
    } finally {
      if (mounted) setState(() => _openingChat = false);
    }
  }

  final Set<String> _busyOfferIds = {};
  String? _error;

  Future<void> _respond(OfferModel offer, String status) async {
    setState(() {
      _busyOfferIds.add(offer.id);
      _error = null;
    });
    // Taken before the awaits: "ref" of a closed page throws.
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      await ref.read(offerRepositoryProvider).respond(offerId: offer.id, status: status);
      if (status == 'accepted') {
        await ref.read(shipmentRepositoryProvider).createFromAcceptedOffer(
              cargoId: widget.cargo.id,
              carrierId: offer.carrierId,
              acceptedOfferId: offer.id,
              agreedPrice: offer.offeredPrice,
            );
        // Close the deal on this cargo: competing pending offers are
        // rejected and the cargo leaves the open marketplace
        // ('agreed' — the marketplace lists status 'new' only).
        await ref.read(offerRepositoryProvider).rejectOtherPending(
              cargoId: widget.cargo.id,
              acceptedOfferId: offer.id,
            );
        await ref.read(shipmentRepositoryProvider).setCargoStatus(cargoId: widget.cargo.id, status: 'agreed');
        container.invalidate(marketplaceProvider);
        container.invalidate(cargoFeedPagerProvider);
        container.invalidate(myShipmentsProvider);
        container.invalidate(myCargoProvider); // "Yüklərim": no longer Active
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(widget.strings.t('detail_offer_accepted_note'))),
          );
        }
      }
      container.invalidate(offersForCargoProvider(widget.cargo.id));
      container.invalidate(cargoDetailProvider(widget.cargo.id));
    } on AppException catch (e) {
      if (mounted) setState(() => _error = widget.strings.error(e.code));
    } catch (_) {
      if (mounted) setState(() => _error = widget.strings.t('error_generic'));
    } finally {
      if (mounted) setState(() => _busyOfferIds.remove(offer.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.page != null) {
      return widget.page!(BrowserOffers(
        openingChat: _openingChat,
        busy: {..._busyOfferIds},
        error: _error,
        onMessage: _messageCarrier,
        onRespond: _respond,
      ));
    }
    final offersAsync = ref.watch(offersForCargoProvider(widget.cargo.id));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.strings.t('detail_offers_received_title'), style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 10),
            if (_error != null) Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
            offersAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => const SizedBox.shrink(),
              data: (offers) {
                if (offers.isEmpty) return Text(widget.strings.t('detail_no_offers_yet'));
                return Column(
                  children: offers.map((o) {
                    final busy = _busyOfferIds.contains(o.id);
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${o.offeredPrice.toStringAsFixed(0)} ${o.currency}', style: const TextStyle(fontWeight: FontWeight.w600)),
                                Text(widget.strings.t('offer_status_${o.status}'), style: Theme.of(context).textTheme.bodySmall),
                                if (o.message != null) Text(o.message!, style: Theme.of(context).textTheme.bodySmall),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: widget.strings.t('detail_message_carrier'),
                            icon: Icon(Icons.chat_bubble_outline, color: AppColors.accent),
                            onPressed: _openingChat ? null : () => _messageCarrier(o.carrierId),
                          ),
                          if (o.status == 'pending') ...[
                            IconButton(
                              tooltip: widget.strings.t('detail_accept_offer'),
                              icon: const Icon(Icons.check_circle_outline, color: Colors.teal),
                              onPressed: busy ? null : () => _respond(o, 'accepted'),
                            ),
                            IconButton(
                              tooltip: widget.strings.t('detail_reject_offer'),
                              icon: const Icon(Icons.cancel_outlined),
                              onPressed: busy ? null : () => _respond(o, 'rejected'),
                            ),
                          ],
                          if (busy) const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}


/// Owner tools on their own open load: edit it (same quick form) or
/// delete the listing (migration 0016: chats are kept as direct chats;
/// refused once a shipment exists).
class _OwnerActions extends ConsumerStatefulWidget {
  final CargoModel cargo;
  final AppStrings strings;
  const _OwnerActions({required this.cargo, required this.strings});

  @override
  ConsumerState<_OwnerActions> createState() => _OwnerActionsState();
}

class _OwnerActionsState extends ConsumerState<_OwnerActions> {
  bool _busy = false;

  Future<void> _delete() async {
    final s = widget.strings;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.t('cargo_delete_title')),
        content: Text(s.t('cargo_delete_body')),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(s.t('common_cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(s.t('cargo_delete')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    // Taken before the await: leaving during the delete made "ref" throw
    // and a successful delete was shown as an error.
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      // Server function (migration 0016): owner only, refused once a
      // shipment exists; chats about the load are kept.
      await SupabaseConfig.client.rpc('delete_my_cargo', params: {'p_id': widget.cargo.id}).timeout(const Duration(seconds: 20));
      container.invalidate(marketplaceProvider);
      container.invalidate(cargoFeedPagerProvider);
      container.invalidate(myCargoProvider);
      messenger.showSnackBar(SnackBar(content: Text(s.t('cargo_deleted'))));
      if (mounted) {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/cargo');
        }
      }
    } catch (e) {
      final key = e.toString().contains('cargo_has_shipment') ? 'cargo_delete_has_shipment' : 'error_generic';
      messenger.showSnackBar(SnackBar(content: Text(s.t(key))));
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    return Row(
      children: [
        if (const ['new', 'carrier_found', 'agreed'].contains(widget.cargo.status)) ...[
          Expanded(
            child: FilledButton.icon(
              onPressed: _busy ? null : () => context.pushOnce('/cargo-edit/${widget.cargo.id}'),
              icon: const Icon(Icons.edit_outlined),
              label: Text(s.t('cargo_edit')),
            ),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger, side: BorderSide(color: AppColors.danger)),
            onPressed: _busy ? null : _delete,
            icon: const Icon(Icons.delete_outline),
            label: Text(s.t('cargo_delete')),
          ),
        ),
      ],
    );
  }
}

/// "Report" link for loads that look fake or abusive. Inserts a row into
/// public.reports (migration 0012, RLS: only your own report, status
/// 'new'); admins handle it in the Admin Panel.
class _ReportCargoButton extends StatelessWidget {
  final CargoModel cargo;
  final AppStrings strings;
  const _ReportCargoButton({required this.cargo, required this.strings});

  Future<void> _open(BuildContext context) async {
    const reasons = ['fake', 'spam', 'fraud', 'other'];
    var reason = 'fake';
    final details = TextEditingController();
    final send = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(strings.t('report_title')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final r in reasons)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: Icon(r == reason ? Icons.radio_button_checked : Icons.radio_button_off,
                        color: r == reason ? AppColors.accent : AppColors.textSoft),
                    title: Text(strings.t('report_reason_$r')),
                    onTap: () => setState(() => reason = r),
                  ),
                TextField(
                  controller: details,
                  maxLines: 3,
                  minLines: 1,
                  decoration: InputDecoration(hintText: strings.t('report_details_hint')),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(strings.t('common_cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(strings.t('report_send'))),
          ],
        ),
      ),
    );
    final text = details.text.trim();
    details.dispose();
    if (send != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await SupabaseConfig.client.from('reports').insert({
        'target_type': 'cargo',
        'target_id': cargo.id,
        'reason': strings.t('report_reason_$reason'),
        'details': text.isEmpty ? null : text,
      });
      messenger.showSnackBar(SnackBar(content: Text(strings.t('report_sent'))));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(strings.t('report_failed'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: () => _open(context),
      style: TextButton.styleFrom(foregroundColor: AppColors.textSoft),
      icon: const Icon(Icons.flag_outlined, size: 18),
      label: Text(strings.t('report_button')),
    );
  }
}

/// Admin: take an unsuitable picture off the load (checked on the server,
/// logged; nothing else on the load changes).
class _AdminClearPicture extends ConsumerWidget {
  final CargoModel cargo;
  final AppStrings strings;
  const _AdminClearPicture({required this.cargo, required this.strings});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return TextButton.icon(
      key: const ValueKey('admin-clear-cargo-picture'),
      icon: Icon(Icons.hide_image_outlined, size: 18, color: AppColors.danger),
      label: Text(strings.t('cargo_pic_admin_remove'), style: TextStyle(color: AppColors.danger)),
      onPressed: () => _clearPicture(context, ref, cargo, strings),
    );
  }
}

Future<void> _clearPicture(BuildContext context, WidgetRef ref, CargoModel cargo, AppStrings strings) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      content: Text(strings.t('cargo_pic_admin_remove_q')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(strings.t('common_cancel'))),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(strings.t('cargo_pic_admin_remove')),
        ),
      ],
    ),
  );
  if (ok != true) return;
  try {
    await ref.read(cargoMediaRepositoryProvider).adminClearImage(cargo.id);
    ref.invalidate(cargoDetailProvider(cargo.id));
    ref.invalidate(marketplaceProvider);
    ref.invalidate(cargoFeedPagerProvider);
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(strings.t('error_generic'))));
    }
  }
}

/// "Şəkil əlavə et" on my own load: up to 6 template pictures of its load
/// type or my own photos; only the pictures are saved.
Future<void> _addPicture(BuildContext context, WidgetRef ref, CargoModel cargo, AppStrings strings) async {
  final media = ref.read(cargoMediaRepositoryProvider);
  final uploaded = <String>[];
  var picked = <String>[];
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(strings.t('cargo_pics_label'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.text)),
          const SizedBox(height: 12),
          CargoPictureField(
            strings: strings,
            category: cargoPictureCategory(truckType: cargo.truckType, groupage: cargo.groupage),
            value: picked,
            onChanged: (list) => setState(() => picked = list),
            onUploaded: uploaded.add,
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const ValueKey('cargo-add-picture-save'),
            onPressed: picked.isEmpty ? null : () => Navigator.pop(ctx, true),
            child: Text(strings.t('quick_save')),
          ),
        ]),
      ),
    ),
  );
  // Photos uploaded but not kept are deleted again.
  for (final url in uploaded) {
    if (ok != true || !picked.contains(url)) media.removeOwn(url);
  }
  if (ok != true || picked.isEmpty || !context.mounted) return;
  final container = ProviderScope.containerOf(context, listen: false);
  try {
    await media.setCargoPictures(cargo.id, picked);
    container.invalidate(cargoDetailProvider(cargo.id));
    container.invalidate(marketplaceProvider);
    container.invalidate(cargoFeedPagerProvider);
  } catch (e, st) {
    AutoFix.instance.capture(e, st, source: 'cargo.pictures');
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(strings.t('cargo_pic_upload_failed'))));
    }
  }
}

/// Opens (or creates) the chat with the load's owner — the page's "Mesaj
/// yaz" button and the bottom contact panel share it.
Future<void> openCargoChat(BuildContext context, WidgetRef ref, CargoModel cargo, AppStrings strings) async {
  final user = ref.read(currentUserProvider);
  if (user == null) return;
  try {
    final conversation = await ref.read(messageRepositoryProvider).getOrCreateConversation(
          cargoId: cargo.id,
          cargoOwnerId: cargo.ownerId,
          carrierUserId: user.id,
        );
    ref.invalidate(conversationByIdProvider(conversation.id));
    ref.invalidate(myConversationsProvider);
    if (context.mounted) context.pushOnce('/chat/${conversation.id}');
  } catch (e) {
    if (context.mounted) {
      final key = e.toString().contains('only_carriers_can_contact') ? 'chat_only_carriers' : 'chat_open_failed';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(strings.t(key))));
    }
  }
}

/// The bottom contact panel of a load (owner's picture, 20.12.2026 — the
/// TIR Bazarı ad's panel): Zəng et (the released number, else the sign-in /
/// hidden note), Mesaj yaz (the load chat), Təklif et (a small window with
/// price + note; the same offer rules as the form on the page).
class CargoContactBar extends ConsumerStatefulWidget {
  final CargoModel cargo;
  final AppStrings strings;
  const CargoContactBar({super.key, required this.cargo, required this.strings});

  @override
  ConsumerState<CargoContactBar> createState() => _CargoContactBarState();
}

class _CargoContactBarState extends ConsumerState<CargoContactBar> {
  bool _busy = false;

  AppStrings get s => widget.strings;

  Future<void> _message() async {
    if (_busy || askSignIn(context)) return;
    setState(() => _busy = true);
    await openCargoChat(context, ref, widget.cargo, s);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _offer() async {
    if (_busy || askSignIn(context)) return;
    setState(() => _busy = true);
    try {
      var carrierId = await ref.read(myCarrierIdProvider.future);
      final acts = ref.read(myActivitiesProvider).valueOrNull ?? const <Activity>{};
      if (!mounted) return;
      if (carrierId == null || !acts.contains(Activity.carrier)) {
        // "Daşıyıcı" must be on first (0039) — asked here, one tap.
        final on = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            content: Text(s.t('act_offer_need_carrier')),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('common_cancel'))),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.t('act_enable'))),
            ],
          ),
        );
        if (on != true || !mounted) return;
        try {
          await ref.read(myActivitiesProvider.notifier).enable(Activity.carrier);
          ref.invalidate(myCarrierIdProvider);
          carrierId = await ref.read(myCarrierIdProvider.future);
        } catch (_) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('act_save_failed'))));
          return;
        }
        if (carrierId == null || !mounted) return;
      }
      final key = CarrierCargoKey(widget.cargo.id, carrierId);
      final history = await ref.read(myOfferHistoryProvider(key).future);
      if (!mounted) return;
      final pending = history.where((o) => o.status == 'pending').toList();
      final result = await showDialog<String>(
        context: context,
        builder: (_) => _CargoOfferDialog(
          cargo: widget.cargo,
          strings: s,
          carrierId: carrierId!,
          pending: pending.isEmpty ? null : pending.first,
          history: history,
        ),
      );
      if (result != null && mounted) {
        ref.invalidate(myOfferHistoryProvider(key));
        ref.invalidate(offersForCargoProvider(widget.cargo.id));
        if (result == 'sent') {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('detail_offer_sent'))));
        }
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('error_generic'))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final guest = isSignedOut();
    final contact = guest
        ? null
        : ref.watch(ownerContactProvider((cargoId: widget.cargo.id, ownerId: widget.cargo.ownerId))).valueOrNull;
    final phone = contact == null
        ? null
        : cargoContactNumber(contactPhone: contact['contact_phone'], registeredPhone: contact['phone']);
    final hidden = contact != null && phone == null && contact['phone_hidden'] == '1';
    return CargoBottomPanel(
        key: const ValueKey('cargo-contact-bar'),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            if (!hidden) ...[
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey('cargo-bar-call'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.accent,
                    side: BorderSide(color: AppColors.accentFill),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  // A visitor sees no number: the button opens sign-in (0107).
                  onPressed: guest
                      ? () => askSignIn(context)
                      : phone == null
                          ? null
                          : () => showCallOptions(context, s, phone),
                  icon: const Icon(Icons.call),
                  label: Text(s.t('svc_call')),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: OutlinedButton.icon(
                key: const ValueKey('cargo-bar-message'),
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                onPressed: _busy ? null : _message,
                icon: const Icon(Icons.chat_bubble_outline),
                label: Text(s.t('svc_message')),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.icon(
                key: const ValueKey('cargo-bar-offer'),
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                onPressed: _busy ? null : _offer,
                icon: const Icon(Icons.local_offer_outlined),
                label: Text(s.t('mk_offer')),
              ),
            ),
          ]),
          if (hidden) ...[const SizedBox(height: 8), PhoneHiddenNote(strings: s)],
        ]),
    );
  }
}

/// The frame of the load's bottom panel — the TIR Bazarı ad's look: the
/// header ground, a thin line on top, the phone's bottom safe area.
class CargoBottomPanel extends StatelessWidget {
  final Widget child;
  const CargoBottomPanel({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(color: AppColors.hero, border: Border(top: BorderSide(color: AppColors.line))),
        child: child,
      ),
    );
  }
}

/// "Təklif et" window: price (in the load's currency) + an optional note;
/// a pending offer is updated instead of a second one (migration 0004).
class _CargoOfferDialog extends ConsumerStatefulWidget {
  final CargoModel cargo;
  final AppStrings strings;
  final String carrierId;
  final OfferModel? pending;
  /// This carrier's earlier offers on the load (status lines, as the page's
  /// form showed them) — kept here now that the form is not on the phone.
  final List<OfferModel> history;
  const _CargoOfferDialog({
    required this.cargo,
    required this.strings,
    required this.carrierId,
    this.pending,
    this.history = const [],
  });

  @override
  ConsumerState<_CargoOfferDialog> createState() => _CargoOfferDialogState();
}

class _CargoOfferDialogState extends ConsumerState<_CargoOfferDialog> {
  late final _price = TextEditingController(text: widget.pending?.offeredPrice.toStringAsFixed(0) ?? '');
  late final _note = TextEditingController(text: widget.pending?.message ?? '');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _price.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final s = widget.strings;
    final price = double.tryParse(_price.text.trim().replaceAll(',', '.'));
    if (price == null) {
      setState(() => _error = s.t('field_invalid_number'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final note = _note.text.trim().isEmpty ? null : _note.text.trim();
    try {
      final repo = ref.read(offerRepositoryProvider);
      final pending = widget.pending;
      if (pending != null) {
        await repo.updatePendingOffer(offerId: pending.id, newOfferedPrice: price, newMessage: note);
      } else {
        await repo.submit(OfferModel(
          id: '',
          cargoId: widget.cargo.id,
          carrierId: widget.carrierId,
          offeredPrice: price,
          currency: widget.cargo.currency,
          message: note,
        ));
      }
      if (mounted) Navigator.pop(context, 'sent');
    } on AppException catch (e) {
      if (mounted) setState(() => _error = s.error(e.code));
    } catch (_) {
      if (mounted) setState(() => _error = s.t('error_generic'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// "Təklifi geri götür" — as the page's form offered it.
  Future<void> _withdraw(String offerId) async {
    final s = widget.strings;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(offerRepositoryProvider).withdraw(offerId);
      if (mounted) Navigator.pop(context, 'withdrawn');
    } on AppException catch (e) {
      if (mounted) setState(() => _error = s.error(e.code));
    } catch (_) {
      if (mounted) setState(() => _error = s.t('error_generic'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final pending = widget.pending;
    return AlertDialog(
      key: const ValueKey('cargo-offer-dialog'),
      title: Text(s.t('detail_your_offer_title')),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(
          key: const ValueKey('cargo-offer-price'),
          controller: _price,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: s.t('detail_offer_price_label'), suffixText: widget.cargo.currency),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey('cargo-offer-note'),
          controller: _note,
          maxLines: 3,
          minLines: 1,
          decoration: InputDecoration(labelText: s.t('detail_offer_message_label')),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: TextStyle(color: AppColors.danger)),
        ],
        if (pending != null) ...[
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: const ValueKey('cargo-offer-withdraw'),
              onPressed: _busy ? null : () => _withdraw(pending.id),
              child: Text(s.t('detail_withdraw_offer')),
            ),
          ),
        ],
        for (final o in widget.history)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '${o.offeredPrice.toStringAsFixed(0)} ${o.currency} — ${s.t('offer_status_${o.status}')}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ),
      ]),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: Text(s.t('common_cancel'))),
        FilledButton(
          key: const ValueKey('cargo-offer-send'),
          onPressed: _busy ? null : _send,
          child: Text(widget.pending != null ? s.t('detail_update_offer') : s.t('detail_submit_offer')),
        ),
      ],
    );
  }
}
