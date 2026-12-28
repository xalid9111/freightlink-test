import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/router/floating_nav.dart';
import '../../../../core/router/guest_access.dart';
import '../../../../core/router/safe_navigation.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/theme_mode.dart';
import '../../../../core/theme/ui_scale.dart';
import '../../../../core/utils/light_image.dart' show avatarLightUrl, storageLightUrl;
import '../../../../core/widgets/framed_image.dart' show ImageFraming;
import '../../../adbiz/presentation/adbiz_widgets.dart' show utepLogoAsset;
import '../../../ads/presentation/public_profile_screen.dart' show profileCoverGround;
import '../../../cargo/presentation/browser_loads/browser_loads_html.dart';
import '../../../cargo/presentation/browser_loads/browser_parts.dart';
import '../../../cargo/presentation/browser_loads/browser_view_stub.dart'
    if (dart.library.js_interop) '../../../cargo/presentation/browser_loads/browser_view_web.dart';
import '../../../favorites/favorites.dart';
import '../../../notices/notices.dart' show noticeBadgeLabel, unreadNoticesProvider;
import '../../../verified/verified_account.dart' show VerifiedView;
import '../../data/activities_repository.dart';
import '../../domain/activities.dart';
import '../widgets/activity_buttons.dart';
import 'browser_profile_data.dart';
import 'browser_profile_html.dart';

final _css = browserPageCss(asset: browserAssetUrl) + profilePageCss;

Map<String, String> _vars(BuildContext context, {required double top, required double bottom, double coverWidth = 340}) {
  final scheme = Theme.of(context).colorScheme;
  final ground = profileCoverGround();
  return {
    ...browserColorVars(context),
    '--pt0': '${top}px',
    '--pb': '${bottom}px',
    '--big': MediaQuery.textScalerOf(context).scale(100) > 100.5 ? '1' : '0',
    '--dg': cssColor(AppColors.danger),
    '--oe': cssColor(scheme.onError),
    '--ac10': cssColor(AppColors.accent, 0.10),
    '--ac18': cssColor(AppColors.accent, 0.18),
    '--sc': cssColor(scheme.secondaryContainer),
    '--os': cssColor(scheme.onSecondaryContainer),
    // From corner to corner of a box [coverWidth] × 120, as Flutter draws it.
    '--cv': 'linear-gradient(${(90 + math.atan2(120, coverWidth) * 180 / math.pi).toStringAsFixed(2)}deg,${ground.map(cssColor).join(',')})',
  };
}

List<ProfileRowHtml> _rows(List<ProfileRowView> rows) => [
      for (final r in rows)
        ProfileRowHtml(
          icon: r.icon.codePoint,
          color: cssColor(r.iconColor),
          ground: cssColor(r.iconColor, 0.12),
          title: r.title,
          subtitle: r.subtitle,
          titleColor: r.titleColor == null ? null : cssColor(r.titleColor!),
          badge: r.badge,
        ),
    ];

String _card(String group, List<ProfileRowView> rows, [String before = '']) =>
    '<div class="pfc">$before${profileRowsHtml(group, _rows(rows), Icons.chevron_right.codePoint)}</div>';

/// A tap on the row "group/number".
void _tapRow(Map<String, List<ProfileRowView>> groups, String value) {
  final at = value.split('/');
  final rows = groups[at.first] ?? const <ProfileRowView>[];
  final i = int.tryParse(at.last) ?? -1;
  if (i >= 0 && i < rows.length) rows[i].onTap();
}

/// Profil on the phone with the browser's own scrolling (owner, 28.12.2026 —
/// the admins' trial, the same switch as Yüklər). The card, the rows and what
/// they do come from ProfileScreen, the same ones as on the classic page.
class BrowserProfilePage extends ConsumerStatefulWidget {
  final AppStrings strings;
  final ProfileCardView card;
  final VerifiedView verified;

  /// One card each, on top.
  final List<List<ProfileRowView>> entries;

  /// UTEP Reklam: the company's name and its rows (null = no such account).
  final ({String name, List<ProfileRowView> rows})? adbiz;

  /// An admin's card (null = not an admin).
  final ({String title, String pill, List<ProfileRowView> rows})? admin;
  final List<ProfileRowView> account;
  const BrowserProfilePage({
    super.key,
    required this.strings,
    required this.card,
    required this.verified,
    required this.entries,
    required this.adbiz,
    required this.admin,
    required this.account,
  });

  @override
  ConsumerState<BrowserProfilePage> createState() => _BrowserProfilePageState();
}

class _BrowserProfilePageState extends ConsumerState<BrowserProfilePage> {
  /// The knob is on its way over (DayNightToggle).
  bool _sliding = false;

  AppStrings get s => widget.strings;

  Map<String, List<ProfileRowView>> get _groups => {
        for (final (i, rows) in widget.entries.indexed) 'e$i': rows,
        if (widget.adbiz case final a?) 'adbiz': a.rows,
        if (widget.admin case final a?) 'admin': a.rows,
        'account': widget.account,
      };

  void _tap(String action, String value, double aspect) {
    switch (action) {
      case 'row':
        _tapRow(_groups, value);
      case 'photo':
        widget.card.onPhoto();
      case 'cover':
        widget.card.onCover(aspect);
      case 'verify':
        widget.verified.activate();
      case 'day-night':
        if (_sliding) return;
        setState(() => _sliding = true);
        final next = !AppColors.isDay;
        // The knob slides first, then the colours change (as DayNightToggle).
        Timer(const Duration(milliseconds: 220), () => chooseTheme(day: next));
      case 'text-size':
        final i = int.tryParse(value) ?? 0;
        if (i >= 1 && i <= AppUiScale.values.length) ref.read(uiScaleProvider.notifier).choose(AppUiScale.values[i - 1]);
      case 'bell':
        if (!askSignIn(context)) context.pushOnce('/notifications');
      case 'favorites':
        openFavorites(context, FavTab.profiles);
      case 'settings':
        context.pushOnce('/settings');
    }
  }

  String _topHtml() {
    final unread = ref.watch(unreadNoticesProvider);
    return profileTopHtml(
      title: s.t('profile_title'),
      day: AppColors.isDay != _sliding,
      sliding: _sliding,
      icons: (
        sun: Icons.wb_sunny_outlined.codePoint,
        moon: Icons.dark_mode_outlined.codePoint,
        bell: (unread > 0 ? Icons.notifications : Icons.notifications_none).codePoint,
        heart: Icons.favorite_border.codePoint,
        gear: Icons.settings_outlined.codePoint,
      ),
      labels: (
        day: s.t(AppColors.isDay ? 'desk_light_mode' : 'desk_dark_mode'),
        bell: s.t('ntf_title'),
        heart: s.t('fav_title'),
        gear: s.t('settings_title'),
      ),
      unread: unread > 0 ? noticeBadgeLabel(unread) : null,
      // Measured again when the text size changes.
      scale: '${MediaQuery.textScalerOf(context).scale(1)}',
    );
  }

  String _cardHtml(double width) {
    final c = widget.card, v = widget.verified;
    final cover = (c.coverUrl ?? '').isEmpty ? null : c.coverUrl;
    final at = ImageFraming.of(cover), face = ImageFraming.of(c.avatarUrl);
    final blue = AppColors.blue;
    final badge = profilePillHtml(Icons.verified.codePoint, s.t('pf_verified_account'), cssColor(blue, v.verified ? 1 : 0.45),
        cssColor(blue, v.verified ? 0.14 : 0.07));
    final offer = v.verified
        ? ''
        : '<div class="psl">${esc(s.t('vf_slogan'))}</div>'
            '${v.offer == null ? '' : '<button type="button" class="pva tap"${v.busy ? ' disabled' : ' ${tapAttr('verify')}'}>'
                '${v.busy ? '<i class="spin"></i>' : iconHtml(Icons.workspace_premium_outlined.codePoint, 16)}<span>${esc(v.offer)}</span></button>'}';
    return profileCardHtml(
      cover: profileCoverHtml(
        url: cover,
        light: cover == null
            ? null
            : storageLightUrl(cover, (width * MediaQuery.devicePixelRatioOf(context) * at.z).round().clamp(320, 2400)),
        ax: at.ax,
        ay: at.ay,
        z: at.z,
      ),
      avatar: avatarHtml(
        url: c.avatarUrl,
        lightUrl: c.avatarUrl == null ? null : avatarLightUrl(c.avatarUrl!, (44 * 6 * face.z).round().clamp(1, 1600)),
        initials: c.initials,
        radius: 44,
        ax: face.ax,
        ay: face.ay,
        z: face.z,
      ),
      name: c.name,
      role: c.role,
      country: c.country,
      badges: '$badge$offer${c.early ? '<div class="early">${profilePillHtml(Icons.star_rounded.codePoint, s.t('badge_early_member'), 'var(--ac)', cssColor(AppColors.accent, 0.14))}</div>' : ''}',
      uploading: c.uploading,
      icons: (
        coverCamera: Icons.photo_camera_outlined.codePoint,
        camera: Icons.photo_camera.codePoint,
        place: Icons.location_on_outlined.codePoint,
      ),
      labels: (cover: s.t('profile_change_cover'), photo: s.t('profile_change_photo')),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        // The card's inside: the page's 16 + the card's 1 px line on each side.
        final width = box.maxWidth - 34;
        final adbiz = widget.adbiz, admin = widget.admin;
        return BrowserPageView(
          key: const ValueKey('browser-profile'),
          cls: 'prf',
          css: _css,
          vars: _vars(context, top: 12, bottom: 32 + MediaQuery.paddingOf(context).bottom, coverWidth: width),
          day: AppColors.isDay,
          guardHeight: FloatingNavScope.of(context),
          onTap: (a, v) => _tap(a, v, width / 120),
          onNearEnd: () {},
          onScrolling: (_) {},
          blocks: [
            PageBlock('top', _topHtml()),
            PageBlock('card', cls: 'm14', _cardHtml(width)),
            for (final (i, rows) in widget.entries.indexed) PageBlock('e$i', cls: i == 0 ? 'm14' : 'm12', _card('e$i', rows)),
            if (adbiz != null)
              PageBlock(
                  'adbiz',
                  cls: 'm26',
                  _card(
                      'adbiz',
                      adbiz.rows,
                      '<div class="pfu"><img src="${esc(browserAssetUrl(utepLogoAsset(Theme.of(context).brightness)))}" alt="">'
                          '<b>${esc(adbiz.name)}</b></div>')),
            if (admin != null)
              PageBlock(
                  'admin',
                  cls: adbiz == null ? 'm26' : 'm14',
                  '<div class="pfo">${profileGroupTitleHtml(Icons.workspace_premium.codePoint, admin.title, color: cssColor(AppColors.vipGold), pill: admin.pill)}'
                      '${_card('admin', admin.rows)}</div>'),
            PageBlock(
                'account',
                cls: adbiz == null && admin == null ? 'm26' : 'm14',
                _card(
                    'account',
                    widget.account,
                    profileGroupTitleHtml(Icons.settings.codePoint, s.t('pf_account_group')) +
                        profileTextSizeHtml(
                            icon: Icons.format_size.codePoint, title: s.t('text_size_title'), level: ref.watch(uiScaleProvider).level))),
          ],
        );
      });
}

/// "Mənim fəaliyyətim" the same way; its top line stays the classic one.
class BrowserActivityPage extends ConsumerWidget {
  final AppStrings strings;
  final List<ProfileRowView> rows;
  const BrowserActivityPage({super.key, required this.strings, required this.rows});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(myActivitiesProvider).valueOrNull ?? const <Activity>{};
    final blue = cssColor(AppColors.blue);
    return BrowserPageView(
      key: const ValueKey('browser-activity'),
      cls: 'prf',
      css: _css,
      vars: _vars(context, top: 8, bottom: 32),
      day: AppColors.isDay,
      guardHeight: FloatingNavScope.of(context),
      onTap: (action, value) {
        if (action == 'row') return _tapRow({'rows': rows}, value);
        for (final a in Activity.values) {
          if (action == 'activity' && a.wire == value) unawaited(tapActivity(context, ref, strings, a));
        }
      },
      onNearEnd: () {},
      onScrolling: (_) {},
      blocks: [
        PageBlock(
            'roles',
            '<div class="pfc">${profileGroupTitleHtml(Icons.layers_outlined.codePoint, strings.t('pf_activity_roles'), color: blue)}'
                '${activityGridHtml([
                  for (final a in Activity.values)
                    (id: a.wire, icon: activityIcon(a).codePoint, label: strings.t(a.labelKey), on: on.contains(a)),
                ])}</div>'),
        PageBlock(
            'rows',
            cls: 'm14',
            _card('rows', rows,
                profileGroupTitleHtml(Icons.grid_view_rounded.codePoint, strings.t('pf_activity_sections'), color: blue))),
      ],
    );
  }
}
