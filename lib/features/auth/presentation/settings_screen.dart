import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/feedback/wheel_feedback.dart';
import '../../../core/legal/legal_links.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/localization/locale_controller.dart';
import '../../../core/localization/localization_service.dart';
import '../../../core/notify/message_alert.dart';
import '../../../core/notify/notify_settings.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_mode.dart';
import '../../../core/widgets/text_size_picker.dart';
import '../../../core/layout/desktop_layout.dart';
import '../../../core/layout/desktop_preview.dart';
import 'providers/auth_providers.dart';
import '../../../core/router/safe_navigation.dart';
import '../../../core/perf/scroll_perf.dart';
import '../../../core/perf/display_prefs.dart';
import '../../../core/notify/push_settings.dart';

/// Each language in its own native name (deliberately not translated).
String languageName(Locale l) => switch (l.languageCode) {
      'az' => 'Azərbaycanca',
      'tr' => 'Türkçe',
      'ru' => 'Русский',
      'en' => 'English',
      'ka' => 'ქართული',
      'zh' => '简体中文',
      _ => l.languageCode,
    };

/// Every language as a button; the choice applies at once and is saved.
Future<void> showLanguagePicker(BuildContext context, WidgetRef ref, AppStrings strings) {
  final current = ref.read(currentLocaleProvider);
  return showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(strings.t('profile_language_choose'), style: Theme.of(ctx).textTheme.titleMedium),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final l in LocalizationService.supportedLocales)
                  l.languageCode == current.languageCode
                      ? FilledButton.icon(
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(Icons.check, size: 18),
                          label: Text(languageName(l)),
                        )
                      : OutlinedButton(
                          onPressed: () {
                            ref.read(currentLocaleProvider.notifier).setLocale(l);
                            Navigator.of(ctx).pop();
                          },
                          child: Text(languageName(l)),
                        ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Day mode is offered to everyone (every screen is adapted, owner
/// 18.10.2026). false = only admins see the switch again.
const kDayModeForEveryone = true;

/// Ayarlar: notifications & sounds, haptic, language, appearance,
/// password, privacy.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final locale = ref.watch(currentLocaleProvider);
    final ns = ref.watch(notifySettingsProvider);
    final nc = ref.read(notifySettingsProvider.notifier);
    final haptic = ref.watch(wheelSettingsProvider).haptic;

    return Scaffold(
      appBar: AppBar(title: Text(s.t('settings_title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _Section(
            icon: Icons.notifications,
            title: s.t('settings_notifications'),
            children: [
              _SwitchRow(icon: Icons.local_shipping_outlined, label: s.t('settings_notif_cargo'), value: ns.cargoNotify, onChanged: nc.setCargoNotify),
              _SwitchRow(icon: Icons.volume_up_outlined, label: s.t('settings_sound_cargo'), value: ns.cargoSound, onChanged: nc.setCargoSound),
              _SwitchRow(icon: Icons.chat_outlined, label: s.t('settings_notif_msg'), value: ns.msgNotify, onChanged: nc.setMsgNotify),
              _SwitchRow(icon: Icons.volume_up_outlined, label: s.t('settings_sound_msg'), value: ns.msgSound, onChanged: nc.setMsgSound),
              _SwitchRow(
                icon: Icons.vibration,
                label: s.t('settings_haptic'),
                value: haptic,
                onChanged: (v) => ref.read(wheelSettingsProvider.notifier).setHaptic(v),
              ),
              // "Səsi yoxla" (owner, 13.11.2026): plays the message sound
              // inside the tap (so the browser allows sound from then on),
              // asks for notifications and says what the browser allows.
              _LinkRow(
                key: const ValueKey('settings-test-sound'),
                icon: Icons.notifications_active_outlined,
                label: s.t('settings_test_sound'),
                onTap: () {
                  final perm = testNotifySound();
                  final key = switch (perm) {
                    'granted' => 'settings_test_sound_ok',
                    'denied' => 'settings_test_sound_denied',
                    'default' => 'settings_test_sound_ask',
                    _ => 'settings_test_sound_no_notify',
                  };
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(SnackBar(duration: const Duration(seconds: 6), content: Text(s.t(key))));
                },
              ),
              // Web Push (owner, 14.11.2026, SQL 0121): also while the app is closed.
              const PushSettingsCard(),
            ],
          ),
          const SizedBox(height: 14),
          _Section(
            icon: Icons.language,
            iconColor: AppColors.accent,
            title: s.t('settings_lang_region'),
            children: [
              _LinkRow(
                icon: Icons.translate,
                label: s.t('settings_app_language'),
                value: languageName(locale),
                onTap: () => showLanguagePicker(context, ref, s),
              ),
            ],
          ),
          if (kDayModeForEveryone || ref.watch(currentUserProvider)?.role == AppConstants.roleAdmin) ...[
            const SizedBox(height: 14),
            _Section(
              icon: AppColors.isDay ? Icons.light_mode : Icons.dark_mode,
              iconColor: AppColors.accent,
              title: s.t('settings_appearance'),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: SegmentedButton<bool>(
                    key: const ValueKey('theme-mode'),
                    segments: [
                      ButtonSegment(value: false, icon: const Icon(Icons.dark_mode_outlined), label: Text(s.t('theme_night'))),
                      ButtonSegment(value: true, icon: const Icon(Icons.light_mode_outlined), label: Text(s.t('theme_day'))),
                    ],
                    selected: {AppColors.isDay},
                    showSelectedIcon: false,
                    onSelectionChanged: (v) => chooseTheme(day: v.first),
                  ),
                ),
                // Display size: applied at once on every page, kept on this device.
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                  child: Column(
                    children: [
                      Text(s.t('text_size_title'), style: TextStyle(color: AppColors.textSoft, fontSize: 13, fontWeight: FontWeight.w400)),
                      const SizedBox(height: 8),
                      // 1—2—3—4—5 (owner, 24.10.2026); same picker as in Profil.
                      const TextSizePicker(),
                    ],
                  ),
                ),
                // "FPS artırıcı" (owner, 16.11.2026): sharpness 1x · 2x · 3x and
                // frame rate 30 · (40) · Maks, kept on this device. Only the site
                // (web/index.html applies it); in a phone app it would do nothing.
                if (kIsWeb) DisplaySpeedSettings(s: s),
              ],
            ),
          ],
          // Scroll meter + test switches — admins only, this device only
          // (owner, 16.11.2026). Admin texts in Azerbaijani.
          if (ref.watch(currentUserProvider)?.role == AppConstants.roleAdmin) ...[
            const SizedBox(height: 14),
            _Section(
              icon: Icons.speed,
              iconColor: AppColors.accent,
              title: 'Sürətölçən (admin)',
              children: [
                for (final (key, label) in const [
                  ('meter', 'Sürətölçəni göstər (kadr / saniyə)'),
                  ('resample', 'Sınaq: toxunuşu hamarla (titrəməyə qarşı)'),
                  ('map', 'Sınaq: xəritəni dayandır'),
                  ('img', 'Sınaq: kart şəkillərini gizlət'),
                  ('feed', 'Sınaq: Yüklər və TIR Bazarı səhifələrinin yeni sürüşməsi'),
                ])
                  ValueListenableBuilder<bool>(
                    valueListenable: PerfFlags.all[key]!,
                    builder: (context, on, _) => SwitchListTile(
                      key: ValueKey('perf-$key'),
                      value: on,
                      onChanged: (v) => PerfFlags.set(key, v),
                      activeThumbColor: Colors.white,
                      activeTrackColor: AppColors.accentFill,
                      title: Text(label, style: TextStyle(color: AppColors.text, fontSize: 14)),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Text('Yalnız bu cihazda. Zəif sürüşmələr hamıda avtomatik Admin → AutoFix-ə yazılır.',
                      style: TextStyle(color: AppColors.textSoft, fontSize: 12.5)),
                ),
              ],
            ),
          ],
          // Desktop preview on a phone — test only, admins (owner, 19.10.2026).
          if (ref.watch(currentUserProvider)?.role == AppConstants.roleAdmin &&
              (ref.watch(desktopPreviewProvider) || !isDesktopLayout(context))) ...[
            const SizedBox(height: 14),
            _Section(
              icon: Icons.desktop_windows_outlined,
              iconColor: AppColors.accent,
              title: s.t('desk_preview_title'),
              children: [
                SwitchListTile(
                  key: const ValueKey('desktop-preview-switch'),
                  value: ref.watch(desktopPreviewProvider),
                  onChanged: (v) => ref.read(desktopPreviewProvider.notifier).set(v),
                  activeThumbColor: Colors.white,
                  activeTrackColor: AppColors.accentFill,
                  title: Text(s.t('desk_preview_hint'), style: TextStyle(color: AppColors.textSoft, fontSize: 13, height: 1.35)),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          _Section(
            icon: Icons.lock,
            title: s.t('settings_privacy_security'),
            children: [
              _LinkRow(icon: Icons.lock_outline, label: s.t('pw_change_title'), onTap: () => context.pushOnce('/change-password')),
              _LinkRow(icon: Icons.verified_user_outlined, label: s.t('settings_privacy_policy'), onTap: () => openLegalPage(LegalPage.privacy, locale.languageCode)),
              _LinkRow(
                key: const ValueKey('settings-terms'),
                icon: Icons.description_outlined,
                label: s.t('settings_terms'),
                onTap: () => openLegalPage(LegalPage.terms, locale.languageCode),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(s.t('settings_notif_note'), style: TextStyle(color: AppColors.textSoft, fontSize: 12, height: 1.35)),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final String title;
  final List<Widget> children;
  const _Section({required this.icon, required this.title, required this.children, this.iconColor});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        child: Row(
          children: [
            Icon(icon, color: iconColor ?? AppColors.text, size: 24),
            const SizedBox(width: 14),
            Expanded(child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600))),
          ],
        ),
      ),
    ];
    for (final c in children) {
      rows.add(Divider(height: 1, indent: 16, endIndent: 16, color: AppColors.line));
      rows.add(c);
    }
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: rows),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _SwitchRow({required this.icon, required this.label, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 10, 6),
        child: Row(
          children: [
            Icon(icon, color: AppColors.textSoft, size: 22),
            const SizedBox(width: 14),
            Expanded(child: Text(label, style: const TextStyle(fontSize: 15))),
            Switch(
              value: value,
              onChanged: onChanged,
              activeTrackColor: AppColors.accentFill,
              thumbColor: const WidgetStatePropertyAll(Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? value;
  final VoidCallback onTap;
  const _LinkRow({super.key, required this.icon, required this.label, required this.onTap, this.value});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 15, 12, 15),
        child: Row(
          children: [
            Icon(icon, color: AppColors.textSoft, size: 22),
            const SizedBox(width: 14),
            Expanded(child: Text(label, style: const TextStyle(fontSize: 15))),
            if (value != null) ...[
              Text(value!, style: TextStyle(color: AppColors.textSoft, fontSize: 14)),
              const SizedBox(width: 6),
            ],
            Icon(Icons.chevron_right, color: AppColors.textSoft),
          ],
        ),
      ),
    );
  }
}
