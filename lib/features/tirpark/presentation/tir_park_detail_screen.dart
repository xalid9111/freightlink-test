import '../../favorites/favorites.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/localization/locale_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/gif.dart';
import '../../../core/widgets/mouse_drag_scroll.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../auth/presentation/providers/auth_providers.dart';
import '../../services/presentation/services_providers.dart';
import '../data/tir_park_repository.dart';
import '../domain/tir_park.dart';
import 'tir_park_booking.dart';
import 'tir_park_widgets.dart';
import '../../promo/place_promo.dart';
import '../../reports/report_user.dart';
import '../../covers/profile_covers.dart';
import '../../chat/presentation/widgets/location_message.dart' show ChatLocation, showNavigationPicker;
import '../../../services/geo_service.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:latlong2/latlong.dart';
import '../../../core/widgets/guest_sign_in.dart';
import '../../browser_pages/pages_part.dart';
import '../../../core/router/guest_access.dart';

/// One park (TIRPark PR 2, 0078): pictures, rating, place · distance,
/// amenities, the note and the comments ("Şərh yaz"). Admins add, replace
/// and delete its pictures (a GIF too).
class TirParkDetailScreen extends ConsumerStatefulWidget {
  final String parkId;
  /// Opened from "Şərh yaz": the comment form opens at once.
  final bool write;
  const TirParkDetailScreen({super.key, required this.parkId, this.write = false});

  @override
  ConsumerState<TirParkDetailScreen> createState() => _TirParkDetailScreenState();
}

class _TirParkDetailScreenState extends ConsumerState<TirParkDetailScreen> {
  bool _busy = false;
  bool _opened = false;

  void _snack(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _writeReview(TirPark park, TirParkReview? mine) async {
    if (askSignIn(context)) return; // a visitor signs in first (0107)
    final s = ref.read(stringsProvider);
    final saved = await showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _ReviewSheet(park: park, mine: mine, s: s),
    );
    if (saved == true) {
      ref.invalidate(tirParkReviewsProvider(park.id));
      ref.invalidate(tirParksProvider);
    }
  }

  Future<void> _deleteReview(TirParkReview r, AppStrings s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.t('tp_review_delete_q')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('common_cancel'))),
          TextButton(
            key: const ValueKey('tp-review-delete-ok'),
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(s.t('tp_delete')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(tirParkRepositoryProvider).deleteReview(r.id);
      ref.invalidate(tirParkReviewsProvider(widget.parkId));
      ref.invalidate(tirParksProvider);
    } catch (_) {
      _snack(s.t('tp_err_generic'));
    }
  }

  /// Picks a picture (GIF kept as is, up to 5 MB) and uploads it.
  Future<String?> _pickAndUpload(TirPark park, AppStrings s) async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, maxHeight: 1600, imageQuality: 85);
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    final gif = isGifBytes(bytes);
    if (bytes.length > kGifMaxBytes) {
      _snack(s.t('profile_gif_too_big'));
      return null;
    }
    return ref.read(tirParkRepositoryProvider).uploadPhoto(park.id, bytes, contentType: gif ? 'image/gif' : file.mimeType);
  }

  Future<void> _photos(TirPark park, List<String> next, AppStrings s) async {
    setState(() => _busy = true);
    try {
      await ref.read(tirParkRepositoryProvider).setPhotos(park.id, next);
      ref.invalidate(tirParksProvider);
    } catch (_) {
      _snack(s.t('tp_err_generic'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addPhoto(TirPark park, AppStrings s) async {
    setState(() => _busy = true);
    try {
      final url = await _pickAndUpload(park, s);
      if (url != null) await _photos(park, [...park.photoUrls, url], s);
    } catch (_) {
      _snack(s.t('tp_err_generic'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _photoMenu(TirPark park, int i, AppStrings s) async {
    final pick = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            key: const ValueKey('tp-photo-replace'),
            leading: const Icon(Icons.swap_horiz),
            title: Text(s.t('tp_photo_replace')),
            onTap: () => Navigator.pop(ctx, 'replace'),
          ),
          ListTile(
            key: const ValueKey('tp-photo-delete'),
            leading: Icon(Icons.delete_outline, color: AppColors.danger),
            title: Text(s.t('tp_delete'), style: TextStyle(color: AppColors.danger)),
            onTap: () => Navigator.pop(ctx, 'delete'),
          ),
        ]),
      ),
    );
    if (pick == 'delete') {
      await _photos(park, [...park.photoUrls]..removeAt(i), s);
    } else if (pick == 'replace') {
      setState(() => _busy = true);
      try {
        final url = await _pickAndUpload(park, s);
        if (url != null) await _photos(park, [...park.photoUrls]..[i] = url, s);
      } catch (_) {
        _snack(s.t('tp_err_generic'));
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final parksAsync = ref.watch(tirParksProvider);
    final park = (parksAsync.valueOrNull ?? const <TirPark>[]).where((p) => p.id == widget.parkId).firstOrNull;
    final me = ref.watch(currentUserProvider);
    final isAdmin = me?.role == AppConstants.roleAdmin;
    // Pictures: admins only (owner, 31.10.2026; checked on the server, 0078).
    final canEdit = park != null && isAdmin;
    final reviews = ref.watch(tirParkReviewsProvider(widget.parkId));
    final list = reviews.valueOrNull ?? const <TirParkReview>[];
    final mine = list.where((r) => r.userId == me?.id).firstOrNull;
    final here = ref.watch(userLocationProvider).point;

    if (park != null && widget.write && !_opened && park.isApproved && reviews.hasValue) {
      _opened = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _writeReview(park, mine);
      });
    }

    // Closes with a swipe from the left edge too (owner, 01.11.2026).
    return EdgeSwipeBack(
      child: Scaffold(
      appBar: AppBar(
        title: Text(park?.name ?? s.t('tp_parks'), maxLines: 1, overflow: TextOverflow.ellipsis),
        // Like this park (owner, 07.11.2026, 0106).
        actions: [if (park != null && park.isApproved) LikeHeart(kind: FavKind.park, id: park.id)],
      ),
      body: park == null
          ? Center(
              child: parksAsync.isLoading
                  ? const CircularProgressIndicator()
                  : Text(s.t('tp_not_found'), style: TextStyle(color: AppColors.textSoft)),
            )
          // Scrolled by the phone's own browser (the admins' trial, 28.12.2026).
          : browserPagesOn(context, ref)
              ? browserParkPage(
                  strings: s,
                  park: park,
                  here: here,
                  canEdit: canEdit,
                  busy: _busy,
                  manager: me != null && park.managerId == me.id && park.managerStatus == 'approved',
                  isAdmin: isAdmin,
                  me: me?.id,
                  reviews: reviews,
                  onWrite: () => _writeReview(park, mine),
                  onAddPhoto: () => _addPhoto(park, s),
                  onPhotoMenu: (i) => _photoMenu(park, i, s),
                  onDelete: (r) => _deleteReview(r, s),
                )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
              children: [
                // The owner's design (05.11.2026): the background, the round
                // picture over its edge, the name; "Fon şəklini dəyiş" for
                // the park's approved manager only (0096).
                _ParkHeader(park: park, s: s, here: here, owner: me != null && park.managerId == me.id && park.managerStatus == 'approved'),
                const SizedBox(height: 14),
                _Photos(
                  park: park,
                  canEdit: canEdit,
                  busy: _busy,
                  s: s,
                  onAdd: () => _addPhoto(park, s),
                  onEdit: (i) => _photoMenu(park, i, s),
                ),
                if (park.isPending) ...[
                  const SizedBox(height: 6),
                  Text(s.t('tp_pending'), style: TextStyle(color: AppColors.promoVip)),
                ],
                if (park.amenities.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(spacing: 6, runSpacing: 6, children: [for (final a in park.amenities) TirParkAmenityPill(code: a, s: s)]),
                ],
                if ((park.note ?? '').isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(park.note!, style: TextStyle(color: AppColors.text, height: 1.35)),
                ],
                // Space booking (owner, 01.11.2026, 0079; 02.11.2026, 0081):
                // every park with an approved manager — open, full or
                // "Rezervasiya bağlıdır".
                // Off with the park management (owner, 20.11.2026).
                if (kParkManagementOn && park.isManaged) ...[
                  const SizedBox(height: 16),
                  // A visitor books after signing in (0107).
                  if (isSignedOut()) GuestSignInButton(s: s, label: 'guest_book_sign_in') else TirParkBookingSection(park: park, s: s),
                ],
                // Əlaqə and Marşrut cards (owner's design, 05.11.2026).
                if ((park.phone ?? '').isNotEmpty) ...[
                  const SizedBox(height: 12),
                  // A visitor sees no number (0107).
                  if (isSignedOut()) GuestSignInButton(s: s) else _PhoneCard(phone: park.phone!, s: s),
                ],
                const SizedBox(height: 12),
                _RouteCard(park: park, s: s),
                // "Önə çıxar" (owner, 04.11.2026, 0093): only the park's
                // approved manager; shown first around the park's own place.
                if (me != null && park.managerId == me.id && park.managerStatus == 'approved') ...[
                  const SizedBox(height: 16),
                  PlacePromoSection(s: s, target: PlaceTarget.tirpark, id: park.id, open: park.isApproved),
                ],
                const SizedBox(height: 20),
                Row(children: [
                  Expanded(
                    child: Text(s.t('tp_reviews_n', {'n': '${list.length}'}),
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.text)),
                  ),
                  if (park.isApproved)
                    OutlinedButton.icon(
                      key: const ValueKey('tp-write'),
                      style: OutlinedButton.styleFrom(foregroundColor: AppColors.accent, side: BorderSide(color: AppColors.accent)),
                      onPressed: () => _writeReview(park, mine),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: Text(mine == null ? s.t('tp_write') : s.t('tp_review_edit')),
                    ),
                ]),
                const SizedBox(height: 8),
                if (reviews.isLoading && !reviews.hasValue)
                  const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()))
                else if (list.isEmpty)
                  Text(park.isApproved ? s.t('tp_reviews_none') : s.t('tp_reviews_after_approval'),
                      style: TextStyle(color: AppColors.textSoft))
                else
                  for (final r in list)
                    _ReviewTile(
                      r: r,
                      s: s,
                      canDelete: r.userId == me?.id || isAdmin,
                      onDelete: () => _deleteReview(r, s),
                    ),
                if (!(me != null && (park.managerId == me.id || park.createdBy == me.id))) ...[
                  const SizedBox(height: 8),
                  ReportButton(
                      key: const ValueKey('tp-report'), s: s, onPressed: () => reportPark(context, s, parkId: park.id, name: park.name)),
                ],
              ],
            ),
      ),
    );
  }
}

/// Pictures: swipe through; the author / an admin adds (+), and replaces
/// or deletes one by a tap on its small copy.
class _Photos extends StatelessWidget {
  final TirPark park;
  final bool canEdit, busy;
  final AppStrings s;
  final VoidCallback onAdd;
  final ValueChanged<int> onEdit;
  const _Photos({required this.park, required this.canEdit, required this.busy, required this.s, required this.onAdd, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final urls = park.photoUrls;
    if (urls.isEmpty && !canEdit) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text.rich(
        key: const ValueKey('tp-photos'),
        TextSpan(children: [
          TextSpan(text: s.t('tp_photos_title'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.text)),
          TextSpan(text: '  ·  ${urls.length}/$kTirParkMaxPhotos', style: TextStyle(fontSize: 14, color: AppColors.textSoft)),
        ]),
      ),
      const SizedBox(height: 8),
      if (!canEdit)
        SizedBox(
          height: 84,
          child: MouseDragScroll(child: ListView(scrollDirection: Axis.horizontal, children: [
            for (var i = 0; i < urls.length; i++)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: InkWell(
                  key: ValueKey('tp-view-$i'),
                  onTap: () => showParkPhotos(context, urls, i),
                  borderRadius: BorderRadius.circular(12),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(urls[i], width: 104, height: 84, fit: BoxFit.cover, cacheWidth: 312,
                        errorBuilder: (_, __, ___) => Container(width: 104, color: AppColors.cardAlt)),
                  ),
                ),
              ),
          ])),
        ),
      if (canEdit) ...[
        SizedBox(
          height: 64,
          child: MouseDragScroll(child: ListView(scrollDirection: Axis.horizontal, children: [
            for (var i = 0; i < urls.length; i++)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: InkWell(
                  key: ValueKey('tp-thumb-$i'),
                  onTap: busy ? null : () => onEdit(i),
                  borderRadius: BorderRadius.circular(10),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(urls[i], width: 64, height: 64, fit: BoxFit.cover, cacheWidth: 192,
                        errorBuilder: (_, __, ___) => Container(width: 64, color: AppColors.cardAlt)),
                  ),
                ),
              ),
            if (urls.length < kTirParkMaxPhotos)
              InkWell(
                key: const ValueKey('tp-photo-add'),
                onTap: busy ? null : onAdd,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: busy
                      ? const Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator(strokeWidth: 2))
                      : Icon(Icons.add_a_photo_outlined, color: AppColors.accent),
                ),
              ),
          ])),
        ),
        const SizedBox(height: 4),
        Text(s.t('tp_photos_hint'), style: TextStyle(fontSize: 12.5, color: AppColors.textSoft)),
      ],
    ]);
  }
}

class _ReviewTile extends StatelessWidget {
  final TirParkReview r;
  final AppStrings s;
  final bool canDelete;
  final VoidCallback onDelete;
  const _ReviewTile({required this.r, required this.s, required this.canDelete, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final name = (r.name ?? '').trim().isEmpty ? '—' : r.name!.trim();
    return Container(
      key: ValueKey('tp-review-${r.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        UserAvatar(imageUrl: r.avatarUrl, initials: name.characters.first.toUpperCase(), radius: 18),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.text))),
              for (var i = 1; i <= 5; i++)
                Icon(i <= r.rating ? Icons.star_rounded : Icons.star_outline_rounded, size: 16, color: AppColors.promoPremium),
            ]),
            if ((r.comment ?? '').isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(r.comment!, style: TextStyle(color: AppColors.text, height: 1.3)),
            ],
            if (r.createdAt != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(r.createdAt!.toLocal().toString().substring(0, 10), style: TextStyle(fontSize: 12, color: AppColors.textSoft)),
              ),
          ]),
        ),
        if (canDelete)
          IconButton(
            key: ValueKey('tp-review-delete-${r.id}'),
            tooltip: s.t('tp_delete'),
            visualDensity: VisualDensity.compact,
            onPressed: onDelete,
            icon: Icon(Icons.delete_outline, size: 20, color: AppColors.textSoft),
          ),
      ]),
    );
  }
}

/// "Şərh yaz": 1…5 stars (required) and a text (optional).
class _ReviewSheet extends ConsumerStatefulWidget {
  final TirPark park;
  final TirParkReview? mine;
  final AppStrings s;
  const _ReviewSheet({required this.park, required this.mine, required this.s});

  @override
  ConsumerState<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends ConsumerState<_ReviewSheet> {
  late int _stars = widget.mine?.rating ?? 0;
  late final _text = TextEditingController(text: widget.mine?.comment ?? '');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final s = widget.s;
    if (_stars < 1) {
      setState(() => _error = s.t('tp_review_stars_required'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(tirParkRepositoryProvider).saveReview(widget.park.id, _stars, _text.text);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      setState(() => _error = s.t('tp_err_generic'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SheetTitle(title: widget.park.name, s: s, closeKey: 'tp-review-close',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.text)),
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  key: ValueKey('tp-star-$i'),
                  iconSize: 36,
                  onPressed: () => setState(() => _stars = i),
                  icon: Icon(i <= _stars ? Icons.star_rounded : Icons.star_outline_rounded, color: AppColors.promoPremium),
                ),
            ]),
            TextField(
              key: const ValueKey('tp-review-text'),
              controller: _text,
              maxLength: 1000,
              minLines: 3,
              maxLines: 6,
              decoration: InputDecoration(hintText: s.t('tp_review_hint')),
            ),
            if (_error != null) Text(_error!, key: const ValueKey('tp-review-error'), style: TextStyle(color: AppColors.danger)),
            const SizedBox(height: 10),
            FilledButton(
              key: const ValueKey('tp-review-save'),
              onPressed: _busy ? null : _save,
              child: _busy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(s.t('tp_review_send')),
            ),
          ]),
        ),
      ),
    );
  }
}

/// The pictures full screen, swiped through (visitors).
Future<void> showParkPhotos(BuildContext context, List<String> urls, int start) => showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => Stack(children: [
        PageView(
          key: const ValueKey('tp-photo-viewer'),
          controller: PageController(initialPage: start),
          children: [
            for (final u in urls)
              InteractiveViewer(child: Center(child: Image.network(u, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox()))),
          ],
        ),
        Positioned(
          top: 12,
          right: 12,
          child: SafeArea(
            child: IconButton(
              onPressed: () => Navigator.of(ctx).pop(),
              icon: const Icon(Icons.close, color: Colors.white),
            ),
          ),
        ),
      ]),
    );

/// The background + round picture + name (0096). The manager changes the
/// background (templates / own picture) and the round picture; the gallery
/// above stays the admins'.
class _ParkHeader extends ConsumerWidget {
  final TirPark park;
  final AppStrings s;
  final LatLng? here;
  final bool owner;
  const _ParkHeader({required this.park, required this.s, required this.here, required this.owner});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (CoverSection.park, park.id);
    final media = ref.watch(placeMediaProvider(key)).valueOrNull ?? const PlaceMedia();
    final urls = park.photoUrls;
    return PlaceCoverHeader(
      coverUrl: media.cover,
      fallback: Image.asset('assets/images/tirpark/banner.jpg', fit: BoxFit.cover),
      avatar: roundPicture(
        media.logo,
        Container(
          color: AppColors.accentFill,
          alignment: Alignment.center,
          child: const Icon(Icons.local_parking, color: Colors.white, size: 52),
        ),
      ),
      name: park.name,
      changeLabel: s.t('cover_change'),
      subtitle: Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Icon(Icons.place_outlined, size: 18, color: AppColors.textSoft),
        Text(
          [
            if ((park.city ?? '').isNotEmpty) park.city!,
            if (here != null) distanceLabel(distanceKm(here!.latitude, here!.longitude, park.lat, park.lng)),
          ].join(' · '),
          style: TextStyle(color: AppColors.textSoft, fontSize: 15),
        ),
        if (park.ratingCount > 0) ...[
          Icon(Icons.star_rounded, size: 18, color: AppColors.promoPremium),
          Text(park.ratingAvg.toStringAsFixed(1), key: const ValueKey('tp-rating'), style: TextStyle(fontSize: 15, color: AppColors.text)),
        ],
      ]),
      onChangeCover: owner
          ? () => changeParkCover(context, ref, park, s, media.cover)
          : null,
      onAvatarEdit: owner
          ? () => changeParkLogo(context, ref, park, s)
          : null,
      badge: urls.isEmpty
          ? null
          : Material(
              color: Colors.black.withValues(alpha: 0.5),
              shape: const StadiumBorder(),
              child: InkWell(
                key: const ValueKey('tp-cover-count'),
                customBorder: const StadiumBorder(),
                onTap: () => showParkPhotos(context, urls, 0),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.image_outlined, color: Colors.white, size: 18),
                    const SizedBox(width: 6),
                    Text('1/${urls.length}', style: const TextStyle(color: Colors.white)),
                  ]),
                ),
              ),
            ),
    );
  }
}

/// "Əlaqə": the park's phone and "Zəng et".
class _PhoneCard extends StatelessWidget {
  final String phone;
  final AppStrings s;
  const _PhoneCard({required this.phone, required this.s});

  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('tp-phone-card'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.line)),
        child: Row(children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: AppColors.online.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
            child: Icon(Icons.phone, color: AppColors.online),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(phone, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: AppColors.text))),
          OutlinedButton.icon(
            key: const ValueKey('tp-call'),
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.accent, side: BorderSide(color: AppColors.accent)),
            onPressed: () => launchUrl(Uri(scheme: 'tel', path: phone.replaceAll(' ', ''))),
            icon: const Icon(Icons.call_outlined, size: 18),
            label: Text(s.t('svc_call')),
          ),
        ]),
      );
}

/// "Marşrut": the way there from here, and the navigation apps.
class _RouteCard extends ConsumerWidget {
  final TirPark park;
  final AppStrings s;
  const _RouteCard({required this.park, required this.s});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = watchParkRoute(ref, park, s);
    return Container(
      key: const ValueKey('tp-route-card'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.line)),
      child: Row(children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(color: AppColors.routeSoft, borderRadius: BorderRadius.circular(12)),
          child: Icon(Icons.route, color: AppColors.route),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: TextStyle(color: AppColors.text, height: 1.3))),
        const SizedBox(width: 8),
        FilledButton.icon(
          key: const ValueKey('tp-navigate'),
          onPressed: () => openParkRoute(context, park, s),
          icon: const Icon(Icons.near_me, size: 18),
          label: Text(s.t('svc_route')),
        ),
      ]),
    );
  }
}

// What the page's buttons do — the same for the phone's browser page
// (features/browser_pages, 28.12.2026).

Future<void> changeParkCover(BuildContext context, WidgetRef ref, TirPark park, AppStrings s, String? current) async {
  final repo = ref.read(coverRepositoryProvider);
  final ok = await changeCover(
    context: context,
    ref: ref,
    s: s,
    section: CoverSection.park,
    current: current,
    aspect: kPlaceCoverAspect,
    upload: (b, t) => repo.upload('park-${park.id}', b, contentType: t),
    save: (url) => repo.setParkCover(park.id, url),
  );
  if (ok) ref.invalidate(placeMediaProvider((CoverSection.park, park.id)));
}

Future<void> changeParkLogo(BuildContext context, WidgetRef ref, TirPark park, AppStrings s) async {
  final repo = ref.read(coverRepositoryProvider);
  final ok = await changeRoundPicture(
    context: context,
    s: s,
    upload: (b, t) => repo.upload('park-logo-${park.id}', b, contentType: t),
    save: (url) => repo.setParkLogo(park.id, url),
  );
  if (ok) ref.invalidate(placeMediaProvider((CoverSection.park, park.id)));
}

/// The way to the park from here, in words.
String watchParkRoute(WidgetRef ref, TirPark park, AppStrings s) {
  String duration(double minutes) {
    final h = minutes ~/ 60;
    final m = (minutes % 60).round();
    return h > 0 ? s.t('map_duration_hm', {'h': '$h', 'm': '$m'}) : s.t('map_duration_m', {'m': '$m'});
  }

  final me = ref.watch(userLocationProvider).point;
  final r = me == null
      ? null
      : ref.watch(routeInfoProvider((aLat: me.latitude, aLng: me.longitude, bLat: park.lat, bLng: park.lng))).valueOrNull;
  return me == null
      ? s.t('svc_route_need_gps')
      : r == null
          ? s.t('svc_route_loading')
          : r.isRoad
              ? s.t('svc_route_info', {'km': fmtKm(r.distanceKm), 'time': r.durationMin == null ? '—' : duration(r.durationMin!)})
              : s.t('svc_route_straight', {'km': fmtKm(r.distanceKm)});
}

void openParkRoute(BuildContext context, TirPark park, AppStrings s) => showNavigationPicker(
    context, s, ChatLocation(url: 'https://maps.google.com/?q=${park.lat},${park.lng}', lat: park.lat, lng: park.lng));
