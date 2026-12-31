
import '../../favorites/favorites.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/phone_countries.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/localization/locale_controller.dart';
import '../../../core/presence/online_users.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/framed_image.dart';
import '../../browser_pages/pages_part.dart';
import '../../browser_pages/user_page_data.dart';
import '../../covers/profile_covers.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../../repositories/profile_page_repository.dart';
import '../../../repositories/profile_repository.dart';
import '../../auth/presentation/providers/auth_providers.dart';
import '../../cargo/presentation/widgets/cargo_card.dart';
import '../../chat/data/group_repository.dart';
import '../../chat/data/user_blocks.dart';
import '../../chat/presentation/providers/chat_providers.dart';
import '../../chat/presentation/widgets/call_options.dart';
import '../../reports/report_user.dart';
import 'ads_providers.dart';
import 'profile_catalog.dart';
import '../../../core/router/safe_navigation.dart';
import '../../auth/data/activities_repository.dart';
import '../../auth/domain/activities.dart';
import '../../../core/router/guest_access.dart';
import '../../../core/utils/light_image.dart' show LightNetworkImage;
import '../../../services/share_link.dart' show appPageLink;

/// A user's / company's FreightLink page, in the same design language as
/// the Profile tab (title row, rounded cards, the same profile card, menu
/// rows with tinted icons): cover + photo, name, role · country, badges,
/// then actions (message · call · catalog · share — or, on my own page,
/// edit info / cover), the catalog, about / hours / address, services and
/// open loads. Every role has one. The owner edits it from here.
class PublicProfileScreen extends ConsumerStatefulWidget {
  final String userId;
  const PublicProfileScreen({super.key, required this.userId});

  @override
  ConsumerState<PublicProfileScreen> createState() => _PublicProfileScreenState();
}

class _PublicProfileScreenState extends ConsumerState<PublicProfileScreen> {
  bool _opening = false;
  static const double _coverHeight = 120;

  Future<void> _message() async {
    if (askSignIn(context)) return; // a visitor signs in first (0107)
    final strings = ref.read(stringsProvider);
    setState(() => _opening = true);
    try {
      final conv = await ref.read(groupRepositoryProvider).openDirect(widget.userId);
      ref.invalidate(conversationByIdProvider(conv.id));
      if (mounted) context.pushOnce('/chat/${conv.id}');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(strings.t('chat_open_failed'))));
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  /// Back; a shared link opened directly has no history → go to Loads.
  void _back() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      context.go('/cargo');
    }
  }

  Future<void> _refresh() async {
    ref.invalidate(publicProfileProvider(widget.userId));
    ref.invalidate(profileDetailsProvider(widget.userId));
    ref.invalidate(profileCatalogProvider(widget.userId));
  }

  /// Link to this profile (the web app uses #/ routes; a phone app has no
  /// page address of its own — appPageLink gives the site's).
  String _shareLink() => appPageLink('/user/${widget.userId}');

  Future<void> _share(AppStrings s) async {
    await Clipboard.setData(ClipboardData(text: _shareLink()));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('profile_link_copied'))));
  }

  /// "Fon şəklini dəyiş" (owner, 05.11.2026, 0096): admin templates of
  /// the shop section or an own picture, previewed in the cover's frame;
  /// "Yerini düzəlt" stays in the same sheet.
  Future<void> _coverMenu(AppStrings s, String? current) => changeShopCover(
      context: context, ref: ref, s: s, userId: widget.userId, current: current, aspect: _coverAspect());

  /// Same shape as the cover on this screen (its width × [_coverHeight]).
  double? _coverWidth;
  double _coverAspect() => (_coverWidth ?? MediaQuery.of(context).size.width - 32) / _coverHeight;



  Future<void> _editInfo(AppStrings s, ProfileDetails? d) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      builder: (_) => _EditInfoSheet(s: s, details: d),
    );
    if (saved == true) ref.invalidate(profileDetailsProvider(widget.userId));
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final me = ref.watch(currentUserIdProvider);
    final profileAsync = ref.watch(publicProfileProvider(widget.userId));
    final p = profileAsync.valueOrNull;
    final online = ref.watch(isUserOnlineProvider(widget.userId));
    final details = ref.watch(profileDetailsProvider(widget.userId)).valueOrNull;
    final catalog = ref.watch(profileCatalogProvider(widget.userId)).valueOrNull ?? const <CatalogItem>[];
    final services = ref.watch(ownedServicesProvider(widget.userId)).valueOrNull ?? const <OwnedService>[];
    final loads = ref.watch(userOpenCargoProvider(widget.userId));
    final isMe = me == widget.userId;
    final blockState = isMe ? UserBlockState.none : (ref.watch(userBlockStateProvider(widget.userId)).valueOrNull ?? UserBlockState.none);
    final blocked = blockState.iBlocked;
    // Blocked by him (owner, 24.11.2026): his page is empty for me — no
    // picture, cover, presence, details, phone, catalogue or loads; nothing
    // says why. "Mesaj yaz" stays (it never reaches him, 0136).
    final emptyForMe = blockState.blockedMe;
    // Phone only when the server releases it (advertiser, open load, chat…).
    final contact = isMe ? null : ref.watch(userContactProvider(widget.userId)).valueOrNull;
    final contactPhone = contact?.phone?.trim();
    final hasPhone = (contactPhone ?? '').isNotEmpty;
    // E-mail under the same server rules (get_user_contact, 0019).
    final contactEmail = contact?.email?.trim();
    final hasEmail = (contactEmail ?? '').isNotEmpty;
    // Age as a number only, never the date (owner, 28.10.2026, 0075).
    final age = ref.watch(userAgeProvider(widget.userId)).valueOrNull;

    final lang = ref.watch(currentLocaleProvider).languageCode;
    // One account, several activities (0039); the old signup role only
    // while those are not available.
    final acts = activitiesWire(ref.watch(userActivitiesProvider(widget.userId)).valueOrNull ?? const <Activity>{});
    final roleText = acts.isNotEmpty
        ? acts.map((w) => s.t('act_$w')).join(' · ')
        : (p?.role == null ? null : s.t('role_label_${p!.role}'));
    final country = hasPhone ? PhoneCountries.split(contactPhone)?.country : null;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: profileAsync.isLoading && p == null
            ? const Center(child: CircularProgressIndicator())
            : p == null
                ? Column(children: [
                    _TitleRow(title: s.t('profile_title'), onBack: _back),
                    Expanded(child: Center(child: Text(s.t('profile_not_found')))),
                  ])
                // Scrolled by the phone's own browser (the admins' trial, 28.12.2026).
                : browserPagesOn(context, ref)
                    ? browserUserPage(UserPageData(
                        s: s,
                        lang: lang,
                        userId: widget.userId,
                        profile: p,
                        isMe: isMe,
                        signedIn: me != null,
                        online: online,
                        blocked: blocked,
                        emptyForMe: emptyForMe,
                        opening: _opening,
                        details: details,
                        catalog: catalog,
                        services: services,
                        loads: loads,
                        phone: hasPhone ? contactPhone : null,
                        email: hasEmail ? contactEmail : null,
                        role: roleText,
                        country: country?.name(lang),
                        age: age,
                        onBack: _back,
                        onShare: () => _share(s),
                        onMessage: _message,
                        onEditInfo: () => _editInfo(s, details),
                        onCover: (aspect) => changeShopCover(
                            context: context, ref: ref, s: s, userId: widget.userId, current: details?.coverUrl, aspect: aspect),
                        onRefresh: _refresh,
                      ))
                : emptyForMe
                    ? ListView(
                        key: const ValueKey('profile-empty-for-blocked'),
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
                        children: [
                          _TitleRow(title: s.t('profile_title'), onBack: _back),
                          Container(
                            decoration: BoxDecoration(
                              color: AppColors.card,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: AppColors.line),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              const SizedBox(height: _coverHeight, child: ProfileCoverPlaceholder()),
                              Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(children: [
                                  VerifiedCornerAvatar(imageUrl: null, initials: p.initials, verified: false),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Text(p.fullName.isEmpty ? '—' : p.fullName,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: AppColors.text)),
                                  ),
                                ]),
                              ),
                            ]),
                          ),
                          const SizedBox(height: 14),
                          _MenuCard(children: [
                            _MenuRow(
                              icon: Icons.chat_bubble_outline,
                              iconColor: AppColors.online,
                              title: s.t('detail_message_button'),
                              subtitle: s.t('pf_message_sub'),
                              busy: _opening,
                              onTap: _opening ? null : _message,
                            ),
                          ]),
                          const SizedBox(height: 14),
                          _MenuCard(children: [
                            _MenuRow(
                              key: const ValueKey('profile-report'),
                              icon: Icons.flag_outlined,
                              iconColor: AppColors.textSoft,
                              title: s.t('report_button'),
                              subtitle: s.t('rpt_sub'),
                              onTap: () => reportUser(context: context, strings: s, userId: widget.userId),
                            ),
                            _MenuRow(
                              key: const ValueKey('profile-block'),
                              icon: blocked ? Icons.lock_open_outlined : Icons.block,
                              iconColor: blocked ? AppColors.online : AppColors.danger,
                              title: s.t(blocked ? 'ub_unblock' : 'ub_block'),
                              subtitle: s.t(blocked ? 'ub_unblock_sub' : 'ub_block_sub'),
                              onTap: () => confirmAndSetUserBlock(
                                  context: context, ref: ref, s: s, userId: widget.userId, block: !blocked, name: p.fullName),
                            ),
                          ]),
                        ],
                      )
                    : RefreshIndicator(
                    onRefresh: _refresh,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
                      children: [
                        _TitleRow(
                          title: s.t('profile_title'),
                          onBack: _back,
                          action: Row(mainAxisSize: MainAxisSize.min, children: [
                            // Like this profile (owner, 07.11.2026, 0106).
                            if (!isMe) LikeHeart(kind: FavKind.user, id: widget.userId),
                            _SquareButton(
                              icon: Icons.share_outlined,
                              tooltip: s.t('profile_share'),
                              onTap: () => _share(s),
                            ),
                          ]),
                        ),
                        // Same card as the Profile tab, with the cover on top.
                        Container(
                          decoration: BoxDecoration(
                            color: AppColors.card,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: AppColors.line),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(
                                height: _coverHeight,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    // The place / zoom chosen in "Yerini düzəlt" (owner, 29.10.2026).
                                    LayoutBuilder(builder: (context, c) {
                                      _coverWidth = c.maxWidth;
                                      return (details?.coverUrl ?? '').isNotEmpty
                                          ? FramedImage(
                                              key: const ValueKey('profile-cover'),
                                              image: LightNetworkImage(details!.coverUrl!, (c.maxWidth * MediaQuery.devicePixelRatioOf(context) * ImageFraming.of(details.coverUrl).z).round()),
                                              framing: ImageFraming.of(details.coverUrl),
                                              errorBuilder: (_, __, ___) => const ProfileCoverPlaceholder(),
                                            )
                                          : const ProfileCoverPlaceholder();
                                    }),
                                    if (isMe)
                                      Positioned(
                                        right: 10,
                                        bottom: 10,
                                        child: CoverChangeButton(
                                          label: s.t('cover_change'),
                                          onTap: () => _coverMenu(s, details?.coverUrl),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // A verified account: the blue badge on the photo's corner,
                                    // where the online dot was (owner, 07.11.2026).
                                    VerifiedCornerAvatar(imageUrl: p.avatarUrl, initials: p.initials, verified: p.isVerified),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(p.fullName.isEmpty ? '—' : p.fullName,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: AppColors.text)),
                                          const SizedBox(height: 4),
                                          Wrap(
                                            crossAxisAlignment: WrapCrossAlignment.center,
                                            spacing: 6,
                                            children: [
                                              if (roleText != null)
                                                Text(roleText, style: TextStyle(color: AppColors.textSoft, fontSize: 13.5)),
                                              if (age != null) ...[
                                                if (roleText != null) Text('•', style: TextStyle(color: AppColors.textSoft)),
                                                Text(s.t('job_age', {'n': '$age'}),
                                                    key: const ValueKey('profile-public-age'),
                                                    style: TextStyle(color: AppColors.textSoft, fontSize: 13.5)),
                                              ],
                                              if (country != null) ...[
                                                if (roleText != null) Text('•', style: TextStyle(color: AppColors.textSoft)),
                                                Icon(Icons.location_on_outlined, size: 15, color: AppColors.textSoft),
                                                Text(country.name(lang), style: TextStyle(color: AppColors.textSoft, fontSize: 13.5)),
                                              ],
                                            ],
                                          ),
                                          ...[
                                            const SizedBox(height: 8),
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 6,
                                              children: [
                                                // Online / offline where the "Təsdiqlənmiş hesab" pill was
                                                // (owner, 07.11.2026): a round dot + the word.
                                                ProfilePresence(online: online, s: s),
                                                if (p.isEarlyMember)
                                                  _Badge(icon: Icons.star_rounded, label: s.t('badge_early_member'), color: AppColors.accent),
                                              ],
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        // Actions — the same rows as the Profile tab menu.
                        _MenuCard(children: [
                          if (!isMe)
                            _MenuRow(
                              icon: Icons.chat_bubble_outline,
                              iconColor: AppColors.online,
                              title: s.t('detail_message_button'),
                              subtitle: s.t('pf_message_sub'),
                              busy: _opening,
                              onTap: _opening ? null : _message,
                            ),
                          if (!isMe && hasPhone)
                            _MenuRow(
                              icon: Icons.call_outlined,
                              iconColor: AppColors.online,
                              title: s.t('chat_call'),
                              subtitle: contactPhone,
                              onTap: () => showCallOptions(context, s, contactPhone!),
                            ),
                          _MenuRow(
                            icon: Icons.storefront_outlined,
                            iconColor: AppColors.accent,
                            title: s.t('profile_catalog'),
                            subtitle: s.t('pf_catalog_sub', {'n': '${catalog.length}'}),
                            onTap: () => context.pushOnce('/user/${widget.userId}/catalog'),
                          ),
                          if (isMe)
                            _MenuRow(
                              icon: Icons.edit_note,
                              iconColor: AppColors.blue,
                              title: s.t('profile_edit_info'),
                              subtitle: s.t('pf_edit_info_sub'),
                              onTap: () => _editInfo(s, details),
                            ),
                          _MenuRow(
                            icon: Icons.share_outlined,
                            iconColor: AppColors.text,
                            title: s.t('profile_share'),
                            subtitle: s.t('pf_share_sub'),
                            onTap: () => _share(s),
                          ),
                        ]),
                        const SizedBox(height: 14),
                        // Catalog preview (owner always sees the "add" tile).
                        if (catalog.isNotEmpty || isMe)
                          _Section(
                            title: s.t('profile_catalog'),
                            trailing: catalog.isEmpty
                                ? null
                                : TextButton(
                                    onPressed: () => context.pushOnce('/user/${widget.userId}/catalog'),
                                    child: Text('${s.t('catalog_see_all')} ›'),
                                  ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (isMe && catalog.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: Text(s.t('catalog_empty_me'), style: TextStyle(color: AppColors.textSoft, fontSize: 13)),
                                  ),
                                CatalogGrid(userId: widget.userId, limit: 6),
                              ],
                            ),
                          ),
                        // About / hours / address.
                        if (!(details?.isEmpty ?? true) || isMe || hasPhone || hasEmail)
                          _Section(
                            title: s.t('profile_info'),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if ((details?.about ?? '').isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Text(details!.about!, style: const TextStyle(fontSize: 15, height: 1.35)),
                                  ),
                                if ((details?.workHours ?? '').isNotEmpty)
                                  _InfoRow(icon: Icons.schedule_outlined, text: details!.workHours!),
                                if ((details?.address ?? '').isNotEmpty)
                                  _InfoRow(icon: Icons.place_outlined, text: details!.address!),
                                if (hasPhone) _InfoRow(icon: Icons.call_outlined, text: contactPhone!),
                                if (hasEmail) _InfoRow(icon: Icons.mail_outline, text: contactEmail!),
                                if (isMe && (details?.isEmpty ?? true))
                                  Text(s.t('profile_info_empty_me'), style: TextStyle(color: AppColors.textSoft, fontSize: 13)),
                              ],
                            ),
                          ),
                        // Their service(s) → service page.
                        if (services.isNotEmpty) ...[
                          _MenuCard(children: [
                            for (final svc in services)
                              _MenuRow(
                                icon: Icons.home_repair_service_outlined,
                                iconColor: AppColors.accent,
                                title: svc.name,
                                subtitle: s.t('profile_services'),
                                onTap: () => context.pushOnce('/service/${svc.id}'),
                              ),
                          ]),
                          const SizedBox(height: 12),
                        ],
                        _Section(
                          title: s.t('profile_open_loads'),
                          child: loads.when(
                            loading: () => const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator())),
                            error: (_, __) => Text(s.t('home_error_loading')),
                            data: (list) => list.isEmpty
                                ? Text(s.t('profile_no_open_loads'), style: TextStyle(color: AppColors.textSoft))
                                : Column(
                                    children: [
                                      for (final c in list)
                                        Padding(
                                          padding: const EdgeInsets.only(bottom: 8),
                                          child: CargoCard(
                                            cargo: c,
                                            strings: s,
                                            compact: true,
                                            onTap: () => context.pushOnce('/load/${c.id}'),
                                          ),
                                        ),
                                    ],
                                  ),
                          ),
                        ),
                        // "Blok et" at the end (owner, 24.11.2026, 0135).
                        if (!isMe && me != null) ...[
                          const SizedBox(height: 14),
                          _MenuCard(children: [
                            _MenuRow(
                              key: const ValueKey('profile-report'),
                              icon: Icons.flag_outlined,
                              iconColor: AppColors.textSoft,
                              title: s.t('report_button'),
                              subtitle: s.t('rpt_sub'),
                              onTap: () => reportUser(context: context, strings: s, userId: widget.userId),
                            ),
                            _MenuRow(
                              key: const ValueKey('profile-block'),
                              icon: blocked ? Icons.lock_open_outlined : Icons.block,
                              iconColor: blocked ? AppColors.online : AppColors.danger,
                              title: s.t(blocked ? 'ub_unblock' : 'ub_block'),
                              subtitle: s.t(blocked ? 'ub_unblock_sub' : 'ub_block_sub'),
                              onTap: () => confirmAndSetUserBlock(
                                  context: context, ref: ref, s: s, userId: widget.userId, block: !blocked, name: p.fullName),
                            ),
                          ]),
                        ],
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
      ),
    );
  }
}

/// Back button · big title · optional square action (same look as the
/// Profile tab's title row with the settings gear).
class _TitleRow extends StatelessWidget {
  final String title;
  final VoidCallback onBack;
  final Widget? action;
  const _TitleRow({required this.title, required this.onBack, this.action});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 16),
      child: Row(
        children: [
          _SquareButton(icon: Icons.arrow_back, tooltip: MaterialLocalizations.of(context).backButtonTooltip, onTap: onBack),
          const SizedBox(width: 12),
          Expanded(
            child: Text(title, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w600, color: AppColors.text)),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

class _SquareButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  const _SquareButton({required this.icon, required this.tooltip, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppColors.line),
      ),
      child: IconButton(tooltip: tooltip, icon: Icon(icon, color: AppColors.text), onPressed: onTap),
    );
  }
}

/// The profile photo; a verified account has the blue badge on its corner,
/// where the online dot used to be (owner, 07.11.2026).
class VerifiedCornerAvatar extends StatelessWidget {
  final String? imageUrl;
  final String initials;
  final bool verified;
  const VerifiedCornerAvatar({super.key, this.imageUrl, required this.initials, required this.verified});

  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, children: [
        UserAvatar(imageUrl: imageUrl, initials: initials, radius: 44),
        if (verified)
          Positioned(
            right: -1,
            bottom: -1,
            child: Container(
              key: const ValueKey('profile-verified-corner'),
              decoration: BoxDecoration(
                color: AppColors.card,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.card, width: 2),
              ),
              child: Icon(Icons.verified, size: 26, color: AppColors.blue),
            ),
          ),
      ]);
}

/// A green (online) or grey (offline) dot with its word, where the
/// "Təsdiqlənmiş hesab" pill used to be (owner, 07.11.2026).
class ProfilePresence extends StatelessWidget {
  final bool online;
  final AppStrings s;
  const ProfilePresence({super.key, required this.online, required this.s});

  @override
  Widget build(BuildContext context) {
    final c = online ? AppColors.online : AppColors.textSoft;
    return Container(
      key: ValueKey(online ? 'profile-presence-online' : 'profile-presence-offline'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(s.t(online ? 'presence_online' : 'presence_offline'),
            style: TextStyle(color: c, fontSize: 12.5, fontWeight: FontWeight.w400)),
      ]),
    );
  }
}

class _Badge extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  const _Badge({required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 5),
          Text(label, style: TextStyle(color: color, fontSize: 12.5, fontWeight: FontWeight.w400)),
        ],
      ),
    );
  }
}

class _MenuCard extends StatelessWidget {
  final List<Widget> children;
  const _MenuCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final bool busy;
  const _MenuRow({super.key, required this.icon, required this.iconColor, required this.title, this.subtitle, this.onTap, this.busy = false});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: iconColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
              child: busy
                  ? const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(icon, color: iconColor, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.text)),
                  if ((subtitle ?? '').isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(subtitle!, style: TextStyle(fontSize: 13, color: AppColors.textSoft)),
                  ],
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: AppColors.textSoft),
          ],
        ),
      ),
    );
  }
}

/// The cover before a picture is chosen (also on Profil, 04.11.2026).
List<Color> profileCoverGround() => AppColors.isDay
    ? [const Color(0xFFBFE3EC), const Color(0xFFE2F1F5), AppColors.background]
    : [const Color(0xFF0F4C5C), const Color(0xFF14323F), AppColors.background];

class ProfileCoverPlaceholder extends StatelessWidget {
  const ProfileCoverPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: profileCoverGround(),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;
  const _Section({required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600))),
                if (trailing != null) trailing!,
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const _InfoRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.textSoft),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 15))),
        ],
      ),
    );
  }
}

/// About / working hours / address editor for my own profile.
class _EditInfoSheet extends ConsumerStatefulWidget {
  final AppStrings s;
  final ProfileDetails? details;
  const _EditInfoSheet({required this.s, required this.details});

  @override
  ConsumerState<_EditInfoSheet> createState() => _EditInfoSheetState();
}

class _EditInfoSheetState extends ConsumerState<_EditInfoSheet> {
  late final _about = TextEditingController(text: widget.details?.about ?? '');
  late final _hours = TextEditingController(text: widget.details?.workHours ?? '');
  late final _address = TextEditingController(text: widget.details?.address ?? '');
  bool _saving = false;

  @override
  void dispose() {
    _about.dispose();
    _hours.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    try {
      await ref.read(profilePageRepositoryProvider).saveDetails(about: _about.text, workHours: _hours.text, address: _address.text);
      nav.pop(true);
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(widget.s.t('error_generic'))));
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    InputDecoration deco(String label, String hint) =>
        InputDecoration(labelText: label, hintText: hint, border: const OutlineInputBorder());
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s.t('profile_edit_info'), style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 14),
              TextField(
                controller: _about,
                maxLines: 4,
                maxLength: 500,
                inputFormatters: [LengthLimitingTextInputFormatter(500)],
                decoration: deco(s.t('profile_about'), s.t('profile_about_hint')),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _hours,
                maxLength: 120,
                inputFormatters: [LengthLimitingTextInputFormatter(120)],
                decoration: deco(s.t('profile_work_hours'), s.t('profile_work_hours_hint')),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _address,
                maxLength: 200,
                inputFormatters: [LengthLimitingTextInputFormatter(200)],
                decoration: deco(s.t('profile_address'), s.t('profile_address_hint')),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(s.t('catalog_save')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
