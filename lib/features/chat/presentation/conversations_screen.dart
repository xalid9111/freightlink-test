import '../../favorites/favorites.dart';
import '../../notices/notices.dart' show NoticeBell;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/localization/locale_controller.dart';
import '../../../core/constants/countries.dart';
import '../../auth/presentation/providers/auth_providers.dart';
import '../../../core/presence/online_users.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../../core/widgets/design_face.dart' show DesignBox;
import '../../../models/group_models.dart';
import '../../../repositories/profile_repository.dart';
import '../data/chat_delete_repository.dart';
import '../data/user_blocks.dart';
import '../data/group_repository.dart';
import 'chat_list_logic.dart';
import 'providers/chat_providers.dart';
import 'widgets/message_actions.dart';
import 'providers/group_providers.dart';
import '../../../core/router/safe_navigation.dart';
import 'conversation_thread_screen.dart' show chatPageLabel;
import 'conversations_design.dart';
import '../../../core/router/side_rail_nav.dart' show RailDesign, SideRailRoom;
import '../../../models/message_model.dart' show ConversationModel;

/// Bottom-nav "Messages" tab: search box on top, then groups and chats
/// (newest activity first). Typing a name filters the list AND shows
/// matching people from the whole platform, so you can start a direct
/// chat with anyone.
class ConversationsScreen extends ConsumerStatefulWidget {
  const ConversationsScreen({super.key});

  @override
  ConsumerState<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _Entry {
  final DateTime time;
  final Widget tile;
  /// A liked chat (owner, 07.11.2026, 0106): stands at the top.
  final bool favorite;
  const _Entry(this.time, this.tile, {this.favorite = false});
}

class _ConversationsScreenState extends ConsumerState<ConversationsScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  String? _opening; // user id whose direct chat is being opened

  /// The chosen tab on the phone's design (owner, 14.12.2026).
  ChatTab _tab = ChatTab.direct;

  static ChatTab _tabOf(ConversationModel c) => chatTabOf(
        market: c.isMarketChat,
        servicePage: c.isPageChat && !c.isMarketChat,
        load: c.cargoId != null || c.shipmentId != null,
      );

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _matches(String text) => _query.isEmpty || text.toLowerCase().contains(_query.toLowerCase());

  Future<void> _openDirect(UserHit u, AppStrings strings) async {
    if (_opening != null) return;
    setState(() => _opening = u.id);
    try {
      final conv = await ref.read(groupRepositoryProvider).openDirect(u.id);
      ref.invalidate(conversationByIdProvider(conv.id));
      if (mounted) context.pushOnce('/messages/${conv.id}');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(strings.t('chat_open_failed'))));
      }
    } finally {
      if (mounted) setState(() => _opening = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(stringsProvider);
    final user = ref.watch(currentUserProvider);
    final conversationsAsync = ref.watch(myConversationsProvider);
    final localeCode = ref.watch(currentLocaleProvider).languageCode;
    final unreadByConversation = ref.watch(unreadByConversationProvider).valueOrNull ?? const <String, int>{};
    final groups = ref.watch(myGroupsProvider).valueOrNull ?? const <ChatGroup>[];
    final groupUnread = ref.watch(groupUnreadProvider);
    final groupActivity = ref.watch(groupLastActivityProvider);
    final favChats = (ref.watch(userFavoritesProvider).valueOrNull ?? const <FavKey>[]).toSet();
    // Chats I deleted "for me" stay hidden until a newer message arrives
    // (migration 0031); the list is sorted by the latest message.
    final clears = ref.watch(chatClearsProvider).valueOrNull ?? const <String, DateTime>{};
    final activity = ref.watch(chatActivityProvider).valueOrNull ?? const <String, DateTime>{};
    // Refresh the activity map whenever my unread counts change (new message).
    ref.listen(unreadByConversationProvider, (_, __) => ref.invalidate(chatActivityProvider));

    final entries = <_Entry>[];
    // The phone's design: tabs; unread messages counted per tab.
    final rail = SideRailRoom.of(context);
    final design = RailDesign.of(context) && rail > 0;
    final tabUnread = <ChatTab, int>{};

    Widget deletable({required Widget child, required String key, required String targetId, required String kind}) {
      return _Deletable(
        key: ValueKey('del-$key'),
        strings: strings,
        onDelete: () => clearChatNow(context: context, ref: ref, strings: strings, targetId: targetId, kind: kind),
        onLongPress: () => confirmClearChat(context: context, ref: ref, strings: strings, targetId: targetId, kind: kind),
        child: child,
      );
    }

    // Groups
    for (final g in groups) {
      tabUnread[ChatTab.direct] = (tabUnread[ChatTab.direct] ?? 0) + (groupUnread[g.id] ?? 0);
      if (design && _tab != ChatTab.direct) continue;
      if (!_matches(g.name)) continue;
      final last = groupActivity[g.id] ?? g.createdAt;
      final cleared = clears[g.id];
      if (cleared != null && !last.isAfter(cleared)) continue;
      entries.add(_Entry(
        last,
        deletable(
          key: 'g${g.id}',
          targetId: g.id,
          kind: 'group',
          child: _GroupTile(
            design: design,
            group: g,
            unread: groupUnread[g.id] ?? 0,
            label: strings.t('chat_group'),
            onTap: () => context.pushOnce('/messages/group/${g.id}'),
          ),
        ),
      ));
    }

    // 1-to-1 chats — ONE row per person. Every load has its own chat with
    // that person (plus an optional direct chat); they are grouped here and
    // a tap opens ONE thread with all of them (ConversationThreadScreen).
    final items = conversationsAsync.valueOrNull ?? const <ConversationWithCargo>[];
    // People whose chat row is ON THE SCREEN. A chat I deleted is hidden,
    // so that person must stay findable in the people search below.
    final shownPartnerIds = <String>{};
    final byPartner = <String, List<ConversationWithCargo>>{};
    for (final item in items) {
      final tab = _tabOf(item.conversation);
      tabUnread[tab] = (tabUnread[tab] ?? 0) + (unreadByConversation[item.conversation.id] ?? 0);
      // On the design only the chosen tab's chats make the rows.
      if (design && tab != _tab) continue;
      final otherId = user == null ? item.conversation.carrierUserId : item.conversation.otherParticipant(user.id);
      (byPartner[otherId] ??= []).add(item);
    }
    String routeOf(ConversationWithCargo item) {
      // A chat from a service / shop page names the page (0100).
      final page = chatPageLabel(item.conversation, strings);
      if (page != null) return page;
      final cargo = item.conversation.cargoId == null ? null : item.cargo;
      final iAmOwner = user != null && user.id == item.conversation.cargoOwnerId;
      final subtitleKey = item.conversation.cargoId == null
          ? 'chat_direct'
          : (iAmOwner ? 'conversation_with_carrier' : 'conversation_with_owner');
      return cargo == null
          ? strings.t(subtitleKey)
          : '${Countries.label(cargo.pickupCountry, localeCode)} → ${Countries.label(cargo.destinationCountry, localeCode)}';
    }

    for (final e in byPartner.entries) {
      final otherId = e.key;
      final convs = [...e.value]..sort((a, b) => b.conversation.createdAt.compareTo(a.conversation.createdAt));
      final latest = convs.first;
      final iAmOwner = user != null && user.id == latest.conversation.cargoOwnerId;
      final subtitleKey = latest.conversation.cargoId == null
          ? 'chat_direct'
          : (iAmOwner ? 'conversation_with_carrier' : 'conversation_with_owner');
      final routes = convs.map(routeOf).toList();
      final route = convs.length == 1 ? routes.first : '${routes.first} · ${strings.t('chat_n_chats', {'n': '${convs.length}'})}';
      final name = ref.watch(publicProfileProvider(otherId)).valueOrNull?.fullName ?? '';
      if (!_matches('$name ${routes.join(' ')}')) continue;
      final unread = convs.fold<int>(0, (sum, c) => sum + (unreadByConversation[c.conversation.id] ?? 0));
      // Latest activity with this person, and whether any chat with them
      // still has something I have not deleted.
      final state = partnerRowState(
        [for (final c in convs) (id: c.conversation.id, createdAt: c.conversation.createdAt)],
        activity: activity,
        clears: clears,
      );
      if (!state.visible) continue;
      final last = state.last;
      shownPartnerIds.add(otherId);
      final fav = favChats.contains((FavKind.chat, otherId));
      entries.add(_Entry(
        last,
        favorite: fav,
        deletable(
          key: 'u$otherId',
          targetId: otherId,
          kind: 'direct',
          child: _ConversationTile(
            design: design,
            otherUserId: otherId,
            route: route,
            roleLabel: strings.t(subtitleKey),
            unread: unread,
            favorite: fav,
            // One thread per person: all load chats + the direct chat together.
            onTap: () => context.pushOnce('/messages/with/$otherId'),
          ),
        ),
      ));
    }
    // Liked chats first (owner, 07.11.2026), then the newest.
    entries.sort((a, b) => a.favorite != b.favorite ? (a.favorite ? -1 : 1) : b.time.compareTo(a.time));

    // People search (whole platform) while typing
    final people = _query.length >= 2 ? ref.watch(userSearchProvider(_query)) : null;

    final body = RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(myConversationsProvider);
          ref.invalidate(myGroupsProvider);
          ref.invalidate(chatClearsProvider);
          ref.invalidate(chatActivityProvider);
        },
        child: conversationsAsync.isLoading && entries.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : _LazyList(
                left: design ? rail + 6 : 14,
                children: [
                  if (conversationsAsync.hasError && entries.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Center(child: Text(strings.t('home_error_loading'))),
                    ),
                  if (entries.isEmpty && _query.isEmpty && !conversationsAsync.hasError)
                    Padding(
                      padding: const EdgeInsets.only(top: 80),
                      child: Column(
                        children: [
                          Icon(Icons.chat_bubble_outline, size: 44, color: Theme.of(context).colorScheme.outline),
                          const SizedBox(height: 12),
                          Text(strings.t('messages_empty_title')),
                          const SizedBox(height: 6),
                          Text(strings.t('chat_empty_hint'),
                              textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSoft)),
                        ],
                      ),
                    ),
                  for (final e in entries) Padding(padding: const EdgeInsets.only(bottom: 6), child: e.tile),
                  if (people != null) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
                      child: Text(strings.t('chat_people').toUpperCase(),
                          style: TextStyle(color: AppColors.textSoft, fontSize: 12, letterSpacing: 1.1, fontWeight: FontWeight.w500)),
                    ),
                    people.when(
                      loading: () => const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
                      error: (_, __) => Text(strings.t('home_error_loading')),
                      data: (list) {
                        final others = peopleWithoutShownChats(list, (UserHit u) => u.id, shownPartnerIds);
                        if (others.isEmpty) {
                          return Padding(
                            padding: const EdgeInsets.all(8),
                            child: Text(strings.t('chat_search_nobody'), style: TextStyle(color: AppColors.textSoft)),
                          );
                        }
                        return Column(
                          children: [
                            for (final u in others)
                              Card(
                                child: ListTile(
                                  leading: GestureDetector(
                                    onTap: () => context.pushOnce('/user/${u.id}'),
                                    child: UserAvatar(imageUrl: u.avatarUrl, initials: u.initials, online: ref.watch(isUserOnlineProvider(u.id))),
                                  ),
                                  title: Text(u.fullName, maxLines: 1, overflow: TextOverflow.ellipsis),
                                  subtitle: u.role == null ? null : Text(strings.t('role_label_${u.role}')),
                                  trailing: _opening == u.id
                                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                                      : Icon(Icons.chat_bubble_outline, color: AppColors.accent),
                                  onTap: () => _openDirect(u, strings),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                ],
              ),
      );

    if (design) {
      return Scaffold(
        backgroundColor: chatsDesignGround(),
        body: SafeArea(
          bottom: false,
          child: Column(children: [
            DecoratedBox(
              decoration: chatsDesignBand(),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  ChatsDesignHeader(s: strings),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                    child: ChatTabsBar(s: strings, tab: _tab, unread: tabUnread, onTab: (t) => setState(() => _tab = t)),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(children: [
                      Expanded(
                        child: Container(
                          height: 50,
                          decoration: DesignBox.decoration(radius: 16),
                          child: TextField(
                            key: const ValueKey('msg-search'),
                            controller: _searchCtrl,
                            onChanged: (v) => setState(() => _query = v.trim()),
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              prefixIcon: Icon(Icons.search, color: AppColors.textSoft),
                              hintText: strings.t('chat_search_hint'),
                              contentPadding: const EdgeInsets.symmetric(vertical: 14),
                              suffixIcon: _query.isEmpty
                                  ? null
                                  : IconButton(
                                      icon: const Icon(Icons.close),
                                      onPressed: () {
                                        _searchCtrl.clear();
                                        setState(() => _query = '');
                                      },
                                    ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ChatsNewGroupButton(tooltip: strings.t('chat_new_group'), onTap: () => context.pushOnce('/messages/new-group')),
                    ]),
                  ),
                ]),
              ),
            ),
            Expanded(child: body),
          ]),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.t('messages_placeholder_title')),
        actions: [
          // "Bildirişlər" left of the heart (owner, 17.11.2026).
          NoticeBell(strings: strings, frame: NoticeBell.plain, size: 24),
          // "Bəyəndiklərim" on the Mesajlar tab (owner, 07.11.2026).
          IconButton(
            key: const ValueKey('msg-favorites'),
            tooltip: strings.t('fav_title'),
            icon: const Icon(Icons.favorite_border),
            onPressed: () => openFavorites(context, FavTab.chats),
          ),
          IconButton(
            tooltip: strings.t('chat_new_group'),
            icon: const Icon(Icons.group_add_outlined),
            onPressed: () => context.pushOnce('/messages/new-group'),
          ),
          const SizedBox(width: 4),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v.trim()),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                isDense: true,
                prefixIcon: const Icon(Icons.search),
                hintText: strings.t('chat_search_hint'),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
            ),
          ),
        ),
      ),
      body: body,
    );
  }
}

/// Swipe left (WhatsApp-style) shows a red "Delete" area; releasing asks
/// for confirmation and deletes the chat for me only. Long-press does the
/// same through a dialog.
class _Deletable extends StatelessWidget {
  final Widget child;
  final AppStrings strings;
  final Future<void> Function() onDelete;
  final VoidCallback onLongPress;
  const _Deletable({super.key, required this.child, required this.strings, required this.onDelete, required this.onLongPress});

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: key!,
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 22),
        decoration: BoxDecoration(color: AppColors.danger, borderRadius: BorderRadius.circular(18)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.delete_outline, color: Colors.white),
            const SizedBox(width: 6),
            Text(strings.t('chat_delete'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500)),
          ],
        ),
      ),
      confirmDismiss: (_) async {
        final ok = await confirmClearChatDialog(context, strings);
        if (ok == true) await onDelete();
        // The list itself drops the row once the clear is stored.
        return false;
      },
      child: GestureDetector(onLongPress: onLongPress, child: child),
    );
  }
}

class _UnreadBadge extends StatelessWidget {
  final int count;
  const _UnreadBadge(this.count);

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 24),
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 7),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: AppColors.accentFill, borderRadius: BorderRadius.circular(12)),
      child: Text(
        count > 99 ? '99+' : '$count',
        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500),
      ),
    );
  }
}

class _GroupTile extends StatelessWidget {
  final ChatGroup group;
  final int unread;
  final String label;
  final VoidCallback onTap;
  final bool design;
  const _GroupTile({required this.group, required this.unread, required this.label, required this.onTap, this.design = false});

  @override
  Widget build(BuildContext context) {
    if (design) {
      return ChatDesignRow(
        avatar: CircleAvatar(
          radius: 27,
          backgroundColor: AppColors.routeSoft,
          child: Icon(Icons.groups_2_outlined, color: AppColors.route, size: 28),
        ),
        title: Text(group.name,
            maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: AppColors.text)),
        subtitle: label,
        trailing: unread > 0 ? _UnreadBadge(unread) : null,
        onTap: onTap,
      );
    }
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: AppColors.routeSoft,
                child: Icon(Icons.groups_2_outlined, color: AppColors.route),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(group.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: AppColors.text)),
                    const SizedBox(height: 3),
                    Text(label, style: TextStyle(fontSize: 13.5, color: AppColors.textSoft)),
                  ],
                ),
              ),
              if (unread > 0) _UnreadBadge(unread),
            ],
          ),
        ),
      ),
    );
  }
}

/// One conversation: the other party's photo (with online dot), the name
/// they registered with (company or person) + verified tick, the route
/// underneath, and an unread counter.
class _ConversationTile extends ConsumerWidget {
  final String otherUserId;
  final String route;
  final String roleLabel;
  final int unread;
  final VoidCallback onTap;
  final bool favorite;
  final bool design;
  const _ConversationTile({
    this.design = false,
    required this.otherUserId,
    required this.route,
    required this.roleLabel,
    required this.unread,
    required this.onTap,
    this.favorite = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(publicProfileProvider(otherUserId)).valueOrNull;
    // Blocked by him (0136): no picture, no presence.
    final hidden = ref.watch(blockedMeIdsProvider).valueOrNull?.contains(otherUserId) ?? false;
    final online = !hidden && ref.watch(isUserOnlineProvider(otherUserId));
    final name = (profile?.fullName.isNotEmpty ?? false) ? profile!.fullName : roleLabel;

    if (design) {
      return ChatDesignRow(
        avatar: UserAvatar(
          imageUrl: hidden ? null : profile?.avatarUrl,
          initials: profile?.initials ?? '?',
          radius: 27,
          online: online,
        ),
        title: Row(children: [
          Flexible(
            child: Text(name,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: AppColors.text)),
          ),
          if (profile?.isVerified == true) ...[const SizedBox(width: 4), const VerifiedTick()],
          if (favorite) ...[
            const SizedBox(width: 4),
            Icon(Icons.favorite, key: ValueKey('msg-fav-$otherUserId'), size: 14, color: AppColors.accent),
          ],
        ]),
        subtitle: route,
        trailing: unread > 0 ? _UnreadBadge(unread) : null,
        onTap: onTap,
        onAvatar: () => context.pushOnce('/user/$otherUserId'),
      );
    }

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              InkWell(
                customBorder: const CircleBorder(),
                onTap: () => context.pushOnce('/user/$otherUserId'),
                child: UserAvatar(
                  imageUrl: hidden ? null : profile?.avatarUrl,
                  initials: profile?.initials ?? '?',
                  radius: 24,
                  online: online,
                ),
              ),
              const SizedBox(width: 12),
              // Name / route: tapping opens the chat (the avatar opens the profile).
              Expanded(
                child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: AppColors.text),
                              ),
                            ),
                            if (profile?.isVerified == true) ...[
                              const SizedBox(width: 4),
                              const VerifiedTick(),
                            ],
                            if (favorite) ...[
                              const SizedBox(width: 4),
                              Icon(Icons.favorite, key: ValueKey('msg-fav-$otherUserId'), size: 14, color: AppColors.accent),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          route,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13.5, color: AppColors.textSoft),
                        ),
                      ],
                    ),
                ),
              ),
              if (unread > 0) _UnreadBadge(unread),
            ],
          ),
        ),
      ),
    );
  }
}

/// The chats list, built as it scrolls (only the visible rows are laid out
/// — long lists stay smooth on phones); looks the same as a plain ListView.
class _LazyList extends StatelessWidget {
  final List<Widget> children;
  final double left;
  const _LazyList({required this.children, this.left = 14});

  @override
  Widget build(BuildContext context) => ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        // The floating bar's room after the last chat (owner, 08.11.2026).
        padding: EdgeInsets.fromLTRB(left, 14, 14, 14 + MediaQuery.paddingOf(context).bottom),
        itemCount: children.length,
        itemBuilder: (_, i) => children[i],
      );
}
