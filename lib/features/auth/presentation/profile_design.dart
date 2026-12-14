import 'package:flutter/material.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_mode.dart' show chooseTheme;
import '../../../core/widgets/design_face.dart';
import '../../cargo/presentation/widgets/cargo_picture.dart' show HeaderCircle;
import '../../favorites/favorites.dart' show openFavorites, FavTab;
import '../../notices/notices.dart' show NoticeBell;

// Profil on the phone's design (owner's pictures, 14.12.2026): the orange
// "Profil" with the ☀ / ☾ switch, 🔔 and ❤️ on a thin orange line; the
// picture, name and role pills, the cover box with its camera, the country;
// every entry as a round icon over the left end of a capsule; the admin's
// and the account's groups as a round icon with a title and small rows.

Color profileDesignGround() => AppColors.isDay ? AppColors.background : Colors.black;

BoxDecoration profileDesignBand() => BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: AppColors.isDay
            ? const [Colors.white, AppColors.designDayLight]
            : const [AppColors.designCardNightTop, AppColors.designCardNightBottom],
      ),
    );

class ProfileDesignHeader extends StatelessWidget {
  final AppStrings s;
  const ProfileDesignHeader({super.key, required this.s});

  @override
  Widget build(BuildContext context) => SizedBox(
        key: const ValueKey('pf-design-header'),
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
                    child: Text(s.t('profile_title'),
                        key: const ValueKey('pf-design-title'),
                        maxLines: 1,
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: AppColors.designAccent)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              DayNightSwitch(s: s),
              const SizedBox(width: 10),
              NoticeBell(
                strings: s,
                size: 21,
                frame: (icon, onTap, tip) => HeaderCircle(key: const ValueKey('notice-bell'), tooltip: tip, onTap: onTap, child: icon),
              ),
              const SizedBox(width: 10),
              HeaderCircle(
                key: const ValueKey('profile-favorites'),
                tooltip: s.t('fav_title'),
                onTap: () => openFavorites(context, FavTab.profiles),
                child: Icon(Icons.favorite_border, size: 21, color: AppColors.accent),
              ),
            ]),
          ),
        ]),
      );
}

/// ☀ | ☾ — the same choice as Ayarlar → Gündüz / Gecə (chooseTheme: kept
/// on the device, the page reloads in the new colours).
class DayNightSwitch extends StatelessWidget {
  final AppStrings s;
  const DayNightSwitch({super.key, required this.s});

  @override
  Widget build(BuildContext context) {
    final day = AppColors.isDay;
    Widget half(bool forDay) {
      final on = forDay == day;
      return Semantics(
        button: true,
        selected: on,
        label: s.t(forDay ? 'theme_day' : 'theme_night'),
        child: GestureDetector(
          key: ValueKey(forDay ? 'pf-theme-day' : 'pf-theme-night'),
          behavior: HitTestBehavior.opaque,
          onTap: on ? null : () => chooseTheme(day: forDay),
          child: SizedBox(
            width: 44,
            height: 30,
            child: on
                ? DesignFace(
                    on: true,
                    radius: 15,
                    rim: 2.5,
                    child: Center(child: Icon(forDay ? Icons.wb_sunny : Icons.nightlight_round, size: 18, color: Colors.white)),
                  )
                : Center(
                    child: Icon(forDay ? Icons.wb_sunny_outlined : Icons.nightlight_round,
                        size: 19, color: forDay ? AppColors.vipGold : AppColors.vipGold)),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: SizedBox(
        key: const ValueKey('pf-theme-switch'),
        height: 36,
        child: DesignFace(
          on: false,
          radius: 18,
          rim: 3,
          child: Row(mainAxisSize: MainAxisSize.min, children: [half(true), half(false)]),
        ),
      ),
    );
  }
}

/// A raised pill with one line (the name, the role).
class ProfileDesignPill extends StatelessWidget {
  final String text;
  const ProfileDesignPill({super.key, required this.text});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 34,
        child: DesignFace(
          on: false,
          radius: 10,
          rim: 3,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(text, maxLines: 1, style: TextStyle(fontSize: 15, color: AppColors.textSoft)),
              ),
            ),
          ),
        ),
      );
}

/// "Bəyənmə ☆☆☆☆☆" — admins only, a look at the place it will take
/// (owner, 14.12.2026: "bəyənmə sadəcə adminlərdə görünsün, sonra
/// bəyənmələri əlavə edərik"). No value: there are no likes yet, so no
/// star is filled (nothing made up).
class ProfileLikesPreview extends StatelessWidget {
  final AppStrings s;
  const ProfileLikesPreview({super.key, required this.s});

  @override
  Widget build(BuildContext context) => FittedBox(
        key: const ValueKey('pf-likes-preview'),
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(s.t('pf_likes'), style: TextStyle(fontSize: 13, letterSpacing: 2, color: AppColors.textSoft)),
          const SizedBox(width: 6),
          for (var i = 0; i < 5; i++) Icon(Icons.star_rounded, size: 20, color: AppColors.textSoft.withValues(alpha: 0.45)),
        ]),
      );
}

/// One entry: the round icon over the left end of a capsule with the title,
/// the subtitle and ›; a red count before › when something waits.
class ProfileDesignRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final int badge;
  final VoidCallback onTap;
  const ProfileDesignRow({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.badge = 0,
  });

  static const double circle = 64;

  @override
  Widget build(BuildContext context) {
    final night = !AppColors.isDay;
    final textRoom = MediaQuery.textScalerOf(context).scale(50) + 20;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SizedBox(
        // Always the whole width (a loose parent shrank the Mesajlar rows).
        width: double.infinity,
        height: textRoom > circle + 6 ? textRoom : circle + 6,
        child: Stack(alignment: Alignment.centerLeft, children: [
          Positioned(
            left: circle / 2,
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
                          : const [Colors.white, AppColors.designDayLight],
                    ),
                    border: Border.all(color: night ? AppColors.designCardLineNight : AppColors.designDayDark),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(circle / 2 + 12, 4, 6, 4),
                    child: Row(children: [
                      Expanded(
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: AppColors.text)),
                          if ((subtitle ?? '').isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(subtitle!,
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: AppColors.textSoft)),
                          ],
                        ]),
                      ),
                      if (badge > 0) _Count(badge),
                      Icon(Icons.chevron_right, size: 26, color: AppColors.textSoft),
                    ]),
                  ),
                ),
              ),
            ),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: SizedBox(
              width: circle,
              height: circle,
              child: DesignFace(on: false, circle: true, rim: 4, child: Center(child: Icon(icon, size: 28, color: iconColor))),
            ),
          ),
        ]),
      ),
    );
  }
}

/// A group's head: the round icon and the title in capitals (BAŞ ADMİN …).
class ProfileDesignGroup extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final List<Widget> children;
  const ProfileDesignGroup({super.key, required this.icon, required this.iconColor, required this.title, required this.children});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            SizedBox(
              width: ProfileDesignRow.circle,
              height: ProfileDesignRow.circle,
              child: DesignFace(on: false, circle: true, rim: 4, child: Center(child: Icon(icon, size: 30, color: iconColor))),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(title.toUpperCase(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: AppColors.text)),
            ),
          ]),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: ProfileDesignRow.circle / 2 + 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
          ),
        ]),
      );
}

/// A small row inside a group: the icon in a small box, the title and ›.
class ProfileDesignSmallRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final Color? titleColor;
  final int badge;
  final VoidCallback onTap;
  const ProfileDesignSmallRow({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.onTap,
    this.titleColor,
    this.badge = 0,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Ink(
              decoration: DesignBox.decoration(radius: 14),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 6, 8),
                child: Row(children: [
                  SizedBox(
                    width: 38,
                    height: 38,
                    child: DesignFace(on: false, radius: 9, rim: 2, child: Center(child: Icon(icon, size: 20, color: iconColor))),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w400, color: titleColor ?? AppColors.text)),
                  ),
                  if (badge > 0) _Count(badge),
                  Icon(Icons.chevron_right, size: 24, color: AppColors.textSoft),
                ]),
              ),
            ),
          ),
        ),
      );
}

class _Count extends StatelessWidget {
  final int n;
  const _Count(this.n);

  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('pf-badge'),
        margin: const EdgeInsets.only(left: 6, right: 2),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(color: AppColors.danger, borderRadius: BorderRadius.circular(10)),
        child: Text(n > 99 ? '99+' : '$n', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.white)),
      );
}
