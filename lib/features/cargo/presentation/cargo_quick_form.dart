import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/autofix/autofix.dart';
import '../../../core/constants/currencies.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/localization/locale_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/city_picker.dart';
import '../../../models/cargo_model.dart';
import '../../auth/presentation/providers/auth_providers.dart';
import '../domain/cargo_categories.dart';
import '../data/cargo_media_repository.dart';
import '../domain/cargo_pictures.dart';
import '../../../core/utils/phone_utils.dart';
import '../domain/truck_types.dart';
import '../../../core/widgets/published_notice.dart';
import '../../../core/router/after_save.dart';
import 'widgets/cargo_category_bar.dart';
import 'widgets/cargo_picture_field.dart';
import 'providers/cargo_media_providers.dart';
import 'providers/cargo_providers.dart';
import 'providers/cargo_feed_pager.dart';

/// Quick "post a load" form, built for speed on a phone: countries and
/// weight are picked with one tap (chips), only city + price are typed.
/// Everything else is optional and folded under "More details".
/// With [editCargoId] the same form edits an existing load.
class CargoQuickForm extends ConsumerStatefulWidget {
  final String? editCargoId;
  const CargoQuickForm({super.key, this.editCargoId});

  @override
  ConsumerState<CargoQuickForm> createState() => _CargoQuickFormState();
}

class _CargoQuickFormState extends ConsumerState<CargoQuickForm> {
  static const _tonOptions = [1.0, 3.0, 5.0, 10.0, 15.0, 20.0, 22.0, 25.0, 30.0];

  final _formKey = GlobalKey<FormState>();
  final _priceCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _customTonsCtrl = TextEditingController();
  final _cargoTypeCtrl = TextEditingController();
  final _palletCtrl = TextEditingController();
  // "Digər": a truck type typed by the owner.
  final _truckOtherCtrl = TextEditingController();
  // Advance amount (0046); the other payment ways are only ticked (0047).
  final _advanceCtrl = TextEditingController();
  // Optional contact number of this load (0060); empty = registered phone.
  final _altPhoneCtrl = TextEditingController();
  String? _altPhoneSaved;
  // Prostoy is optional (owner, 07.11.2026): nothing chosen = not shown.
  int? _freeWait;
  // Ticked payment ways: advance (its box opens), cash, delivery, bank.
  final Set<String> _payOn = {};

  // Route ends: city + its country, chosen together in one sheet.
  PickedPlace? _from;
  PickedPlace? _to;
  // In edit mode an end the user didn't touch keeps its stored text
  // exactly (and its saved exact point / distance).
  bool _fromTouched = false;
  bool _toTouched = false;
  double? _tons;
  bool _customTons = false;
  String? _truck;
  bool _truckOther = false;
  // Big / small load and QRUPAJ (0055); a groupage load is always small.
  String? _size;
  bool _groupage = false;
  // Card picture (0058): a template or an own photo; not required.
  // Up to 6 pictures, main first (0060).
  List<String> _images = const [];
  // Own photos uploaded in this session (deleted again if not kept).
  final List<String> _uploaded = [];
  bool _saved = false;
  DateTime? _pickupDate;
  String _currency = kDefaultCargoCurrency;

  CargoModel? _original;
  bool _loaded = false;
  bool _submitting = false;

  /// Saved and on the way back: a second tap creates nothing (owner, 09.11.2026).
  bool _left = false;
  String? _error;

  bool get _isEdit => widget.editCargoId != null;

  late final CargoMediaRepository _media;

  @override
  void initState() {
    super.initState();
    _media = ref.read(cargoMediaRepositoryProvider);
  }

  @override
  void dispose() {
    // Leaving without saving (or a photo replaced before saving): its
    // uploaded files are deleted again; the load is not touched.
    // (_media is taken in initState: ref must not be read in dispose.)
    final keep = _saved ? _images : (_original?.pictures ?? const <String>[]);
    for (final url in _uploaded) {
      if (!keep.contains(url)) _media.removeOwn(url);
    }
    for (final c in [
      _priceCtrl,
      _noteCtrl,
      _customTonsCtrl,
      _cargoTypeCtrl,
      _palletCtrl,
      _truckOtherCtrl,
      _advanceCtrl,
      _altPhoneCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  /// 1850 → "1850", 1850.5 → "1850.5", 1.25 → "1.25".
  static String _plain(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(3).replaceFirst(RegExp(r'0+$'), '');

  void _prefill(CargoModel c) {
    _original = c;
    _from = PickedPlace.fromStored(c.pickupCity, c.pickupCountry);
    _to = PickedPlace.fromStored(c.destinationCity, c.destinationCountry);
    // Kept exactly: editing must not round a price or weight the owner
    // did not touch (1850.5 became 1851, 1.25 t became 1.3 t).
    _priceCtrl.text = _plain(c.offeredPrice);
    _currency = cargoCurrencyOrDefault(c.currency);
    _noteCtrl.text = c.description ?? '';
    _cargoTypeCtrl.text = c.cargoType ?? '';
    _palletCtrl.text = c.palletCount?.toString() ?? '';
    final t = c.weightKg / 1000;
    if (_tonOptions.contains(t)) {
      _tons = t;
    } else {
      _customTons = true;
      _customTonsCtrl.text = _plain(t);
    }
    final tt = (c.truckType ?? '').trim();
    // One choice at a time (owner, 23.12.2026): a groupage load shows only
    // QRUPAJ, also an older one saved with a truck type.
    if (c.groupage) {
      _groupage = true;
    } else if (kTruckTypes.contains(tt)) {
      _truck = tt;
    } else if (tt.isNotEmpty) {
      _truckOther = true;
      _truckOtherCtrl.text = tt;
    }
    _size = c.loadSize;
    _images = c.pictures;
    // The load's own contact number (owner only, 0060): filled in when
    // it arrives; never overwrites what the owner typed meanwhile.
    _media.contactPhone(c.id).then((p) {
      if (!mounted || p == null) return;
      _altPhoneSaved = p;
      if (_altPhoneCtrl.text.trim().isEmpty) setState(() => _altPhoneCtrl.text = p);
    });
    _pickupDate = c.pickupDate;
    String amount(double? v) => v == null ? '' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2));
    _advanceCtrl.text = amount(c.payAdvance);
    _payOn
      ..clear()
      ..addAll([
        if (c.payAdvance != null) 'advance',
        if (c.cashTicked) 'cash',
        if (c.payOnDelivery) 'delivery',
        if (c.bankTicked) 'bank',
      ]);
    _freeWait = kFreeWaitChoices.contains(c.freeWaitHours) ? c.freeWaitHours : null;
    _loaded = true;
  }

  Future<void> _pickCity({required bool from}) async {
    final lang = ref.read(currentLocaleProvider).languageCode;
    final strings = ref.read(stringsProvider);
    final picked = await showModalBottomSheet<PickedPlace>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => CityPickerSheet(
        languageCode: lang,
        strings: strings,
        title: strings.t(from ? 'route_from' : 'route_to'),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (from) {
        _from = picked;
        _fromTouched = true;
      } else {
        _to = picked;
        _toTouched = true;
      }
    });
  }

  void _swap() {
    setState(() {
      final f = _from;
      _from = _to;
      _to = f;
      final t = _fromTouched;
      _fromTouched = _toTouched || _from != null;
      _toTouched = t || _to != null;
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final current = _pickupDate;
    final picked = await showDatePicker(
      context: context,
      // A load whose date has passed (edit) starts at today: a past
      // loading date would take it off the Loads page at once.
      initialDate: current == null || current.isBefore(today) ? today : current,
      firstDate: today,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _pickupDate = picked);
  }

  double? get _weightTons {
    if (_customTons) return double.tryParse(_customTonsCtrl.text.trim().replaceAll(',', '.'));
    return _tons;
  }

  Future<void> _submit() async {
    if (_submitting || _left) return; // a double tap never saves twice
    final strings = ref.read(stringsProvider);
    final o0 = _original;
    // Untouched ends in edit mode keep exactly what was stored.
    final fromValue = (o0 != null && !_fromTouched) ? o0.pickupCountry : (_from?.country ?? '');
    final toValue = (o0 != null && !_toTouched) ? o0.destinationCountry : (_to?.country ?? '');
    final fromCity = (o0 != null && !_fromTouched) ? o0.pickupCity : (_from?.city ?? '');
    final toCity = (o0 != null && !_toTouched) ? o0.destinationCity : (_to?.city ?? '');
    final tons = _weightTons;
    String? problem;
    if (fromValue.isEmpty || toValue.isEmpty || fromCity.trim().isEmpty || toCity.trim().isEmpty) {
      problem = strings.t('quick_err_route');
    }
    if (problem == null && (tons == null || tons <= 0)) problem = strings.t('quick_err_weight');
    if (problem == null && _pickupDate == null) problem = strings.t('quick_err_date');
    final formOk = _formKey.currentState!.validate();
    if (problem != null || !formOk) {
      setState(() => _error = problem ?? strings.t('quick_err_fields'));
      return;
    }
    final user = ref.read(currentUserProvider);
    if (user == null) return;

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final o = _original;
      // If a route end moved, its saved exact point and distance are stale.
      final pickupChanged = o == null || o.pickupCountry != fromValue || o.pickupCity != fromCity;
      final destChanged = o == null || o.destinationCountry != toValue || o.destinationCity != toCity;
      final cargo = CargoModel(
        id: o?.id ?? '',
        ownerId: o?.ownerId ?? user.id,
        companyId: o?.companyId,
        pickupCountry: fromValue,
        pickupCity: fromCity.trim(),
        pickupAddress: o?.pickupAddress,
        pickupLatitude: pickupChanged ? null : o?.pickupLatitude,
        pickupLongitude: pickupChanged ? null : o?.pickupLongitude,
        destinationCountry: toValue,
        destinationCity: toCity.trim(),
        destinationAddress: o?.destinationAddress,
        destinationLatitude: destChanged ? null : o?.destinationLatitude,
        destinationLongitude: destChanged ? null : o?.destinationLongitude,
        cargoType: _cargoTypeCtrl.text.trim().isEmpty ? null : _cargoTypeCtrl.text.trim(),
        weightKg: tons! * 1000,
        // Volume is no longer asked (owner, 20.10.2026: pallets instead);
        // an old load keeps its saved volume.
        volumeM3: o?.volumeM3,
        palletCount: int.tryParse(_palletCtrl.text.trim()),
        // QRUPAJ has no truck type of its own; an older groupage load keeps
        // what was stored with it.
        truckType: _groupage
            ? ((o?.groupage ?? false) ? o?.truckType : null)
            : _truckOther
            ? (_truckOtherCtrl.text.trim().isEmpty ? null : _truckOtherCtrl.text.trim())
            : (_truck ?? o?.truckType),
        pickupDate: _pickupDate!,
        deliveryDeadline: o?.deliveryDeadline,
        offeredPrice: double.parse(_priceCtrl.text.trim().replaceAll(',', '.')),
        currency: _currency, // chosen next to the price (USD by default)
        description: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
        distanceKm: (pickupChanged || destChanged) ? null : o?.distanceKm,
        status: o?.status ?? 'new',
        // Checked by the form validator above (positive or empty).
        payAdvance: _payOn.contains('advance') ? parsePaymentAmount(_advanceCtrl.text) : null,
        // Cash / bank have no amount any more (owner, 21.10.2026); an
        // amount saved earlier stays while the way stays ticked.
        payCash: _payOn.contains('cash') ? o?.payCash : null,
        payBank: _payOn.contains('bank') ? o?.payBank : null,
        payCashOn: _payOn.contains('cash'),
        payOnDelivery: _payOn.contains('delivery'),
        payBankOn: _payOn.contains('bank'),
        freeWaitHours: _freeWait,
        loadSize: effectiveLoadSize(groupage: _groupage, picked: _size),
        groupage: _groupage,
        imageUrl: _images.isEmpty ? null : _images.first,
        imageUrls: _images,
      );

      final repo = ref.read(cargoRepositoryProvider);
      // Taken before the awaits: the page may be closed meanwhile, and
      // "ref" of a closed page throws (the lists then stayed stale).
      final container = ProviderScope.containerOf(context, listen: false);
      String id;
      if (o == null) {
        id = (await repo.create(cargo)).id;
      } else {
        await repo.update(cargo);
        id = o.id;
        container.invalidate(cargoDetailProvider(id));
        // The owner's previous own photos that are not used any more.
        for (final old in o.pictures) {
          if (!_images.contains(old) && !_uploaded.contains(old)) _media.removeOwn(old);
        }
      }
      _saved = true;
      // Optional contact number (0060), only when it changed. The load is
      // already saved; a refusal here only says so.
      final alt = normalizePhone(_altPhoneCtrl.text);
      if (alt != _altPhoneSaved) {
        try {
          await _media.setContactPhone(id, alt);
          _altPhoneSaved = alt;
        } catch (_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(strings.t('cargo_alt_phone_not_saved'))));
          }
        }
      }
      container.invalidate(marketplaceProvider);
      container.invalidate(cargoFeedPagerProvider);
      container.invalidate(myCargoProvider);
      if (!mounted) return;
      if (o == null) {
        // A new load: straight back to Yüklər with a clear green notice
        // (owner, 07.11.2026). go, not pop: opened from "Yüklərim" (a page
        // above the tabs) it would otherwise stay hidden behind it.
        _left = true;
        showPublishedNotice(context, strings.t('pub_cargo_done'));
        context.go('/cargo');
        return;
      }
      // Edited: back where it was opened from (the load page / Yüklərim),
      // which reads the refreshed load; opened on its own (iPhone reloads
      // the page after the photo picker) — the saved load's page.
      _left = true;
      leaveAfterSave(context, fallback: '/cargo/$id', notice: strings.t('quick_saved'));
    } on AppException catch (e) {
      if (mounted) setState(() => _error = strings.error(e.code));
    } catch (e, st) {
      AutoFix.instance.capture(e, st, source: 'cargo.save');
      if (!mounted) return;
      setState(() => _error = strings.t('error_generic'));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Widget _loadTypePicker(AppStrings strings) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        for (final t in kCategoryTruckTypes) ...[
          Expanded(
            child: CargoTypeTile(
              key: ValueKey('form-cat-$t'),
              code: t,
              label: strings.t('cat_$t'),
              height: 70,
              selected: !_truckOther && _truck == t,
              onTap: () => setState(() {
                _truck = _truck == t && !_truckOther ? null : t;
                _truckOther = false;
                _groupage = false;
              }),
            ),
          ),
          const SizedBox(width: 6),
        ],
        // QRUPAJ: a load category on its own (not a truck type); it and the
        // truck types take each other off (owner, 23.12.2026).
        Expanded(
          child: CargoTypeTile(
            key: const ValueKey('form-cat-groupage'),
            code: 'groupage',
            label: strings.t('cat_groupage'),
            height: 70,
            selected: _groupage,
            onTap: () => setState(() {
              _groupage = !_groupage;
              _truck = null;
              _truckOther = false;
            }),
          ),
        ),
      ]),
      const SizedBox(height: 10),
      Text(strings.t('cat_other_types'), style: TextStyle(fontSize: 12, color: AppColors.textSoft)),
      const SizedBox(height: 6),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final t in kTruckTypes.where((t) => !kCategoryTruckTypes.contains(t)))
          ChoiceChip(
            label: Text(strings.t('truck_$t')),
            selected: !_truckOther && _truck == t,
            onSelected: (sel) => setState(() {
              _truck = sel ? t : null;
              _truckOther = false;
              _groupage = false;
            }),
          ),
        ChoiceChip(
          key: const ValueKey('cargo-truck-other'),
          label: Text(strings.t('quick_other')),
          selected: _truckOther,
          onSelected: (sel) => setState(() {
            _truckOther = sel;
            if (sel) _truck = null;
            _groupage = false;
          }),
        ),
      ]),
      if (_truckOther)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: TextFormField(
            key: const ValueKey('cargo-truck-other-text'),
            controller: _truckOtherCtrl,
            maxLength: 30,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: strings.t('create_truck_type'),
              hintText: strings.t('quick_truck_other_hint'),
            ),
          ),
        ),
      const SizedBox(height: 14),
      _Label(strings.t('cargo_size_label')),
      Row(children: [
        for (final sz in [kLoadSizeBig, kLoadSizeSmall]) ...[
          Expanded(
            child: ChoiceChip(
              key: ValueKey('form-size-$sz'),
              label: SizedBox(
                width: double.infinity,
                child: Text(strings.t(sz == kLoadSizeBig ? 'cargo_size_big_short' : 'cargo_size_small_short'),
                    textAlign: TextAlign.center),
              ),
              selected: effectiveLoadSize(groupage: _groupage, picked: _size) == sz,
              // QRUPAJ is always a small load.
              onSelected: _groupage ? null : (sel) => setState(() => _size = sel ? sz : null),
            ),
          ),
          if (sz == kLoadSizeBig) const SizedBox(width: 8),
        ],
      ]),
      if (_groupage)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(strings.t('cargo_groupage_small'), style: TextStyle(fontSize: 12, color: AppColors.textSoft)),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(stringsProvider);
    final lang = ref.watch(currentLocaleProvider).languageCode;

    if (_isEdit && !_loaded) {
      final async = ref.watch(cargoDetailProvider(widget.editCargoId!));
      return Scaffold(
        appBar: AppBar(title: Text(strings.t('quick_edit_title'))),
        body: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => Center(child: Text(strings.t('error_generic'))),
          data: (c) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && !_loaded) setState(() => _prefill(c));
            });
            return const Center(child: CircularProgressIndicator());
          },
        ),
      );
    }

    final dateFmt = DateFormat('d MMM yyyy', lang);
    final today = DateTime.now();
    final tomorrow = today.add(const Duration(days: 1));
    bool sameDay(DateTime? a, DateTime b) => a != null && a.year == b.year && a.month == b.month && a.day == b.day;

    // No leaving while a save runs: its new photos would be deleted.
    return PopScope(
      canPop: !_submitting,
      child: Scaffold(
      appBar: AppBar(title: Text(strings.t(_isEdit ? 'quick_edit_title' : 'create_title'))),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
            children: [
              _RouteCard(
                from: _from,
                to: _to,
                lang: lang,
                strings: strings,
                onFrom: () => _pickCity(from: true),
                onTo: () => _pickCity(from: false),
                onSwap: _swap,
              ),

              const SizedBox(height: 18),
              _Label(strings.t('quick_weight')),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in _tonOptions)
                    ChoiceChip(
                      label: Text('${t.toStringAsFixed(0)} t'),
                      selected: !_customTons && _tons == t,
                      onSelected: (_) => setState(() {
                        _tons = t;
                        _customTons = false;
                      }),
                    ),
                  ChoiceChip(
                    label: Text(strings.t('quick_other')),
                    selected: _customTons,
                    onSelected: (_) => setState(() => _customTons = true),
                  ),
                ],
              ),
              if (_customTons)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TextFormField(
                    controller: _customTonsCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: strings.t('quick_weight_tons'), suffixText: 't'),
                  ),
                ),

              const SizedBox(height: 18),
              _Label(strings.t('create_pickup_date')),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(strings.t('quick_today')),
                    selected: sameDay(_pickupDate, today),
                    onSelected: (_) => setState(() => _pickupDate = DateTime(today.year, today.month, today.day)),
                  ),
                  ChoiceChip(
                    label: Text(strings.t('quick_tomorrow')),
                    selected: sameDay(_pickupDate, tomorrow),
                    onSelected: (_) => setState(() => _pickupDate = DateTime(tomorrow.year, tomorrow.month, tomorrow.day)),
                  ),
                  ChoiceChip(
                    avatar: const Icon(Icons.calendar_month, size: 18),
                    label: Text(
                      (_pickupDate != null && !sameDay(_pickupDate, today) && !sameDay(_pickupDate, tomorrow))
                          ? dateFmt.format(_pickupDate!)
                          : strings.t('quick_pick_date'),
                    ),
                    selected: _pickupDate != null && !sameDay(_pickupDate, today) && !sameDay(_pickupDate, tomorrow),
                    onSelected: (_) => _pickDate(),
                  ),
                ],
              ),

              const SizedBox(height: 18),
              // Load type with the same tiles as the Loads page, QRUPAJ (a
              // load category, not a truck) and big / small (owner, 21.10.2026).
              _FormCard(
                icon: Icons.local_shipping_outlined,
                title: strings.t('cargo_category_label'),
                child: _loadTypePicker(strings),
              ),

              const SizedBox(height: 18),
              // Pictures (owner, 22–23.10.2026): up to 6, the first is the
              // main one; admin pictures for this load type or own photos.
              _FormCard(
                icon: Icons.image_outlined,
                title: strings.t('cargo_pics_label'),
                child: CargoPictureField(
                  key: const ValueKey('cargo-picture'),
                  strings: strings,
                  category: cargoPictureCategory(truckType: _truckOther ? null : _truck, groupage: _groupage),
                  value: _images,
                  onChanged: (list) => setState(() => _images = list),
                  onUploaded: _uploaded.add,
                ),
              ),

              const SizedBox(height: 18),
              // Without "(USD)": the currency is picked next to the price.
              _FormCard(
                icon: Icons.sell_outlined,
                title: strings.t('create_price_cur'),
                child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _priceCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(hintText: strings.t('cargo_price_hint')),
                      validator: (v) {
                        final p = double.tryParse((v ?? '').trim().replaceAll(',', '.'));
                        return (p == null || p < 0) ? strings.t('field_required') : null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Currency of the price (USD by default).
                  SizedBox(
                    width: 104,
                    child: DropdownButtonFormField<String>(
                      // Re-created once an edited load is loaded, so its saved currency shows.
                      key: ValueKey('cargo-currency-${_original?.id}'),
                      initialValue: _currency,
                      isExpanded: true,
                      items: [
                        for (final c in cargoCurrencyChoices(_currency)) DropdownMenuItem(value: c, child: Text(c)),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _currency = v);
                      },
                    ),
                  ),
                ],
              ),
              ),

              const SizedBox(height: 18),
              _PaymentTerms(
                strings: strings,
                currency: _currency,
                advance: _advanceCtrl,
                on: _payOn,
                onToggle: (k, v) => setState(() {
                  if (v) {
                    _payOn.add(k);
                  } else {
                    // Unticked: not shown on the load (the advance amount is cleared).
                    _payOn.remove(k);
                    if (k == 'advance') _advanceCtrl.clear();
                  }
                }),
                freeWait: _freeWait,
                // A second tap on the chosen hours takes the choice off.
                onFreeWait: (h) => setState(() => _freeWait = _freeWait == h ? null : h),
              ),

              const SizedBox(height: 18),
              // Optional contact number of this load (0060).
              TextFormField(
                key: const ValueKey('cargo-alt-phone'),
                controller: _altPhoneCtrl,
                keyboardType: TextInputType.phone,
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ()-]')), LengthLimitingTextInputFormatter(22)],
                decoration: InputDecoration(
                  labelText: strings.t('cargo_alt_phone_label'),
                  hintText: '+994 50 123 45 67',
                  helperText: strings.t('cargo_alt_phone_hint'),
                  helperMaxLines: 2,
                  prefixIcon: Icon(Icons.phone_outlined, color: AppColors.textSoft),
                ),
                validator: (v) => (v ?? '').trim().isEmpty || normalizePhone(v) != null
                    ? null
                    : strings.t('cargo_alt_phone_invalid'),
              ),
              const SizedBox(height: 18),
              _Label(strings.t('quick_note')),
              TextFormField(
                controller: _noteCtrl,
                maxLines: 2,
                maxLength: 200,
                decoration: InputDecoration(hintText: strings.t('quick_note_hint')),
              ),

              // Optional extras — always open (owner, 21.10.2026).
              _FormCard(
                icon: Icons.local_shipping_outlined,
                title: strings.t('quick_more'),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    TextFormField(
                      controller: _cargoTypeCtrl,
                      decoration: InputDecoration(labelText: strings.t('create_cargo_type')),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const ValueKey('cargo-pallets'),
                      controller: _palletCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
                      decoration: InputDecoration(
                        labelText: strings.t('detail_pallets_label'),
                        hintText: strings.t('cargo_pallet_hint'),
                        // Always visible, like the payment boxes.
                        suffixIcon: Padding(
                          padding: const EdgeInsets.only(right: 14, left: 4),
                          child: Text(strings.t('cargo_pallet_unit'),
                              style: TextStyle(color: AppColors.textSoft, fontWeight: FontWeight.w400)),
                        ),
                        suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                      ),
                      validator: (v) {
                        final t = (v ?? '').trim();
                        return t.isEmpty || (int.tryParse(t) ?? 0) > 0 ? null : strings.t('cargo_pallet_invalid');
                      },
                    ),
                ]),
              ),
              const SizedBox(height: 4),

              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_error!, style: TextStyle(color: AppColors.danger)),
                ),
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const ValueKey('cargo-submit'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500),
                ),
                onPressed: _submitting ? null : _submit,
                icon: _submitting ? const SizedBox.shrink() : Icon(_isEdit ? Icons.check_circle_outline : Icons.add_circle, size: 24),
                label: _submitting
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(strings.t(_isEdit ? 'quick_save' : 'create_submit')),
              ),
            ],
          ),
        ),
      ),
    ));
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w400, color: AppColors.textSoft)),
      );
}

/// Card of the load form (owner's design, 20.10.2026): orange icon,
/// title, optional grey line under it, then the fields.
class _FormCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget child;
  const _FormCard({required this.icon, required this.title, this.subtitle, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: AppColors.accent, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.text)),
              if (subtitle != null) ...[
                const SizedBox(height: 3),
                Text(subtitle!, style: TextStyle(fontSize: 12.5, color: AppColors.textSoft)),
              ],
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        child,
      ]),
    );
  }
}

/// "Ödəniş şərtləri" and "Prostoy" (0046) as two cards: each way of paying
/// has a tick box on the left, its name, and the amount box opposite
/// (open only when ticked); then 24 / 36 / 48 h as three equal buttons.
class _PaymentTerms extends StatelessWidget {
  final AppStrings strings;
  final String currency;
  final TextEditingController advance;
  final Set<String> on;
  final void Function(String key, bool on) onToggle;
  final int? freeWait;
  final ValueChanged<int> onFreeWait;
  const _PaymentTerms({
    required this.strings,
    required this.currency,
    required this.advance,
    required this.on,
    required this.onToggle,
    required this.freeWait,
    required this.onFreeWait,
  });

  @override
  Widget build(BuildContext context) {
    Widget row(String id, String key, TextEditingController ctrl) {
      final ticked = on.contains(id);
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        // Wide screens: name and box stay close together on the left.
        child: Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: LayoutBuilder(
              builder: (context, c) => Row(children: [
                Checkbox(
                  key: ValueKey('cargo-pay-on-$id'),
                  value: ticked,
                  visualDensity: VisualDensity.compact,
                  onChanged: (v) => onToggle(id, v ?? false),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: GestureDetector(
                    onTap: () => onToggle(id, !ticked),
                    child: Text(strings.t(key),
                        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w400, color: AppColors.text)),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  // Narrow phones: the box shrinks, the text wraps — never overlaps.
                  width: (c.maxWidth * 0.44).clamp(104.0, 200.0),
                  child: TextFormField(
                    key: ValueKey('cargo-$key'),
                    controller: ctrl,
                    enabled: ticked,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    // Digits and one separator only: no minus sign.
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                    textAlign: TextAlign.end,
                    decoration: InputDecoration(
                      hintText: strings.t('cargo_pay_amount'),
                      // Always visible (suffixText hides while the box is empty).
                      suffixIcon: Padding(
                        padding: const EdgeInsets.only(right: 12, left: 4),
                        child: Text(currency, style: TextStyle(color: AppColors.textSoft, fontWeight: FontWeight.w400)),
                      ),
                      suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                      isDense: true,
                    ),
                    validator: (v) {
                      if (!ticked) return null;
                      try {
                        // Ticked: an amount is needed.
                        return parsePaymentAmount(v) == null ? strings.t('cargo_pay_invalid') : null;
                      } on FormatException {
                        return strings.t('cargo_pay_invalid');
                      }
                    },
                  ),
                ),
              ]),
            ),
          ),
        ),
      );
    }

    // Cash, payment after delivery, bank transfer: just a tick, no amount
    // (the price is already given above).
    Widget choice(String id, String key) {
      final ticked = on.contains(id);
      return Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: InkWell(
            key: ValueKey('cargo-pay-choice-$id'),
            borderRadius: BorderRadius.circular(10),
            onTap: () => onToggle(id, !ticked),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Checkbox(
                  key: ValueKey('cargo-pay-on-$id'),
                  value: ticked,
                  visualDensity: VisualDensity.compact,
                  onChanged: (v) => onToggle(id, v ?? false),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(strings.t(key),
                      style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w400, color: AppColors.text)),
                ),
              ]),
            ),
          ),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _FormCard(
        icon: Icons.payments_outlined,
        title: strings.t('cargo_pay_title'),
        subtitle: strings.t('cargo_pay_sub'),
        child: Column(children: [
          row('advance', 'cargo_pay_advance', advance),
          choice('cash', 'cargo_pay_cash'),
          choice('delivery', 'cargo_pay_on_delivery'),
          choice('bank', 'cargo_pay_bank'),
        ]),
      ),
      const SizedBox(height: 14),
      _FormCard(
        icon: Icons.schedule,
        title: strings.t('cargo_wait_title'),
        subtitle: strings.t('cargo_wait_sub'),
        child: Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Row(children: [
          for (final h in kFreeWaitChoices) ...[
            if (h != kFreeWaitChoices.first) const SizedBox(width: 8),
            Expanded(
              child: ChoiceChip(
                key: ValueKey('cargo-wait-$h'),
                label: SizedBox(
                  width: double.infinity,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(strings.t('cargo_wait_hours', {'n': '$h'})),
                  ),
                ),
                padding: const EdgeInsets.symmetric(vertical: 8),
                selected: freeWait == h,
                onSelected: (_) => onFreeWait(h),
              ),
            ),
          ],
        ]),
        ),
        ),
      ),
    ]);
  }
}

/// Compact route card:  Haradan            ⇄            Haraya
///                       🇦🇿 Bakı                       🇷🇺 Moskva
/// Tapping an end opens the city sheet; ⇄ swaps the ends.
class _RouteCard extends StatelessWidget {
  final PickedPlace? from;
  final PickedPlace? to;
  final String lang;
  final AppStrings strings;
  final VoidCallback onFrom;
  final VoidCallback onTo;
  final VoidCallback onSwap;
  const _RouteCard({
    required this.from,
    required this.to,
    required this.lang,
    required this.strings,
    required this.onFrom,
    required this.onTo,
    required this.onSwap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: _RouteEndButton(label: strings.t('route_from'), place: from, lang: lang, strings: strings, onTap: onFrom, alignEnd: false)),
          Material(
            color: AppColors.accentFill,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: (from == null && to == null) ? null : onSwap,
              child: const Padding(
                padding: EdgeInsets.all(9),
                child: Icon(Icons.swap_horiz, color: Colors.white, size: 22),
              ),
            ),
          ),
          Expanded(child: _RouteEndButton(label: strings.t('route_to'), place: to, lang: lang, strings: strings, onTap: onTo, alignEnd: true)),
        ],
      ),
    );
  }
}

class _RouteEndButton extends StatelessWidget {
  final String label;
  final PickedPlace? place;
  final String lang;
  final AppStrings strings;
  final VoidCallback onTap;
  final bool alignEnd;
  const _RouteEndButton({
    required this.label,
    required this.place,
    required this.lang,
    required this.strings,
    required this.onTap,
    required this.alignEnd,
  });

  @override
  Widget build(BuildContext context) {
    final p = place;
    final cross = alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          crossAxisAlignment: cross,
          children: [
            Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: AppColors.textSoft)),
            const SizedBox(height: 4),
            if (p == null)
              Text(strings.t('city_pick'),
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w400, color: AppColors.accent))
            else ...[
              Text(
                '${p.flag.isEmpty ? '' : '${p.flag} '}${p.cityLabel(lang)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: alignEnd ? TextAlign.end : TextAlign.start,
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w400, color: AppColors.text),
              ),
              Text(
                p.countryLabel(lang),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: alignEnd ? TextAlign.end : TextAlign.start,
                style: TextStyle(fontSize: 12, color: AppColors.textSoft),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
