import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/constants/currencies.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/localization/locale_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/city_picker.dart';
import '../../../core/widgets/map_tiles.dart';
import '../../../core/widgets/reorder_tile_grid.dart';
import '../../../services/geo_service.dart';
import '../../auth/presentation/providers/auth_providers.dart';
import '../../services/presentation/gps_logic.dart';
import '../../services/presentation/services_providers.dart' show userLocationProvider;
import '../data/market_repository.dart';
import '../domain/market_catalog.dart';
import '../domain/market_kinds.dart';
import '../domain/market_models.dart';
import '../../../core/widgets/published_notice.dart';
import '../../../core/router/after_save.dart';
import 'market_brand_picker.dart' show BrandBadge, kMarketBrandOtherPick, openMarketBrandChoice;
import 'market_card.dart';
import 'market_kind_picker.dart';
import 'market_providers.dart';
import 'market_pickers.dart';

const _other = kMarketBrandOtherPick;

/// "Satış elanı yerləşdir" (Şəkil 3): 1 category · 2 brand / model / year ·
/// 3 technical data · 4 price + currency · 5 location (+ phone) · 6 up to 20
/// photos (add / delete / reorder) · 7 description. "Saxla" keeps a draft,
/// "Elanı dərc et" sends it to the admin. Also used to edit an own ad.
class MarketEditScreen extends ConsumerStatefulWidget {
  final String? listingId;
  const MarketEditScreen({super.key, this.listingId});

  @override
  ConsumerState<MarketEditScreen> createState() => _MarketEditScreenState();
}

class _MarketEditScreenState extends ConsumerState<MarketEditScreen> {
  MarketDraft _d = MarketDraft();
  MarketListing? _orig;
  bool _loaded = false;
  bool _busy = false;

  /// Saved and on the way back: a second tap creates nothing (owner, 09.11.2026).
  bool _left = false;
  bool _uploading = false;
  String? _error;
  bool _brandOther = false;
  bool _modelOther = false;

  /// Step by step (owner, 30.11.2026: "səhifələr basıldıqca digərinə keçsin
  /// … istifadəçi keçidləri baş qarışmadan doldursun"): one section a page.
  int _step = 0;
  static const _steps = 7;
  static const _stepTitles = [
    'mk_s_category', 'mk_s_brand', 'mk_s_tech', 'mk_s_price', 'mk_s_location', 'mk_s_photos', 'mk_s_description', //
  ];

  /// A new ad has picked a row of the category list.
  bool _kindChosen = false;

  void _goStep(int i) {
    if (i < 0 || i >= _steps) return;
    setState(() {
      _step = i;
      _error = null;
    });
  }

  /// Which step a "missing" message belongs to.
  static int _stepOf(String key) => switch (key) {
        'mk_err_kind' => 0,
        'mk_err_brand' || 'mk_err_model' || 'mk_err_year' => 1,
        'mk_err_price' => 3,
        'mk_err_city' => 4,
        'mk_err_photos' => 5,
        _ => 0,
      };

  /// What the current step still needs before "Növbəti".
  String? _missingHere() {
    if (_step == 0 && !_kindChosen && !_editing) return 'mk_err_kind';
    for (final k in _d.missingForPublish()) {
      if (_stepOf(k) == _step) return k;
    }
    return null;
  }

  void _next(AppStrings s) {
    _collect();
    if (_step == _steps - 1) {
      _save(s, publish: true);
      return;
    }
    final miss = _missingHere();
    if (miss != null) {
      setState(() => _error = miss);
      return;
    }
    _goStep(_step + 1);
  }

  final _brand = TextEditingController();
  final _model = TextEditingController();
  final _km = TextEditingController();
  final _engine = TextEditingController();
  final _power = TextEditingController();
  final _price = TextEditingController();
  final _phone = TextEditingController();
  final _desc = TextEditingController();

  // "Where the truck stands" map (0053).
  final _mapCtrl = MapController();
  LatLng? _cityCentre;
  bool _locating = false;

  /// Photos uploaded in this session (deleted again if removed / cancelled).
  final Set<String> _fresh = {};

  bool get _editing => widget.listingId != null;

  /// Editing, but the ad could not be loaded: no form (nothing to save).
  bool get _missing => _editing && _orig == null;

  @override
  void initState() {
    super.initState();
    _desc.addListener(() => setState(() {}));
    _load();
  }

  Future<void> _load() async {
    if (!_editing) {
      _phone.text = ref.read(currentUserProvider)?.phone ?? '';
      setState(() => _loaded = true);
      return;
    }
    MarketListing? l;
    try {
      l = await ref.read(marketRepositoryProvider).byId(widget.listingId!);
    } catch (_) {
      // Network hiccup: show "try again" instead of an endless spinner.
      if (mounted) {
        setState(() {
          _loaded = true;
          _error = 'home_error_loading';
        });
      }
      return;
    }
    if (!mounted) return;
    if (l == null) {
      setState(() {
        _loaded = true;
        _error = 'mk_not_found';
      });
      return;
    }
    _orig = l;
    _error = null;
    _d = MarketDraft.from(l);
    _brandOther = l.brand != null && !marketBrands(l.category).contains(l.brand);
    _modelOther = l.model != null && !marketModels(l.category, l.brand).contains(l.model);
    _brand.text = l.brand ?? '';
    _model.text = l.model ?? '';
    _km.text = l.mileageKm?.toString() ?? '';
    _engine.text = l.engineL?.toString() ?? '';
    _power.text = l.powerHp?.toString() ?? '';
    _price.text = l.price?.round().toString() ?? '';
    _phone.text = l.phone ?? '';
    _desc.text = l.description ?? '';
    setState(() => _loaded = true);
  }

  @override
  void dispose() {
    for (final c in [_brand, _model, _km, _engine, _power, _price, _phone, _desc]) {
      c.dispose();
    }
    super.dispose();
  }

  int? _int(TextEditingController c) => int.tryParse(c.text.replaceAll(RegExp(r'[\s,]'), ''));
  double? _dbl(TextEditingController c) => double.tryParse(c.text.replaceAll(' ', '').replaceAll(',', '.'));

  void _collect() {
    _d
      ..brand = _brandOther ? _brand.text : _d.brand
      ..model = _modelOther ? _model.text : _d.model
      ..mileageKm = _int(_km)
      ..engineL = _dbl(_engine)
      ..powerHp = _int(_power)
      ..price = _dbl(_price)
      ..phone = _phone.text
      ..description = _desc.text;
  }

  Future<void> _addPhotos(AppStrings s) async {
    final left = kMarketMaxPhotos - _d.photos.length;
    if (left <= 0) return;
    // Resized on the phone before upload (fast, small files).
    final files = await ImagePicker().pickMultiImage(maxWidth: 1600, maxHeight: 1600, imageQuality: 80, limit: left);
    if (files.isEmpty || !mounted) return;
    setState(() => _uploading = true);
    final repo = ref.read(marketRepositoryProvider);
    try {
      for (final f in files.take(left)) {
        final bytes = await f.readAsBytes();
        final ext = f.name.contains('.') ? f.name.split('.').last : 'jpg';
        final url = await repo.uploadPhoto(bytes, ext);
        _fresh.add(url);
        if (mounted) setState(() => _d.photos = [..._d.photos, url]);
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('mk_photo_failed'))));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  void _removePhoto(String url) {
    setState(() => _d.photos = [..._d.photos]..remove(url));
    if (_fresh.remove(url)) ref.read(marketRepositoryProvider).removePhoto(url);
  }

  Future<void> _pickCity(AppStrings s, String lang) async {
    final p = await showModalBottomSheet<PickedPlace>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => CityPickerSheet(languageCode: lang, strings: s, title: s.t('mk_city')),
    );
    if (p == null || !mounted) return;
    setState(() {
      _d
        ..city = p.city
        ..country = p.country
        ..lat = null
        ..lng = null
        ..locationExact = false;
    });
    // Show that city on the map; the seller can then mark the exact place.
    final c = await ref.read(geoServiceProvider).geocode([p.city, p.country].join(', '));
    if (c == null || !mounted) return;
    setState(() => _cityCentre = c);
    try {
      _mapCtrl.move(c, 11);
    } catch (_) {}
  }

  void _markPlace(LatLng p) => setState(() => _d
    ..lat = p.latitude
    ..lng = p.longitude
    ..locationExact = true);

  Future<void> _useGps(AppStrings s) async {
    setState(() => _locating = true);
    final p = await ref.read(userLocationProvider.notifier).locate(allowApprox: false);
    if (!mounted) return;
    setState(() => _locating = false);
    if (p == null) {
      final why = gpsMessageKey(ref.read(userLocationProvider).state) ?? 'svc_gps_failed';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t(why))));
      return;
    }
    _markPlace(p);
    try {
      _mapCtrl.move(p, 15);
    } catch (_) {}
  }

  /// Map under the city: tap = where the truck stands (buyers get
  /// directions to it). Without a mark the city centre is used.
  Widget _placeMap(AppStrings s) {
    final marked = _d.locationExact && _d.lat != null && _d.lng != null ? LatLng(_d.lat!, _d.lng!) : null;
    final centre = marked ?? (_d.lat != null && _d.lng != null ? LatLng(_d.lat!, _d.lng!) : _cityCentre);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
          child: Text(s.t(marked == null ? 'mk_place_hint_empty' : 'mk_place_hint'),
              style: TextStyle(fontSize: 12, color: AppColors.textSoft)),
        ),
        TextButton.icon(
          key: const ValueKey('mk-place-gps'),
          onPressed: _locating ? null : () => _useGps(s),
          icon: _locating
              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.my_location, size: 18),
          label: Text(s.t('mk_place_here')),
        ),
      ]),
      ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: 220,
          child: FlutterMap(
            key: const ValueKey('mk-place-map'),
            mapController: _mapCtrl,
            options: MapOptions(
              initialCenter: centre ?? const LatLng(40.4093, 49.8671),
              initialZoom: marked != null ? 15 : (centre != null ? 11 : 6),
              backgroundColor: AppColors.hero,
              interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
              onTap: (_, p) => _markPlace(p),
            ),
            children: [
              const AppTileLayer(),
              if (marked != null)
                MarkerLayer(markers: [
                  Marker(
                    point: marked,
                    width: 44,
                    height: 44,
                    alignment: Alignment.topCenter,
                    child: Icon(Icons.location_on, color: AppColors.danger, size: 44),
                  ),
                ]),
            ],
          ),
        ),
      ),
      if (marked != null)
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => setState(() => _d
              ..lat = null
              ..lng = null
              ..locationExact = false),
            child: Text(s.t('mk_place_clear')),
          ),
        ),
    ]);
  }

  Future<void> _save(AppStrings s, {required bool publish}) async {
    if (_busy || _left) return; // a double tap never saves twice
    _collect();
    if (publish) {
      final missing = _d.missingForPublish();
      if (missing.isNotEmpty) {
        setState(() {
          _step = _stepOf(missing.first);
          _error = missing.first;
        });
        return;
      }
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // City → approximate map point (city centre), once.
      if (_d.lat == null && (_d.city ?? '').isNotEmpty) {
        final p = await ref.read(geoServiceProvider).geocode([_d.city, _d.country].whereType<String>().join(', '));
        _d
          ..lat = p?.latitude
          ..lng = p?.longitude;
      }
      final saved = await ref.read(marketRepositoryProvider).save(_d, id: _orig?.id, publish: publish, current: _orig?.status);
      // Photos taken out of a saved ad: delete the files now.
      for (final url in _orig?.photos ?? const <String>[]) {
        if (!_d.photos.contains(url)) ref.read(marketRepositoryProvider).removePhoto(url);
      }
      _fresh.clear();
      ref.invalidate(myMarketListingsProvider);
      ref.invalidate(marketListingProvider(saved.id));
      ref.invalidate(marketFeedProvider);
      if (!mounted) return;
      final msg = !publish ? 'mk_saved_draft' : (saved.status == MarketStatus.pending ? 'mk_sent_review' : 'mk_published');
      if (publish && _orig == null) {
        // A new ad: straight back to TIR Bazarı with a clear green notice
        // (owner, 07.11.2026).
        _left = true;
        showPublishedNotice(context, s.t(saved.status == MarketStatus.pending ? msg : 'pub_market_done'));
        context.go('/market');
        return;
      }
      // Edited / a draft kept: back where it was opened from (the ad page,
      // Elanlarım), which reads the refreshed ad; opened from a link: the
      // ad's page (published) or Elanlarım (draft).
      _left = true;
      leaveAfterSave(context,
          fallback: publish && saved.status == MarketStatus.active ? '/market/l/${saved.id}' : '/market/mine',
          notice: s.t(msg));
    } catch (_) {
      if (mounted) setState(() => _error = 'mk_save_failed');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final lang = ref.watch(currentLocaleProvider).languageCode;
    final brands = marketBrands(_d.category);
    final models = marketModels(_d.category, _d.brand);
    final sections = <Widget>[
      _Section(n: 1, title: s.t('mk_s_category'), child: MarketKindPicker(
                    s: s,
                    selected: _kindChosen || _editing ? marketKindOf(_d.category, _d.bodyType) : null,
                    fallbackLabel: _editing ? s.t(_d.category.labelKey) : null,
                    onPick: (k) {
                      setState(() {
                        if (_d.category != k.category) {
                          _d
                            ..brand = null
                            ..model = null;
                          _brandOther = marketBrands(k.category).isEmpty;
                          _modelOther = _brandOther;
                        }
                        _d
                          ..category = k.category
                          ..bodyType = k.bodyType;
                        if (!k.hasVolume) _d.bodyVolumeM3 = null;
                        _kindChosen = true;
                        _error = null;
                      });
                      _goStep(1);
                    },
                  )),
      _Section(n: 2, title: s.t('mk_s_brand'), child: Column(children: [
                    Row(children: [
                      Expanded(
                        child: _brandOther || brands.isEmpty
                            ? TextField(controller: _brand, decoration: InputDecoration(labelText: s.t('mk_brand')))
                            // A full page with search + logos (owner,
                            // 12.12.2026), not a half-screen menu.
                            : _BrandField(
                                label: s.t('mk_brand'),
                                value: brands.contains(_d.brand) ? _d.brand : null,
                                onTap: () async {
                                  final v = await openMarketBrandChoice(context,
                                      s: s, brands: brands, current: _d.brand);
                                  if (v == null || !mounted) return;
                                  setState(() {
                                  if (v == _other) {
                                    _brandOther = true;
                                    _modelOther = true;
                                    _d.brand = null;
                                  } else {
                                    _d
                                      ..brand = v
                                      ..model = null;
                                    _modelOther = marketModels(_d.category, v).isEmpty;
                                  }
                                  });
                                },
                              ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _modelOther || models.isEmpty
                            ? TextField(controller: _model, decoration: InputDecoration(labelText: s.t('mk_model')))
                            : _Drop<String>(
                                label: s.t('mk_model'),
                                value: models.contains(_d.model) ? _d.model : null,
                                items: {for (final m in models) m: m, _other: s.t('mk_other')},
                                onChanged: (v) => setState(() {
                                  if (v == _other) {
                                    _modelOther = true;
                                    _d.model = null;
                                  } else {
                                    _d.model = v;
                                  }
                                }),
                              ),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    // The turning wheel (owner, 06.12.2026): picked, never typed.
                    MarketYearField(
                      key: const ValueKey('mk-form-year'),
                      s: s,
                      label: s.t('mk_year'),
                      value: _d.year,
                      allowAll: false,
                      decoration: InputDecoration(labelText: s.t('mk_year'), suffixIcon: const Icon(Icons.expand_more)),
                      onChanged: (v) => setState(() => _d.year = v),
                    ),
                    // In stock (default) or brought on order (owner, 25.10.2026).
                    _label(s.t('mk_availability')),
                    Align(alignment: Alignment.centerLeft, child: Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final a in kMarketAvailability)
                        ChoiceChip(
                          key: ValueKey('mk-avail-$a'),
                          label: Text(s.t('mk_avail_$a')),
                          selected: _d.onOrder == (a == 'on_order'),
                          onSelected: (_) => setState(() => _d.onOrder = a == 'on_order'),
                        ),
                    ])),
                  ])),
      _Section(n: 3, title: s.t('mk_s_tech'), child: Column(children: [
                    // A dump body: its volume in m³ (owner, 30.11.2026, 0140).
                    if (_d.bodyType == 'dump') ...[
                      _label(s.t('mk_volume')),
                      Align(alignment: Alignment.centerLeft, child: Wrap(spacing: 6, runSpacing: 6, children: [
                        for (final v in kMarketBodyVolumes)
                          ChoiceChip(
                            key: ValueKey('mk-vol-$v'),
                            label: Text('$v m³'),
                            selected: _d.bodyVolumeM3 == v,
                            onSelected: (on) => setState(() => _d.bodyVolumeM3 = on ? v : null),
                          ),
                      ])),
                    ],
                    // A trailer has no engine (owner, 30.11.2026, 0139):
                    // "Yeni / İşlənmiş" instead of mileage … fuel.
                    if (!marketHasEngine(_d.category)) ...[
                      _label(s.t('mk_item_cond')),
                      Align(alignment: Alignment.centerLeft, child: Wrap(spacing: 6, runSpacing: 6, children: [
                        for (final c in kMarketItemConditions)
                          ChoiceChip(
                            key: ValueKey('mk-cond-$c'),
                            label: Text(s.t('mk_cond_$c')),
                            selected: _d.itemCondition == c,
                            onSelected: (on) => setState(() => _d.itemCondition = on ? c : null),
                          ),
                      ])),
                    ] else ...[
                    Row(children: [
                      Expanded(child: _num(_km, s.t('mk_mileage'))),
                      const SizedBox(width: 8),
                      Expanded(child: _num(_engine, s.t('mk_engine'), decimal: true)),
                    ]),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(child: _num(_power, s.t('mk_power'))),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _Drop<String>(
                          label: s.t('mk_fuel_short'),
                          value: _d.fuel,
                          items: {for (final f in kMarketFuels) f: s.t('mk_fuel_$f')},
                          onChanged: (v) => setState(() => _d.fuel = v),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    _Drop<String>(
                      label: s.t('mk_gearbox'),
                      value: _d.gearbox,
                      items: {for (final g in kMarketGearboxes) g: s.t('mk_gear_$g')},
                      onChanged: (v) => setState(() => _d.gearbox = v),
                    ),
                    ],
                    // Wheel formula, equipment, damage (owner, 25.10.2026):
                    // not required; a second tap on a chosen one clears it.
                    if (marketHasAxleFormula(_d.category)) ...[
                      _label(s.t('mk_axle_formula')),
                      Align(alignment: Alignment.centerLeft, child: Wrap(spacing: 6, runSpacing: 6, children: [
                        for (final a in kMarketAxleFormulas)
                          ChoiceChip(
                            key: ValueKey('mk-axle-$a'),
                            label: Text(a),
                            selected: _d.axleFormula == a,
                            onSelected: (on) => setState(() => _d.axleFormula = on ? a : null),
                          ),
                      ])),
                    ],
                    _label(s.t('mk_equipment')),
                    Align(alignment: Alignment.centerLeft, child: Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final e in kMarketEquipment)
                        FilterChip(
                          key: ValueKey('mk-eq-$e'),
                          label: Text(s.t('mk_eq_$e')),
                          selected: _d.equipment.contains(e),
                          onSelected: (on) => setState(() => on ? _d.equipment.add(e) : _d.equipment.remove(e)),
                        ),
                    ])),
                    _label(s.t('mk_condition')),
                    Align(alignment: Alignment.centerLeft, child: Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final d in const [false, true])
                        ChoiceChip(
                          key: ValueKey('mk-damage-$d'),
                          label: Text(s.t(d ? 'mk_damage_yes' : 'mk_damage_no')),
                          selected: _d.damaged == d,
                          onSelected: (on) => setState(() => _d.damaged = on ? d : null),
                        ),
                    ])),
                  ])),
      _Section(n: 4, title: s.t('mk_s_price'), child: Column(children: [
                    Row(children: [
                    Expanded(flex: 3, child: _num(_price, s.t('mk_price'))),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: _Drop<String>(
                        label: s.t('mk_currency'),
                        value: _d.currency,
                        items: {for (final c in cargoCurrencyChoices(_d.currency)) c: c},
                        onChanged: (v) => setState(() => _d.currency = v ?? kDefaultCargoCurrency),
                      ),
                    ),
                  ]),
                    const SizedBox(height: 8),
                    // Barter / sale with interest (owner, 30.11.2026, 0140).
                    _DealSwitch(
                      key: const ValueKey('mk-barter'),
                      color: AppColors.online,
                      icon: Icons.swap_horiz,
                      label: s.t('mk_barter'),
                      value: _d.barter,
                      onChanged: (v) => setState(() => _d.barter = v),
                    ),
                    _DealSwitch(
                      key: const ValueKey('mk-credit'),
                      color: AppColors.promoVip,
                      icon: Icons.percent,
                      label: s.t('mk_credit'),
                      value: _d.credit,
                      onChanged: (v) => setState(() => _d.credit = v),
                    ),
                  ])),
      _Section(n: 5, title: s.t('mk_s_location'), child: Column(children: [
                    InkWell(
                      onTap: () => _pickCity(s, lang),
                      borderRadius: BorderRadius.circular(12),
                      child: InputDecorator(
                        decoration: InputDecoration(labelText: s.t('mk_city'), suffixIcon: const Icon(Icons.expand_more)),
                        child: Text(
                          (_d.city ?? '').isEmpty
                              ? s.t('mk_pick_city')
                              : [PickedPlace.fromStored(_d.city!, _d.country ?? '').flag,
                                 PickedPlace.fromStored(_d.city!, _d.country ?? '').cityLabel(lang),
                                 if ((_d.country ?? '').isNotEmpty) '· ${PickedPlace.fromStored(_d.city!, _d.country!).countryLabel(lang)}'].join(' ').trim(),
                        ),
                      ),
                    ),
                    _placeMap(s),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [LengthLimitingTextInputFormatter(30)],
                      decoration: InputDecoration(labelText: s.t('mk_phone'), prefixIcon: const Icon(Icons.phone_outlined)),
                    ),
                  ])),
      _Section(
                    n: 6,
                    title: s.t('mk_s_photos'),
                    trailing: Text('${_d.photos.length} / $kMarketMaxPhotos', style: TextStyle(color: AppColors.textSoft)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      ReorderTileGrid(
                        ids: _d.photos,
                        tileSize: 92,
                        onReorder: (ids) => setState(() => _d.photos = ids),
                        tileBuilder: (url) => Stack(fit: StackFit.expand, children: [
                          ClipRRect(borderRadius: BorderRadius.circular(10), child: MarketPhoto(url: url)),
                          if (_d.photos.first == url)
                            Positioned(
                              left: 4,
                              bottom: 4,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(color: AppColors.accentFill, borderRadius: BorderRadius.circular(8)),
                                child: Text(s.t('mk_cover'), style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w500)),
                              ),
                            ),
                          Positioned(
                            right: 2,
                            top: 2,
                            child: GestureDetector(
                              onTap: () => _removePhoto(url),
                              child: const CircleAvatar(radius: 12, backgroundColor: Colors.black87, child: Icon(Icons.close, size: 15, color: Colors.white)),
                            ),
                          ),
                        ]),
                        trailing: _d.photos.length >= kMarketMaxPhotos
                            ? null
                            : InkWell(
                                key: const ValueKey('mk-add-photo'),
                                onTap: _uploading ? null : () => _addPhotos(s),
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  width: 92,
                                  height: 92,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: AppColors.line, width: 1.5),
                                  ),
                                  alignment: Alignment.center,
                                  child: _uploading
                                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                                      : Column(mainAxisSize: MainAxisSize.min, children: [
                                          Icon(Icons.add, color: AppColors.accent, size: 30),
                                          Text(s.t('mk_add_photo'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 11)),
                                        ]),
                                ),
                              ),
                      ),
                      const SizedBox(height: 6),
                      Text(s.t('mk_photos_hint'), style: TextStyle(color: AppColors.textSoft, fontSize: 11.5)),
                    ]),
                  ),
      _Section(n: 7, title: s.t('mk_s_description'), child: TextField(
                    controller: _desc,
                    maxLines: 5,
                    minLines: 3,
                    inputFormatters: [LengthLimitingTextInputFormatter(kMarketMaxDescription)],
                    decoration: InputDecoration(
                      hintText: s.t('mk_description_hint'),
                      counterText: '${_desc.text.length}/$kMarketMaxDescription',
                    ),
                  )),
    ];
    return PopScope(
      // Back = the step before (owner, 30.11.2026: "səhifələr basıldıqca
      // digərinə keçsin"); on the first step it leaves the form.
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _goStep(_step - 1);
          return;
        }
        // Leaving without saving: drop the photos uploaded just now.
        if (didPop) {
          for (final url in _fresh) {
            ref.read(marketRepositoryProvider).removePhoto(url);
          }
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.t(_editing ? 'mk_edit_title' : 'mk_new_title')),
          actions: [
            TextButton.icon(
              key: const ValueKey('mk-save-draft'),
              onPressed: _busy || _uploading || !_loaded || _missing ? null : () => _save(s, publish: false),
              icon: Icon(Icons.save_outlined, color: AppColors.accent),
              label: Text(s.t('mk_save'), style: TextStyle(color: AppColors.accent, fontWeight: FontWeight.w500)),
            ),
          ],
        ),
        body: !_loaded
            ? const Center(child: CircularProgressIndicator())
            : _missing
                ? Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(s.t(_error ?? 'mk_not_found'), style: TextStyle(color: AppColors.textSoft)),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () {
                          setState(() => _loaded = false);
                          _load();
                        },
                        child: Text(s.t('common_try_again')),
                      ),
                    ]),
                  )
                : Column(children: [
                    _StepHeader(s: s, step: _step, total: _steps, title: s.t(_stepTitles[_step])),
                    Expanded(
                      child: ListView(
                        key: ValueKey('mk-step-$_step'),
                        padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                        children: [
                          if (_step == 0 && _orig?.status == MarketStatus.rejected && (_orig?.adminNote ?? '').isNotEmpty)
                            _Note(text: '${s.t('mk_rejected_note')}: ${_orig!.adminNote}'),
                          sections[_step],
                          if (_error != null) ...[
                            const SizedBox(height: 4),
                            Text(s.t(_error!), key: const ValueKey('mk-step-error'), style: TextStyle(color: AppColors.danger)),
                          ],
                          if (_step == _steps - 1) ...[
                            const SizedBox(height: 8),
                            Text(s.t(_orig?.status == MarketStatus.inactive ? 'mk_review_note' : 'mk_publish_note'),
                                textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSoft, fontSize: 12)),
                          ],
                        ],
                      ),
                    ),
                    _StepBar(
                      s: s,
                      step: _step,
                      total: _steps,
                      busy: _busy || _uploading,
                      onBack: _step == 0 ? null : () => _goStep(_step - 1),
                      onNext: () => _next(s),
                    ),
                  ]),
      ),
    );
  }

  /// Small heading over a row of chips.
  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 6),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w400, color: AppColors.textSoft)),
        ),
      );

  Widget _num(TextEditingController c, String label, {bool decimal = false}) => TextField(
        controller: c,
        keyboardType: TextInputType.numberWithOptions(decimal: decimal),
        decoration: InputDecoration(labelText: label),
      );
}

/// Numbered card (orange circle) like Şəkil 3.
class _Section extends StatelessWidget {
  final int n;
  final String title;
  final Widget child;
  final Widget? trailing;
  const _Section({required this.n, required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          CircleAvatar(
            radius: 13,
            backgroundColor: AppColors.accentFill,
            child: Text('$n', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500, fontSize: 13)),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16))),
          if (trailing != null) trailing!,
        ]),
        const SizedBox(height: 12),
        child,
      ]),
    );
  }
}

class _Drop<T> extends StatelessWidget {
  final String label;
  final T? value;
  final Map<T, String> items;
  final ValueChanged<T?> onChanged;
  const _Drop({required this.label, required this.value, required this.items, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<T>(
      key: ValueKey('$label-$value'),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [for (final e in items.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
      onChanged: onChanged,
    );
  }
}

class _Note extends StatelessWidget {
  final String text;
  const _Note({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.urgentBg, borderRadius: BorderRadius.circular(12)),
      child: Text(text, style: TextStyle(color: AppColors.urgentFg)),
    );
  }
}

/// "Addım 2 / 7" + the step's name + a bar of how far the form is.
class _StepHeader extends StatelessWidget {
  final AppStrings s;
  final int step, total;
  final String title;
  const _StepHeader({required this.s, required this.step, required this.total, required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const ValueKey('mk-step-header'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(s.t('mk_step').replaceAll('{n}', '${step + 1}').replaceAll('{total}', '$total'),
              style: TextStyle(color: AppColors.accent, fontWeight: FontWeight.w500, fontSize: 13)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textSoft, fontSize: 13)),
          ),
        ]),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: (step + 1) / total,
            minHeight: 5,
            color: AppColors.accentFill,
            backgroundColor: AppColors.line,
          ),
        ),
      ]),
    );
  }
}

/// Geri · Növbəti (the last step: "Elanı dərc et").
class _StepBar extends StatelessWidget {
  final AppStrings s;
  final int step, total;
  final bool busy;
  final VoidCallback? onBack;
  final VoidCallback onNext;
  const _StepBar({required this.s, required this.step, required this.total, required this.busy, required this.onBack, required this.onNext});

  @override
  Widget build(BuildContext context) {
    final last = step == total - 1;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(color: AppColors.hero, border: Border(top: BorderSide(color: AppColors.line))),
        child: Row(children: [
          if (onBack != null) ...[
            Expanded(
              flex: 2,
              child: OutlinedButton.icon(
                key: const ValueKey('mk-step-back'),
                onPressed: busy ? null : onBack,
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                icon: const Icon(Icons.arrow_back, size: 18),
                label: Text(s.t('job_wz_back'), maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            flex: 3,
            child: FilledButton.icon(
              key: ValueKey(last ? 'mk-publish' : 'mk-step-next'),
              onPressed: busy ? null : onNext,
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
              icon: busy && last
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Icon(last ? Icons.send : Icons.arrow_forward, size: 18),
              label: Text(s.t(last ? 'mk_publish' : 'job_wz_next'), maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w500)),
            ),
          ),
        ]),
      ),
    );
  }
}

/// "Barter mümkündür" / "Faizlə (kreditlə) satış": a round coloured icon,
/// the words and a switch (owner's approved design, 30.11.2026).
class _DealSwitch extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _DealSwitch({super.key, required this.color, required this.icon, required this.label, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          CircleAvatar(radius: 15, backgroundColor: color, child: Icon(icon, size: 17, color: Colors.white)),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 15))),
          Switch(value: value, onChanged: onChanged),
        ]),
      ),
    );
  }
}

/// The sale form's Marka field: closed, a tap opens the full Marka page;
/// the chosen brand with its logo.
class _BrandField extends StatelessWidget {
  final String label;
  final String? value;
  final VoidCallback onTap;
  const _BrandField({required this.label, required this.value, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const ValueKey('mk-form-brand'),
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: InputDecorator(
        isEmpty: value == null,
        decoration: InputDecoration(labelText: label, suffixIcon: const Icon(Icons.expand_more)),
        child: value == null
            ? null
            : Row(children: [
                BrandBadge(value!, size: 24),
                const SizedBox(width: 8),
                Expanded(child: Text(value!, maxLines: 1, overflow: TextOverflow.ellipsis)),
              ]),
      ),
    );
  }
}
