import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/store_app.dart';
import '../../../services/share_link.dart' show appPageLink;
import '../../../core/widgets/phone_hidden_note.dart';
import '../../../core/layout/desktop_layout.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/localization/locale_controller.dart';
import '../../../core/presence/online_users.dart';
import '../../../core/router/safe_navigation.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/mouse_drag_scroll.dart';
import '../../../core/widgets/city_picker.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../../repositories/profile_repository.dart';
import '../../auth/presentation/providers/auth_providers.dart';
import '../../chat/data/group_repository.dart';
import '../../chat/presentation/providers/chat_providers.dart';
import '../../chat/presentation/widgets/call_options.dart';
import '../../chat/presentation/widgets/location_message.dart';
import '../data/market_repository.dart';
import '../domain/market_models.dart';
import '../../cargo/presentation/browser_loads/browser_loads_switch.dart';
import '../../cargo/presentation/browser_loads/browser_part.dart';
import 'browser_market/browser_ad_page.dart' deferred as browser;
import 'market_card.dart';
import 'market_narrow_layout.dart';
import 'market_promo.dart';
import 'market_providers.dart';
import '../../../core/router/guest_access.dart';

/// The browser-scrolled ad page's part, read ahead from the TIR Bazarı page.
void warmBrowserAdPage() => BrowserPart.warm('ad', browser.loadLibrary);

/// Elanın ətraflı səhifəsi (Şəkil 4) + bənzər elanlar (Şəkil 5).
class MarketDetailScreen extends ConsumerStatefulWidget {
  final String listingId;
  const MarketDetailScreen({super.key, required this.listingId});

  @override
  ConsumerState<MarketDetailScreen> createState() => _MarketDetailScreenState();
}

class _MarketDetailScreenState extends ConsumerState<MarketDetailScreen> {
  int _page = 0;
  bool _descOpen = false;
  bool _busy = false;
  int? _views;
  final _pager = PageController();

  @override
  void initState() {
    super.initState();
    // Real view (one per person per day, never the owner's own); a
    // visitor's look is not counted (0107).
    if (!isSignedOut()) {
      ref.read(marketRepositoryProvider).recordView(widget.listingId).then((v) {
        if (mounted && v != null) setState(() => _views = v);
      }).catchError((_) {});
    }
  }

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  Future<String?> _openChat(AppStrings s, MarketListing l) async {
    try {
      final conv = await ref.read(groupRepositoryProvider).openDirect(l.ownerId);
      return conv.id;
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('chat_open_failed'))));
      return null;
    }
  }

  Future<void> _message(AppStrings s, MarketListing l) async {
    if (askSignIn(context)) return; // a visitor signs in first (0107)
    setState(() => _busy = true);
    final id = await _openChat(s, l);
    if (mounted) setState(() => _busy = false);
    // Root-level chat page: this screen is above the tab shell, a tab route
    // ('/messages/..') would open UNDER it (black screen, no input).
    if (id != null && mounted) context.pushOnce('/chat/$id');
  }

  /// "Təklif et": price offer as a chat message to the seller.
  Future<void> _offer(AppStrings s, MarketListing l) async {
    if (askSignIn(context)) return; // a visitor signs in first (0107)
    final amount = TextEditingController(text: l.price?.round().toString() ?? '');
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.t('mk_offer_title')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: amount,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: s.t('mk_offer_amount'), suffixText: l.currency),
          ),
          const SizedBox(height: 8),
          TextField(
              controller: note, maxLines: 3, minLines: 1, decoration: InputDecoration(hintText: s.t('mk_offer_note'))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('common_cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.t('mk_offer_send'))),
        ],
      ),
    );
    final value = double.tryParse(amount.text.replaceAll(RegExp(r'[\s,]'), ''));
    final text = note.text;
    amount.dispose();
    note.dispose();
    if (ok != true || value == null || value <= 0 || !mounted) return;
    setState(() => _busy = true);
    try {
      final convId = await _openChat(s, l);
      final me = ref.read(currentUserIdProvider) ?? ref.read(marketRepositoryProvider).myId;
      if (convId == null || me == null) return;
      await ref.read(messageRepositoryProvider).send(
            conversationId: convId,
            senderId: me,
            receiverId: l.ownerId,
            message: marketOfferMessage(
              label: s.t('mk_offer_label'),
              title: l.title,
              listingNo: l.listingNo,
              amount: marketPrice(value, l.currency),
              note: text,
            ),
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('mk_offer_sent'))));
      context.pushOnce('/chat/$convId');
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('chat_send_failed'))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _report(AppStrings s, MarketListing l) async {
    const reasons = ['fake', 'spam', 'fraud', 'other'];
    var reason = 'fake';
    final details = TextEditingController();
    final send = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(s.t('report_title')),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final r in reasons)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: Icon(r == reason ? Icons.radio_button_checked : Icons.radio_button_off,
                      color: r == reason ? AppColors.accent : AppColors.textSoft),
                  title: Text(s.t('report_reason_$r')),
                  onTap: () => setD(() => reason = r),
                ),
              TextField(
                  controller: details,
                  maxLines: 3,
                  minLines: 1,
                  decoration: InputDecoration(hintText: s.t('report_details_hint'))),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('common_cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.t('report_send'))),
          ],
        ),
      ),
    );
    final text = details.text;
    details.dispose();
    if (send != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(marketRepositoryProvider).report(l.id, s.t('report_reason_$reason'), text);
      messenger.showSnackBar(SnackBar(content: Text(s.t('report_sent'))));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(s.t('report_failed'))));
    }
  }

  Future<void> _share(AppStrings s, MarketListing l) async {
    final link = appPageLink('/market/l/${l.id}');
    await Clipboard.setData(ClipboardData(text: '${l.title} — ${marketPrice(l.price, l.currency)}\n$link'));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('mk_link_copied'))));
  }

  Future<void> _markSold(AppStrings s, MarketListing l) async {
    final ok = await _confirm(s, s.t('mk_mark_sold_q'));
    if (!ok) return;
    await ref.read(marketRepositoryProvider).markSold(l.id);
    ref.invalidate(marketListingProvider(l.id));
    ref.invalidate(myMarketListingsProvider);
    ref.invalidate(marketFeedProvider);
  }

  Future<void> _delete(AppStrings s, MarketListing l) async {
    final ok = await _confirm(s, s.t('mk_delete_q'));
    if (!ok) return;
    await ref.read(marketRepositoryProvider).delete(l);
    ref.invalidate(myMarketListingsProvider);
    ref.invalidate(marketFeedProvider);
    if (mounted) context.pop();
  }

  Future<bool> _confirm(AppStrings s, String q) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          content: Text(q),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('common_cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.t('common_confirm'))),
          ],
        ),
      ) ==
      true;

  void _fullscreen(MarketListing l, [int? at]) {
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => _PhotoViewer(photos: l.photos, initial: at ?? _page),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final lang = ref.watch(currentLocaleProvider).languageCode;
    // Owner check from the session too: the profile row may still be
    // loading, and the owner must always get Redaktə et / Sil.
    final me = ref.watch(currentUserIdProvider) ?? ref.read(marketRepositoryProvider).myId;
    final async = ref.watch(marketListingProvider(widget.listingId));
    final l = async.valueOrNull;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('nav_market')),
        actions: [
          if (l != null) FavoriteHeartPlain(id: l.id),
          if (l != null)
            IconButton(tooltip: s.t('mk_share'), icon: const Icon(Icons.ios_share), onPressed: () => _share(s, l)),
        ],
      ),
      body: async.isLoading && l == null
          ? const Center(child: CircularProgressIndicator())
          : l == null
              ? Center(child: Text(s.t('mk_not_found'), style: TextStyle(color: AppColors.textSoft)))
              : _body(context, s, lang, l, me),
      // Computer: the buttons are in the right column instead.
      bottomNavigationBar: l == null || isDesktopLayout(context) ? null : _actions(s, l, me),
    );
  }

  Widget _body(BuildContext context, AppStrings s, String lang, MarketListing l, String? me) {
    final isOwner = l.ownerId == me;
    final place = l.city == null ? null : PickedPlace.fromStored(l.city!, l.country ?? '');
    final placeText = place == null
        ? '—'
        : [place.cityLabel(lang), if ((l.country ?? '').isNotEmpty) place.countryLabel(lang)].join(', ');
    final (agoKey, agoN) = marketAgo(l.publishedAt ?? l.createdAt);
    // Owner, 27.12.2026: behind the admin's trial switch the page is scrolled
    // by the phone's own browser. Everybody else has the page below.
    if (!isDesktopLayout(context) && ref.watch(browserLoadsOnProvider)) {
      return BrowserPart(
        name: 'ad',
        load: browser.loadLibrary,
        builder: (_) => browser.BrowserAdPage(
          l: l,
          isOwner: isOwner,
          signedIn: me != null,
          place: placeText,
          views: _views ?? l.views,
          onPhoto: (i) => _fullscreen(l, i),
          onReport: () => _report(s, l),
        ),
      );
    }
    final head = _head(context, s, l, isOwner, placeText, agoKey, agoN);
    final rest = _rest(context, s, l, isOwner, placeText, signedIn: me != null);
    if (isDesktopLayout(context)) return _desktopBody(s, l, me, head, rest);
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        // ---- gallery ----
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
          child: _gallery(l),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ...head,
            const SizedBox(height: 14),
            _Specs(s: s, l: l),
            const SizedBox(height: 12),
            _SellerCard(ownerId: l.ownerId, s: s),
            ...rest,
          ]),
        ),
        _Similar(l: l, s: s),
      ],
    );
  }

  /// Computer (wide window): photo, specs and text on the left, title,
  /// price, buttons and seller on the right — no screen-wide photo.
  Widget _desktopBody(AppStrings s, MarketListing l, String? me, List<Widget> head, List<Widget> rest) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _gallery(l, ratio: 16 / 9),
              if (l.photos.length > 1) _thumbs(l),
              const SizedBox(height: 16),
              _Specs(s: s, l: l, columns: 6),
              ...rest,
            ]),
          ),
          const SizedBox(width: 24),
          SizedBox(
            width: 360,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.line)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  ...head,
                  const SizedBox(height: 16),
                  _actions(s, l, me, desk: true),
                ]),
              ),
              const SizedBox(height: 12),
              _SellerCard(ownerId: l.ownerId, s: s),
            ]),
          ),
        ]),
        _Similar(l: l, s: s),
      ],
    );
  }

  Widget _gallery(MarketListing l, {double ratio = 1.7}) => ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: AspectRatio(
              aspectRatio: ratio,
              child: Stack(fit: StackFit.expand, children: [
                l.photos.isEmpty
                    ? const MarketPhoto(url: null)
                    : PageView.builder(
                        controller: _pager,
                        itemCount: l.photos.length,
                        onPageChanged: (i) => setState(() => _page = i),
                        itemBuilder: (_, i) =>
                            GestureDetector(onTap: () => _fullscreen(l), child: MarketPhoto(url: l.photos[i])),
                      ),
                if (l.vipActive()) const Positioned(left: 12, top: 12, child: VipBadge(big: true)),
                if (l.photos.isNotEmpty)
                  Positioned(
                    right: 12,
                    top: 12,
                    child: _Pill(
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.photo_outlined, size: 16, color: Colors.white),
                      const SizedBox(width: 6),
                      Text('${_page + 1} / ${l.photos.length}',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500)),
                    ])),
                  ),
                if (l.photos.length > 1) ...[
                  Positioned(
                      left: 8,
                      top: 0,
                      bottom: 0,
                      child: Center(child: _Round(icon: Icons.chevron_left, onTap: () => _go(-1, l)))),
                  Positioned(
                      right: 8,
                      top: 0,
                      bottom: 0,
                      child: Center(child: _Round(icon: Icons.chevron_right, onTap: () => _go(1, l)))),
                ],
                if (l.photos.isNotEmpty)
                  Positioned(right: 12, bottom: 12, child: _Round(icon: Icons.fullscreen, onTap: () => _fullscreen(l))),
              ]),
            ),
          );

  /// Computer only: on the phone the big picture is enough (owner, 27.12.2026).
  Widget _thumbs(MarketListing l) => SizedBox(
            height: 74,
            child: MouseDragScroll(child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(top: 8),
              itemCount: l.photos.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) => GestureDetector(
                onTap: () =>
                    _pager.animateToPage(i, duration: const Duration(milliseconds: 250), curve: Curves.easeOut),
                child: Container(
                  width: 96,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: i == _page ? AppColors.accent : Colors.transparent, width: 2),
                  ),
                  child: ClipRRect(borderRadius: BorderRadius.circular(8), child: MarketPhoto(url: l.photos[i], light: true)),
                ),
              ),
            )),
          );

  /// Status, title, price, listing number and meta.
  List<Widget> _head(BuildContext context, AppStrings s, MarketListing l, bool isOwner, String placeText,
          String agoKey, int agoN) =>
      [
            if (isOwner && l.status != MarketStatus.active) _StatusBanner(s: s, l: l),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text(l.title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600))),
              if (l.vipActive()) const VipBadge(),
            ]),
            const SizedBox(height: 4),
            Row(children: [
              Expanded(
                child: Text(marketPrice(l.price, l.currency),
                    style: TextStyle(color: AppColors.accent, fontSize: 28, fontWeight: FontWeight.w600)),
              ),
              InkWell(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: '#${l.listingNo}'));
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('mk_no_copied'))));
                },
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('${s.t('mk_ad_no')}: #${l.listingNo}',
                      style: TextStyle(color: AppColors.textSoft, fontSize: 13)),
                  const SizedBox(width: 4),
                  Icon(Icons.copy, size: 16, color: AppColors.textSoft),
                ]),
              ),
            ]),
            const SizedBox(height: 10),
            Wrap(spacing: 14, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              _Meta(icon: Icons.visibility_outlined, text: s.t('mk_views', {'n': '${_views ?? l.views}'})),
              _Meta(icon: Icons.calendar_today_outlined, text: s.t(agoKey, {'n': '$agoN'})),
              _Meta(icon: Icons.location_on_outlined, text: placeText),
            ]),
      ];

  /// Description, location and report.
  List<Widget> _rest(BuildContext context, AppStrings s, MarketListing l, bool isOwner, String placeText,
          {bool signedIn = false}) =>
      [
            // Owner, 16.11.2026 (0125): on every active ad, anybody signed in
            // may promote it — e.g. a friend pays for the seller.
            if (signedIn && !isStoreApp && l.status == MarketStatus.active) ...[
              const SizedBox(height: 16),
              if (!isOwner) ...[
                Text(s.t('mk_promo_friend_hint'),
                    key: const ValueKey('mk-promo-friend-hint'),
                    style: TextStyle(color: AppColors.textSoft, fontSize: 13)),
                const SizedBox(height: 8),
              ],
              MarketPromoOptions(key: const ValueKey('mk-promo-on-page'), s: s, target: MarketPromoTarget(l)),
            ],
            if ((l.description ?? '').trim().isNotEmpty) ...[
              const SizedBox(height: 16),
              Row(children: [
                Expanded(
                    child: Text(s.t('mk_s_description'),
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600))),
                IconButton(
                  icon: Icon(_descOpen ? Icons.expand_less : Icons.expand_more),
                  onPressed: () => setState(() => _descOpen = !_descOpen),
                ),
              ]),
              Text(l.description!.trim(),
                  maxLines: _descOpen ? null : 3,
                  overflow: _descOpen ? TextOverflow.visible : TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.textSoft, fontSize: 15, height: 1.4)),
            ],
            const SizedBox(height: 16),
            Text(s.t('mk_location'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            MarketLocationCard(
              place: placeText,
              note: s.t(l.locationExact ? 'mk_location_exact' : 'mk_location_city_only'),
              mapLabel: s.t('mk_show_on_map'),
              onMap: l.lat != null && l.lng != null
                  ? () => showNavigationPicker(
                        context,
                        s,
                        ChatLocation(url: 'https://maps.google.com/?q=${l.lat},${l.lng}', lat: l.lat, lng: l.lng),
                      )
                  : null,
            ),
            if (!isOwner) ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _report(s, l),
                  style: TextButton.styleFrom(foregroundColor: AppColors.textSoft),
                  icon: const Icon(Icons.flag_outlined, size: 18),
                  label: Text(s.t('report_button')),
                ),
              ),
            ],
      ];

  /// Computer: the same buttons one under another (the delete icon gets
  /// its label).
  Widget _deskButtons(List<Widget> children, Widget? below) {
    final items = <Widget>[
      for (final c in children)
        if (c is Expanded)
          c.child
        else if (c is IconButton)
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
            onPressed: c.onPressed,
            icon: c.icon,
            label: Text(c.tooltip ?? ''),
          )
        else if (c is! SizedBox)
          c,
      if (below != null) below,
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < items.length; i++) ...[if (i > 0) const SizedBox(height: 10), items[i]],
    ]);
  }

  void _go(int d, MarketListing l) {
    final next = (_page + d).clamp(0, l.photos.length - 1);
    _pager.animateToPage(next, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  /// "Önə çıxar" (owner, 25.10.2026, 0066): İrəli çək · VIP · Premium, on
  /// its own row under the owner's buttons, so they keep their width.
  Widget _vipButton(AppStrings s, MarketListing l) => SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          key: const ValueKey('mk-promo-open'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.promoVip,
            side: BorderSide(color: AppColors.promoVip.withValues(alpha: 0.7)),
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
          onPressed: () => showMarketPromoChooser(context, s, l),
          icon: const MarketPromoIcon(MarketPromoKind.bump, size: 22),
          label: Text(s.t('mk_promo_title')),
        ),
      );

  Widget _actions(AppStrings s, MarketListing l, String? me, {bool desk = false}) {
    final isOwner = l.ownerId == me;
    Widget bar(List<Widget> children, {Widget? below}) => desk
        ? _deskButtons(children, below)
        : SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration:
                BoxDecoration(color: AppColors.hero, border: Border(top: BorderSide(color: AppColors.line))),
            child: below == null
                ? Row(children: children)
                : Column(mainAxisSize: MainAxisSize.min, children: [Row(children: children), const SizedBox(height: 8), below]),
          ),
        );

    if (isOwner && !desk) {
      // Seller on his own ad (phone): the same buttons, one under another
      // when a big text size does not let them stand side by side.
      final active = l.status == MarketStatus.active;
      return SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(color: AppColors.hero, border: Border(top: BorderSide(color: AppColors.line))),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            MarketOwnerButtons(
              editLabel: s.t('mk_edit'),
              onEdit: () => context.pushOnce('/market/edit/${l.id}'),
              soldLabel: s.t('mk_mark_sold'),
              onSold: active ? () => _markSold(s, l) : null,
              deleteTooltip: s.t('mk_delete'),
              onDelete: () => _delete(s, l),
            ),
            if (active && !isStoreApp) ...[const SizedBox(height: 8), _vipButton(s, l)],
          ]),
        ),
      );
    }
    if (isOwner) {
      // Seller on his own ad: manage instead of contact.
      return bar([
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => context.pushOnce('/market/edit/${l.id}'),
            icon: const Icon(Icons.edit_outlined),
            label: Text(s.t('mk_edit')),
          ),
        ),
        const SizedBox(width: 8),
        if (l.status == MarketStatus.active) ...[
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _markSold(s, l),
              icon: const Icon(Icons.check_circle_outline),
              label: Text(s.t('mk_mark_sold')),
            ),
          ),
          const SizedBox(width: 8),
        ],
        IconButton(
          tooltip: s.t('mk_delete'),
          onPressed: () => _delete(s, l),
          icon: Icon(Icons.delete_outline, color: AppColors.danger),
        ),
      ], below: l.status == MarketStatus.active && !isStoreApp ? _vipButton(s, l) : null);
    }
    if (l.status == MarketStatus.sold) {
      return bar([
        Expanded(
            child:
                Text(s.t('mk_sold'), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600)))
      ]);
    }
    final phone = (l.phone ?? '').trim();
    // The seller hid his phone (0122): no call button, the note instead.
    final hidden = !isSignedOut() && phone.isEmpty && (ref.watch(phoneHiddenProvider(l.ownerId)).valueOrNull ?? false);
    return bar([
      if (!hidden) ...[
      Expanded(
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.accent,
            side: BorderSide(color: AppColors.accentFill),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          // A visitor sees no number: the button opens sign-in (0107).
          onPressed: phone.isEmpty && !isSignedOut() ? null : () => askSignIn(context) ? null : showCallOptions(context, s, phone),
          icon: const Icon(Icons.call),
          label: Text(s.t('svc_call')),
        ),
      ),
      const SizedBox(width: 8),
      ],
      Expanded(
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
          onPressed: _busy ? null : () => _message(s, l),
          icon: const Icon(Icons.chat_bubble_outline),
          label: Text(s.t('svc_message')),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: FilledButton.icon(
          key: const ValueKey('mk-offer'),
          style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
          onPressed: _busy ? null : () => _offer(s, l),
          icon: const Icon(Icons.local_offer_outlined),
          label: Text(s.t('mk_offer')),
        ),
      ),
    ], below: hidden ? PhoneHiddenNote(strings: s) : null);
  }
}

/// Heart in the app bar (no dark circle).
class FavoriteHeartPlain extends ConsumerWidget {
  final String id;
  const FavoriteHeartPlain({super.key, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(marketFavoriteIdsProvider).contains(id);
    return IconButton(
      icon: Icon(on ? Icons.favorite : Icons.favorite_border, color: on ? AppColors.accent : null),
      onPressed: () => askSignIn(context) ? null : ref.read(marketFavoriteIdsProvider.notifier).toggle(id).catchError((_) {}),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  final AppStrings s;
  final MarketListing l;
  const _StatusBanner({required this.s, required this.l});

  @override
  Widget build(BuildContext context) {
    final note = (l.adminNote ?? '').trim();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: AppColors.cardAlt, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.line)),
      child: Text(
        '${s.t('mk_status_${l.status.name}')}${note.isEmpty ? '' : '\n${s.t('mk_rejected_note')}: $note'}',
        style: const TextStyle(fontSize: 13.5, height: 1.35),
      ),
    );
  }
}

/// The ad's details as rows: key, sign, label, value.
List<(String, IconData, String, String)> marketDetailSpecs(AppStrings s, MarketListing l) {
  String? v(String x) => x == '—' ? null : x;
  // One under the other with big icons (owner, 25.10.2026); only what the
  // seller gave. Status only when on order — in stock is the usual case.
  // A trailer has no engine (owner, 30.11.2026, 0139): new / used instead.
  final engine = marketHasEngine(l.category);
  final all = <(String, IconData, String, String?)>[
    if (!engine && l.itemCondition != null)
      ('condition', Icons.new_releases_outlined, s.t('mk_item_cond'), s.t('mk_cond_${l.itemCondition}')),
    if (engine) ...[
    ('mileage', Icons.add_road, s.t('mk_mileage_short'), v(marketKm(l.mileageKm))),
    ('engine', Icons.settings_suggest_outlined, s.t('mk_engine_short'), l.engineL == null ? null : '${l.engineL} L'),
    ('power', Icons.bolt, s.t('mk_power_short'), l.powerHp == null ? null : '${l.powerHp} ${s.t('mk_hp')}'),
    ('gearbox', Icons.settings_outlined, s.t('mk_gearbox_short'), l.gearbox == null ? null : s.t('mk_gear_${l.gearbox}')),
    ('fuel', Icons.local_gas_station_outlined, s.t('mk_fuel_short'), l.fuel == null ? null : s.t('mk_fuel_${l.fuel}')),
    ],
    ('year', Icons.calendar_month_outlined, s.t('mk_year'), l.year?.toString()),
    // Body type only when the seller chose one (0064).
    if (l.bodyType != null) ('body', Icons.local_shipping_outlined, s.t('mk_body_type'), s.t('mk_body_${l.bodyType}')),
    // 0065.
    if (l.onOrder) ('on-order', Icons.schedule_outlined, s.t('mk_availability'), s.t('mk_avail_on_order')),
    if (l.axleFormula != null) ('axle', Icons.tire_repair_outlined, s.t('mk_axle_formula'), l.axleFormula),
    if (l.equipment.isNotEmpty)
      ('equipment', Icons.build_outlined, s.t('mk_equipment'), l.equipment.map((e) => s.t('mk_eq_$e')).join(', ')),
    // 0140: dump body volume, barter, sale on credit.
    if (l.bodyVolumeM3 != null) ('volume', Icons.view_in_ar_outlined, s.t('mk_volume'), '${l.bodyVolumeM3} m³'),
    if (l.barter) ('barter', Icons.swap_horiz, s.t('mk_barter'), '✓'),
    if (l.credit) ('credit', Icons.percent, s.t('mk_credit'), '✓'),
    if (l.damaged != null)
      ('damage', Icons.car_crash_outlined, s.t('mk_condition'), s.t(l.damaged! ? 'mk_damage_yes' : 'mk_damage_no')),
  ];
  return [for (final (key, icon, label, value) in all) if (value != null) (key, icon, label, value)];
}

class _Specs extends StatelessWidget {
  final AppStrings s;
  final MarketListing l;
  final int columns;
  const _Specs({required this.s, required this.l, this.columns = 3});

  @override
  Widget build(BuildContext context) {
    final items = marketDetailSpecs(s, l);
    if (items.isEmpty) return const SizedBox.shrink();
    final rows = [for (final (key, icon, label, value) in items) _row(key, icon, label, value)];
    // A computer has room for two lists side by side.
    final twoLists = columns > 3 && rows.length > 3;
    Widget list(List<Widget> r) => Column(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < r.length; i++) ...[
            if (i > 0) Divider(height: 1, color: AppColors.line),
            r[i],
          ],
        ]);
    final half = (rows.length + 1) ~/ 2;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
          color: AppColors.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.line)),
      child: twoLists
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: list(rows.sublist(0, half))),
              const SizedBox(width: 28),
              Expanded(child: list(rows.sublist(half))),
            ])
          : list(rows),
    );
  }

  /// One line: icon in a tinted square, the label, the value on the right.
  Widget _row(String key, IconData icon, String label, String value) => Padding(
        key: ValueKey('mk-detail-$key'),
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              // Icon in the same colour as its label (owner, 25.10.2026).
              color: AppColors.textSoft.withValues(alpha: AppColors.isDay ? 0.10 : 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppColors.textSoft, size: 26),
          ),
          const SizedBox(width: 14),
          Text(label, style: TextStyle(color: AppColors.textSoft, fontSize: 15)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(value,
                textAlign: TextAlign.right,
                style: TextStyle(color: AppColors.text, fontWeight: FontWeight.w400, fontSize: 16)),
          ),
        ]),
      );
}

/// Seller: real profile data only (name, photo, online, verified).
class _SellerCard extends ConsumerWidget {
  final String ownerId;
  final AppStrings s;
  const _SellerCard({required this.ownerId, required this.s});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(publicProfileProvider(ownerId)).valueOrNull;
    final online = ref.watch(isUserOnlineProvider(ownerId));
    final name = (p?.fullName ?? '').trim();
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.pushOnce('/user/$ownerId'),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.line)),
          child: Row(children: [
            UserAvatar(imageUrl: p?.avatarUrl, initials: name.isEmpty ? '?' : name[0].toUpperCase(), online: online),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name.isEmpty ? '—' : name, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 16)),
                const SizedBox(height: 2),
                Wrap(spacing: 10, children: [
                  if (online)
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.circle, size: 9, color: AppColors.online),
                      const SizedBox(width: 4),
                      Text(s.t('mk_online'), style: TextStyle(color: AppColors.online, fontSize: 12.5)),
                    ]),
                  if (p?.isVerified == true)
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.verified, size: 15, color: AppColors.online),
                      const SizedBox(width: 4),
                      Text(s.t('mk_verified'), style: const TextStyle(fontSize: 12.5)),
                    ]),
                ]),
              ]),
            ),
            const Icon(Icons.chevron_right),
          ]),
        ),
      ),
    );
  }
}

/// "Bu elana bənzər elanlar" (Şəkil 5).
class _Similar extends ConsumerWidget {
  final MarketListing l;
  final AppStrings s;
  const _Similar({required this.l, required this.s});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(marketSimilarProvider(l.id)).valueOrNull ?? const <MarketListing>[];
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            Expanded(child: Text(s.t('mk_similar'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600))),
            TextButton(
              onPressed: () {
                ref.read(marketFilterProvider.notifier).state = MarketFilter(category: l.category, brand: l.brand);
                context.go('/market');
              },
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(s.t('mk_see_all'), style: TextStyle(color: AppColors.accent)),
                Icon(Icons.arrow_forward, size: 18, color: AppColors.accent),
              ]),
            ),
          ]),
        ),
        SizedBox(
          height: 250,
          child: MouseDragScroll(child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, i) => SizedBox(width: 180, child: MarketCard(l: items[i], compact: true)),
          )),
        ),
      ]),
    );
  }
}

class _PhotoViewer extends StatefulWidget {
  final List<String> photos;
  final int initial;
  const _PhotoViewer({required this.photos, required this.initial});

  @override
  State<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<_PhotoViewer> {
  late final _c = PageController(initialPage: widget.initial);
  late int _i = widget.initial;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, title: Text('${_i + 1} / ${widget.photos.length}')),
      body: PageView.builder(
        controller: _c,
        itemCount: widget.photos.length,
        onPageChanged: (i) => setState(() => _i = i),
        // Pinch to zoom.
        itemBuilder: (_, i) => InteractiveViewer(
          minScale: 1,
          maxScale: 4,
          child: Center(child: Image.network(widget.photos[i], fit: BoxFit.contain)),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final Widget child;
  const _Pill({required this.child});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(14)),
        child: child,
      );
}

class _Round extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _Round({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.black.withValues(alpha: 0.55),
        shape: const CircleBorder(),
        child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Padding(padding: const EdgeInsets.all(8), child: Icon(icon, color: Colors.white))),
      );
}

class _Meta extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Meta({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 18, color: AppColors.textSoft),
        const SizedBox(width: 5),
        Text(text, style: TextStyle(color: AppColors.textSoft, fontSize: 13.5)),
      ]);
}
