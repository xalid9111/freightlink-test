import 'package:flutter/material.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/design_face.dart';
import '../../cargo/presentation/widgets/cargo_picture.dart' show HeaderCircle, HeaderProfileCircle;
import '../../favorites/favorites.dart' show openFavorites, FavTab;
import '../../notices/notices.dart' show NoticeBell;
import 'chat_list_logic.dart';

// Mesajlar on the phone's design (owner's picture, 14.12.2026): the orange
// "Mesajlar" with 🔔 ❤️ and the profile picture on a thin orange line, the
// tabs Şəxsi · TIR Bazarı · Mağaza/Servis · Yüklər (a red count on a tab
// with unread messages), the search with the round "new group" button, and
// every chat as the round picture (online dot) over a capsule.

Color chatsDesignGround() => AppColors.isDay ? AppColors.background : Colors.black;

BoxDecoration chatsDesignBand() => BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: AppColors.isDay
            ? const [AppColors.designDayLight, AppColors.designDayDark]
            : const [AppColors.designCardNightTop, AppColors.designCardNightBottom],
      ),
    );

class ChatsDesignHeader extends StatelessWidget {
  final AppStrings s;
  const ChatsDesignHeader({super.key, required this.s});

  @override
  Widget build(BuildContext context) => SizedBox(
        key: const ValueKey('msg-design-header'),
        height: 58,
        child: Stack(children: [
          Positioned(
            left: 0,
            right: 0,
            top: 8 + HeaderCircle.defaultSize / 2 - 0.75,
            height: 1.5,
            child: ColoredBox(color: AppColors.designAccent),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 16, 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(s.t('nav_messages'),
                        key: const ValueKey('msg-design-title'),
                        maxLines: 1,
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: AppColors.designAccent)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              NoticeBell(
                strings: s,
                size: 21,
                frame: (icon, onTap, tip) => HeaderCircle(key: const ValueKey('notice-bell'), tooltip: tip, onTap: onTap, child: icon),
              ),
              const SizedBox(width: 10),
              HeaderCircle(
                key: const ValueKey('msg-favorites'),
                tooltip: s.t('fav_title'),
                onTap: () => openFavorites(context, FavTab.chats),
                child: Icon(Icons.favorite_border, size: 21, color: AppColors.accent),
              ),
              const SizedBox(width: 10),
              HeaderProfileCircle(strings: s),
            ]),
          ),
        ]),
      );
}

class ChatTabsBar extends StatelessWidget {
  final AppStrings s;
  final ChatTab tab;
  final Map<ChatTab, int> unread;
  final ValueChanged<ChatTab> onTab;
  const ChatTabsBar({super.key, required this.s, required this.tab, required this.unread, required this.onTab});

  static const labels = {
    ChatTab.direct: 'msg_tab_direct',
    ChatTab.market: 'msg_tab_market',
    ChatTab.service: 'msg_tab_service',
    ChatTab.loads: 'msg_tab_loads',
  };

  @override
  Widget build(BuildContext context) {
    final cells = <Widget>[];
    for (final t in ChatTab.values) {
      if (cells.isNotEmpty) cells.add(const SizedBox(width: 8));
      final on = t == tab;
      final n = unread[t] ?? 0;
      cells.add(Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: GestureDetector(
            key: ValueKey('msg-tab-${t.name}'),
            behavior: HitTestBehavior.opaque,
            onTap: () => onTab(t),
            child: Stack(clipBehavior: Clip.none, children: [
              SizedBox(
                height: 34,
                width: double.infinity,
                child: DesignFace(
                  on: on,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(s.t(labels[t]!),
                            maxLines: 1,
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: on ? FontWeight.w500 : FontWeight.w400,
                                color: on ? Colors.white : AppColors.textSoft)),
                      ),
                    ),
                  ),
                ),
              ),
              // Unread messages in this tab (owner, 14.12.2026).
              if (n > 0)
                Positioned(
                  top: -7,
                  right: -4,
                  child: Container(
                    key: ValueKey('msg-tab-count-${t.name}'),
                    constraints: const BoxConstraints(minWidth: 18),
                    height: 18,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: AppColors.danger, borderRadius: BorderRadius.circular(9)),
                    child: Text(n > 99 ? '99+' : '$n',
                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600, height: 1.1)),
                  ),
                ),
            ]),
          ),
        ),
      ));
    }
    return Row(children: cells);
  }
}

/// One chat on the design: the round picture (with its own dot) standing
/// over the left end of a capsule with the name and the subtitle.
class ChatDesignRow extends StatelessWidget {
  final Widget avatar;
  final Widget title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback onTap;
  final VoidCallback? onAvatar;
  const ChatDesignRow(
      {super.key, required this.avatar, required this.title, required this.subtitle, required this.onTap, this.trailing, this.onAvatar});

  static const double avatarSize = 64;

  @override
  Widget build(BuildContext context) {
    final night = !AppColors.isDay;
    // The two text lines need ~50 pt at normal size; the row grows with a
    // bigger text size so they never overflow.
    final textRoom = MediaQuery.textScalerOf(context).scale(50) + 20;
    // The whole width: the swipe-to-delete (Dismissible with a background)
    // lays the row out in a Stack with a loose width — without this the row
    // shrank to the picture and the capsule vanished (owner's iPhone,
    // 14.12.2026).
    return SizedBox(
      width: double.infinity,
      height: textRoom > avatarSize + 6 ? textRoom : avatarSize + 6,
      child: Stack(alignment: Alignment.centerLeft, children: [
        Positioned(
          left: avatarSize / 2,
          right: 0,
          top: 6,
          bottom: 6,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: onTap,
              child: Ink(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: night
                        ? const [AppColors.designCardNightTop, AppColors.designCardNightBottom]
                        : const [AppColors.designDayLight, AppColors.designDayDark],
                  ),
                  border: Border.all(color: night ? AppColors.designCardLineNight : AppColors.designDayDark),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(avatarSize / 2 + 12, 4, 10, 4),
                  child: Row(children: [
                    Expanded(
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        title,
                        const SizedBox(height: 2),
                        Text(subtitle,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: AppColors.textSoft)),
                      ]),
                    ),
                    if (trailing != null) ...[const SizedBox(width: 6), trailing!],
                  ]),
                ),
              ),
            ),
          ),
        ),
        // The picture in a raised ring, over the capsule's left end.
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onAvatar ?? onTap,
          child: SizedBox(
            width: avatarSize,
            height: avatarSize,
            child: DesignFace(on: false, circle: true, rim: 4, child: Center(child: avatar)),
          ),
        ),
      ]),
    );
  }
}

/// The round "new group" button next to the search.
class ChatsNewGroupButton extends StatelessWidget {
  final String tooltip;
  final VoidCallback onTap;
  const ChatsNewGroupButton({super.key, required this.tooltip, required this.onTap});

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: GestureDetector(
          key: const ValueKey('msg-new-group'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: 50,
            height: 50,
            child: DesignFace(on: false, circle: true, rim: 4, child: Center(child: Icon(Icons.group_add_outlined, color: AppColors.text))),
          ),
        ),
      );
}
