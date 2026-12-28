import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/presence/online_users.dart';
import '../../../../core/router/floating_nav.dart';
import '../../../../core/router/safe_navigation.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/light_image.dart' show avatarLightUrl;
import '../../../../core/widgets/framed_image.dart' show ImageFraming;
import '../../../../models/group_models.dart' show UserHit;
import '../../../../repositories/profile_repository.dart';
import '../../../cargo/presentation/browser_loads/browser_loads_html.dart';
import '../../../cargo/presentation/browser_loads/browser_parts.dart';
import '../../../cargo/presentation/browser_loads/browser_view_stub.dart'
    if (dart.library.js_interop) '../../../cargo/presentation/browser_loads/browser_view_web.dart';
import '../../data/user_blocks.dart';
import 'browser_chats_html.dart';

/// One chat of the list, in its place (ConversationsScreen's own order).
class BrowserChatRow {
  final String targetId, kind, path;

  /// The group's name / the person's line under the name.
  final String title, line;
  final int unread;
  final bool favorite;
  const BrowserChatRow({
    required this.targetId,
    required this.kind,
    required this.path,
    required this.title,
    required this.line,
    required this.unread,
    this.favorite = false,
  });
  String get key => '$kind-$targetId';
}

/// Mesajlar's list on the phone with the browser's own scrolling (owner,
/// 28.12.2026 — the admins' trial, the same switch as Yüklər). The header and
/// the search field stay ConversationsScreen's, like the rows, their order and
/// every action.
class BrowserChatsPage extends ConsumerWidget {
  final AppStrings strings;
  final List<BrowserChatRow> rows;

  /// False = the list has not come yet (the wait sign).
  final bool ready;
  final bool failed;

  /// A name is being typed in the search field.
  final bool searching;

  /// The people search (null = not searching); already without shown chats.
  final AsyncValue<List<UserHit>>? people;
  final String? opening;
  final ValueChanged<UserHit> onPerson;
  final Future<void> Function(BrowserChatRow row) onDelete, onHold;
  final Future<void> Function() onRefresh;
  const BrowserChatsPage({
    super.key,
    required this.strings,
    required this.rows,
    required this.ready,
    required this.failed,
    required this.searching,
    required this.people,
    required this.opening,
    required this.onPerson,
    required this.onDelete,
    required this.onHold,
    required this.onRefresh,
  });

  static final _css = browserPageCss(asset: browserAssetUrl) + chatsPageCss;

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

  BrowserChatRow? _row(String key) {
    for (final r in rows) {
      if (r.key == key) return r;
    }
    return null;
  }

  void _tap(BuildContext context, String action, String value) {
    switch (action) {
      case 'chat':
        final row = _row(value);
        if (row != null) context.pushOnce(row.path);
      case 'user':
        context.pushOnce('/user/$value');
      case 'person':
        for (final u in people?.valueOrNull ?? const <UserHit>[]) {
          if (u.id == value) return onPerson(u);
        }
    }
  }

  ChatRowData _data(WidgetRef ref, BrowserChatRow r) {
    if (r.kind == 'group') {
      return ChatRowData(key: r.key, path: r.path, targetId: r.targetId, kind: r.kind, name: r.title, line: r.line, unread: r.unread);
    }
    final p = ref.watch(publicProfileProvider(r.targetId)).valueOrNull;
    // Blocked by him (0136): no picture, no presence.
    final hidden = ref.watch(blockedMeIdsProvider).valueOrNull?.contains(r.targetId) ?? false;
    return ChatRowData(
      key: r.key,
      path: r.path,
      targetId: r.targetId,
      kind: r.kind,
      name: (p?.fullName.isNotEmpty ?? false) ? p!.fullName : r.title,
      line: r.line,
      avatar: _avatar(hidden ? null : p?.avatarUrl, p?.initials ?? '?', 24),
      online: !hidden && ref.watch(isUserOnlineProvider(r.targetId)),
      verified: p?.isVerified == true,
      favorite: r.favorite,
      unread: r.unread,
    );
  }

  List<PageBlock> _peopleBlocks(WidgetRef ref, ChatRowLook look) => [
        PageBlock('people', '<div class="csec">${esc(strings.t('chat_people').toUpperCase())}</div>'),
        ...people!.when(
          loading: () => const [PageBlock('p-wait', '<div class="wait"><i></i></div>')],
          error: (_, __) => [PageBlock('p-msg', '<div>${esc(strings.t('home_error_loading'))}</div>')],
          data: (list) => list.isEmpty
              ? [PageBlock('p-msg', '<div class="cnone">${esc(strings.t('chat_search_nobody'))}</div>')]
              : [
                  for (final u in list)
                    PageBlock(
                        'p-${u.id}',
                        chatPersonHtml(
                          ChatPersonData(
                            id: u.id,
                            avatar: _avatar(u.avatarUrl, u.initials, 19),
                            name: u.fullName,
                            role: u.role == null ? null : strings.t('role_label_${u.role}'),
                            online: ref.watch(isUserOnlineProvider(u.id)),
                            opening: opening == u.id,
                          ),
                          look,
                        )),
                ],
        ),
      ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final look = ChatRowLook(
      group: Icons.groups_2_outlined.codePoint,
      verified: Icons.verified.codePoint,
      heart: Icons.favorite.codePoint,
      bin: Icons.delete_outline.codePoint,
      message: Icons.chat_bubble_outline.codePoint,
      deleteLabel: strings.t('chat_delete'),
    );
    final glow = AppColors.glow * 8;
    return BrowserPageView(
      key: const ValueKey('browser-chats'),
      cls: 'cht',
      css: _css,
      vars: {
        ...browserColorVars(context),
        '--pb': '${14 + MediaQuery.paddingOf(context).bottom}px',
        '--bl': cssColor(AppColors.blue),
        '--dg': cssColor(AppColors.danger),
        '--rs': cssColor(AppColors.routeSoft),
        '--rt': cssColor(AppColors.route),
        '--cg': glow > 0 ? '0 ${glow / 2}px ${glow * 1.5}px ${cssColor(AppColors.accentFill, 0.2)}' : 'none',
      },
      day: AppColors.isDay,
      guardHeight: FloatingNavScope.of(context),
      onTap: (a, v) => _tap(context, a, v),
      onNearEnd: () {},
      onRefresh: onRefresh,
      onSwipe: (key) async {
        final row = _row(key);
        if (row != null) await onDelete(row);
      },
      onHold: (key) {
        final row = _row(key);
        if (row != null) onHold(row);
      },
      onScrolling: (_) {},
      blocks: !ready
          ? const [PageBlock('wait', cls: 'cw', '<div class="wait"><i></i></div>')]
          : [
              if (failed && rows.isEmpty) PageBlock('error', '<div class="cerr">${esc(strings.t('home_error_loading'))}</div>'),
              if (rows.isEmpty && !searching && !failed)
                PageBlock(
                    'empty',
                    '<div class="cemp">${iconHtml(Icons.chat_bubble_outline.codePoint, 44, color: 'var(--ln)')}'
                        '<p>${esc(strings.t('messages_empty_title'))}</p><p>${esc(strings.t('chat_empty_hint'))}</p></div>'),
              for (final r in rows) PageBlock('row-${r.key}', chatRowHtml(_data(ref, r), look)),
              if (people != null) ..._peopleBlocks(ref, look),
            ],
    );
  }
}
