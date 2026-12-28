import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/localization/locale_controller.dart';
import '../../../core/router/guest_access.dart';
import '../../../core/router/safe_navigation.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/light_image.dart' show avatarLightUrl, storageLightUrl;
import '../../../core/widgets/framed_image.dart' show ImageFraming;
import '../../../repositories/profile_repository.dart';
import '../../cargo/presentation/browser_loads/browser_loads_html.dart';
import '../../cargo/presentation/browser_loads/browser_parts.dart';
import '../../cargo/presentation/browser_loads/browser_view_stub.dart'
    if (dart.library.js_interop) '../../cargo/presentation/browser_loads/browser_view_web.dart';
import '../../cargo/presentation/providers/cargo_media_providers.dart';
import '../../cargo/presentation/widgets/cargo_card.dart' show cargoCompactTexts;
import '../../jobs/presentation/job_applications_screen.dart' show jobNoticeTime;
import '../../market/presentation/market_providers.dart';
import '../../notices/notices.dart' show AppNotice;
import '../favorites.dart';
import 'browser_lists_html.dart';

final _css = browserPageCss(asset: browserAssetUrl) + browserListsCss;

/// One list the phone's browser scrolls; its page's top line is the classic one.
Widget _list(BuildContext context, {required Key key, required double top, required double bottom, required List<PageBlock> blocks, required void Function(String, String) onTap}) {
  final scale = MediaQuery.textScalerOf(context).scale(100);
  return BrowserPageView(
    key: key,
    cls: scale > 100.5 ? 'lst big' : 'lst',
    css: _css,
    vars: {
      ...browserColorVars(context),
      '--pt0': '${top}px',
      '--pb': '${bottom}px',
      '--dn': scale > 100.5 ? '1' : scale < 99.5 ? '-1' : '0',
      '--ac06': cssColor(AppColors.accent, 0.06),
      '--ac14': cssColor(AppColors.accent, 0.14),
      '--bl': cssColor(AppColors.blue),
      '--tx12': cssColor(AppColors.text, 0.12),
      '--tx38': cssColor(AppColors.text, 0.38),
    },
    day: AppColors.isDay,
    guardHeight: 0,
    blocks: blocks,
    onTap: onTap,
    onNearEnd: () {},
    onScrolling: (_) {},
  );
}

/// Bildirişlər: reading, opening and answering stay in NoticesScreen.
class BrowserNoticesList extends StatelessWidget {
  final AppStrings strings;
  final String lang;
  final AsyncValue<List<AppNotice>> notices;
  final Set<String> answering;
  final ValueChanged<AppNotice> onOpen;
  final void Function(AppNotice n, bool accept) onAnswer;
  const BrowserNoticesList({
    super.key,
    required this.strings,
    required this.lang,
    required this.notices,
    required this.answering,
    required this.onOpen,
    required this.onAnswer,
  });

  PageBlock _notice(AppNotice n, bool first) {
    final detail = n.detail();
    final when = n.createdAt == null ? '' : jobNoticeTime(n.createdAt!.toLocal(), lang);
    return PageBlock(
      'n-${n.id}',
      cls: first ? '' : 'sep',
      noticeHtml(
        id: n.id,
        icon: n.icon.codePoint,
        title: n.text(strings),
        lines: [for (final v in [detail, when]) if (v.trim().isNotEmpty) ...v.split('\n')],
        isNew: !n.isRead,
        dot: Icons.circle.codePoint,
        threeLines: n.isDriverInvite || (detail.trim().isNotEmpty && when.isNotEmpty),
        answer: n.isDriverInvite ? (accept: strings.t('ntf_fleet_accept'), decline: strings.t('ntf_fleet_decline')) : null,
        busy: answering.contains(n.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _list(
        context,
        key: const ValueKey('browser-notices'),
        top: 8,
        bottom: 110,
        onTap: (action, id) {
          final n = (notices.valueOrNull ?? const <AppNotice>[]).where((n) => n.id == id).firstOrNull;
          if (n == null) return;
          if (action == 'open') onOpen(n);
          if (action == 'accept' || action == 'decline') onAnswer(n, action == 'accept');
        },
        blocks: notices.when(
          skipLoadingOnReload: true,
          loading: () => const [PageBlock('wait', cls: 'mid', listWaitHtml)],
          error: (_, __) => [PageBlock('say', cls: 'mid', listSayHtml(strings.t('home_error_loading')))],
          data: (list) => list.isEmpty
              ? [PageBlock('say', cls: 'mid', listSayHtml(strings.t('ntf_empty'), icon: Icons.notifications_none.codePoint, size: 48))]
              : [for (final (i, n) in list.indexed) _notice(n, i == 0)],
        ),
      );
}

/// One tab of Bəyəndiklərim ([items] = the chats' / the profiles' own).
class BrowserFavoritesTab extends ConsumerStatefulWidget {
  final AppStrings strings;
  final FavTab tab;
  final List<FavKey> items;
  const BrowserFavoritesTab({super.key, required this.strings, required this.tab, this.items = const []});

  @override
  ConsumerState<BrowserFavoritesTab> createState() => _BrowserFavoritesTabState();
}

class _BrowserFavoritesTabState extends ConsumerState<BrowserFavoritesTab> {
  AppStrings get s => widget.strings;

  /// Hearts just tapped, until the server's list is read again (LikeHeart).
  final _shown = <FavKey, bool>{};

  static String _id(FavKey f) => '${f.$1.name}/${f.$2}';

  Future<void> _toggle(FavKey f) async {
    if (_shown.containsKey(f)) return;
    if (askSignIn(context)) return;
    final now = isFavorite(ref, f.$1, f.$2);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _shown[f] = !now);
    try {
      await ref.read(favoritesRepositoryProvider).set(f.$1, f.$2, !now);
      ref.invalidate(userFavoritesProvider);
      await ref.read(userFavoritesProvider.future);
    } catch (_) {
      if (mounted) messenger.showSnackBar(SnackBar(content: Text(s.t('fav_failed'))));
    } finally {
      if (mounted) setState(() => _shown.remove(f));
    }
  }

  void _likeLoad(String id) {
    if (askSignIn(context)) return;
    ref.read(cargoFavoriteIdsProvider.notifier).toggle(id).catchError((_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('fav_cargo_failed'))));
    });
  }

  static const _wait = [PageBlock('wait', cls: 'mid', listWaitHtml)];
  List<PageBlock> _say(String key) =>
      [PageBlock('say', cls: 'top', listSayHtml(s.t(key), icon: Icons.favorite_border.codePoint))];

  List<PageBlock> _loads() {
    final lang = ref.watch(currentLocaleProvider).languageCode;
    final liked = ref.watch(cargoFavoriteIdsProvider);
    return ref.watch(cargoFavoritesListProvider).when(
          loading: () => _wait,
          error: (_, __) => _say('home_error_loading'),
          data: (list) => list.isEmpty
              ? _say('fav_cargo_empty')
              : [
                  for (final c in list)
                    if ((cargoCompactTexts(c, lang), ref.watch(publicProfileProvider(c.ownerId)).valueOrNull) case (final t, final owner))
                      PageBlock(
                        'l-${c.id}',
                        cls: 'g',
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
                          owner: owner == null || owner.fullName.isEmpty ? null : (name: owner.fullName, verified: owner.isVerified),
                        ),
                      ),
                ],
        );
  }

  List<PageBlock> _ads() {
    final px = (64 * MediaQuery.devicePixelRatioOf(context)).round();
    return ref.watch(marketFavoritesListProvider).when(
          loading: () => _wait,
          error: (_, __) => _say('home_error_loading'),
          data: (list) => list.isEmpty
              ? _say('fav_empty_market')
              : [
                  for (final l in list)
                    PageBlock(
                      'a-${l.id}',
                      cls: 'g',
                      favoriteRowHtml(
                        id: l.id,
                        leading: favoritePhotoHtml(
                          url: l.cover,
                          lightUrl: l.cover == null ? null : storageLightUrl(l.cover!, px),
                          icon: Icons.local_shipping_outlined.codePoint,
                        ),
                        title: l.title,
                        line: favoriteAdLine(l),
                        chevron: Icons.chevron_right.codePoint,
                      ),
                    ),
                ],
        );
  }

  String _avatar(FavoriteRowView v) {
    final url = v.avatar, f = ImageFraming.of(url);
    return avatarHtml(
      url: url,
      lightUrl: url == null ? null : avatarLightUrl(url, (24 * 6 * f.z).round().clamp(1, 1600)),
      initials: v.initials,
      radius: 24,
      ax: f.ax,
      ay: f.ay,
      z: f.z,
    );
  }

  List<PageBlock> _people() {
    if (ref.watch(userFavoritesProvider).isLoading && widget.items.isEmpty) return _wait;
    if (widget.items.isEmpty) return _say(widget.tab == FavTab.chats ? 'fav_empty_chats' : 'fav_empty_profiles');
    return [
      for (final f in widget.items)
        if ((favoriteRowView(ref, s, f), _shown[f] ?? isFavorite(ref, f.$1, f.$2)) case (final v, final on))
          PageBlock(
            'p-${_id(f)}',
            cls: 'g',
            favoriteRowHtml(
              id: _id(f),
              leading: v.icon == null ? _avatar(v) : favoriteIconHtml(v.icon!.codePoint),
              title: v.title,
              line: v.line,
              chevron: Icons.chevron_right.codePoint,
              heart: (
                on: on,
                icon: (on ? Icons.favorite : Icons.favorite_border).codePoint,
                label: s.t(on ? 'fav_remove' : 'fav_add'),
              ),
            ),
          ),
    ];
  }

  void _tap(String action, String id) {
    switch (widget.tab) {
      case FavTab.loads:
        if (action == 'open') context.pushOnce('/load/$id');
        if (action == 'like') _likeLoad(id);
        if (action == 'owner') {
          final c = (ref.read(cargoFavoritesListProvider).valueOrNull ?? const []).where((c) => c.id == id).firstOrNull;
          if (c != null) context.pushOnce('/user/${c.ownerId}');
        }
      case FavTab.market:
        if (action == 'open') context.pushOnce('/market/l/$id');
      case FavTab.chats || FavTab.profiles:
        final f = widget.items.where((f) => _id(f) == id).firstOrNull;
        if (f == null) return;
        if (action == 'open') context.pushOnce(favoriteRoute(f));
        if (action == 'like') unawaited(_toggle(f));
    }
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        // The browser takes the moves up and down; one to the side is the
        // tabs' own swipe. These two only keep that swipe from starting on
        // the first pixel, as the classic list does.
        behavior: HitTestBehavior.translucent,
        excludeFromSemantics: true,
        onTap: () {},
        onVerticalDragStart: (_) {},
        child: _list(
          context,
          key: ValueKey('browser-fav-${widget.tab.name}'),
          top: 12,
          bottom: 32,
          onTap: _tap,
          blocks: switch (widget.tab) {
            FavTab.loads => _loads(),
            FavTab.market => _ads(),
            FavTab.chats || FavTab.profiles => _people(),
          },
        ),
      );
}
