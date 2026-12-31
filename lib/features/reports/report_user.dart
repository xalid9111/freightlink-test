import 'package:flutter/material.dart';

import '../../core/config/supabase_config.dart';
import '../../core/localization/app_strings.dart';
import '../../core/router/guest_access.dart';
import '../../core/theme/app_theme.dart';
import '../../services/share_link.dart' show appPageLink;

/// "Şikayət et" on a person or a message (owner, 26.12.2026, the stores'
/// rules). Written into public.reports (0012, only one's own, status
/// 'new'); the admins see it in Admin → Şikayətlər with the
/// "İstifadəçiyə bax" button, so a message is reported as its writer's
/// (target_type 'user') with the message quoted in the details.
const kUserReportReasons = ['abuse', 'inappropriate', 'fraud', 'spam', 'other'];

String userReportReasonKey(String r) => switch (r) {
      'fraud' || 'other' => 'report_reason_$r',
      _ => 'rpt_$r',
    };

/// The row that is stored (pure, tested).
Map<String, dynamic> userReportRow({
  required String userId,
  required String reason,
  String details = '',
  String? messageId,
  String? messageText,
  String targetType = 'user',
  String? about,
}) {
  var quoted = (messageText ?? '').trim();
  if (quoted.length > 500) quoted = '${quoted.substring(0, 500)}…';
  final text = [
    if (details.trim().isNotEmpty) details.trim(),
    if (about != null) about,
    if (messageId != null) 'Mesaj: ${quoted.isEmpty ? '(fayl / şəkil)' : '«$quoted»'}',
    if (messageId != null) 'Mesaj ID: $messageId',
  ].join('\n');
  return {
    'target_type': targetType,
    'target_id': userId,
    'reason': reason,
    'details': text.isEmpty ? null : text,
  };
}

Future<void> reportUser({
  required BuildContext context,
  required AppStrings strings,
  required String userId,
  String? messageId,
  String? messageText,
  String targetType = 'user',
  String? about,
  String? title,
}) async {
  var reason = kUserReportReasons.first;
  final details = TextEditingController();
  final send = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) => AlertDialog(
        key: const ValueKey('report-user-dialog'),
        title: Text(strings.t(title ?? (messageId == null ? 'rpt_user' : 'rpt_msg'))),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final r in kUserReportReasons)
              ListTile(
                key: ValueKey('report-reason-$r'),
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(r == reason ? Icons.radio_button_checked : Icons.radio_button_off,
                    color: r == reason ? AppColors.accent : AppColors.textSoft),
                title: Text(strings.t(userReportReasonKey(r))),
                onTap: () => setD(() => reason = r),
              ),
            TextField(
              controller: details,
              maxLines: 3,
              minLines: 1,
              maxLength: 500,
              decoration: InputDecoration(hintText: strings.t('report_details_hint')),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(strings.t('common_cancel'))),
          FilledButton(
              key: const ValueKey('report-user-send'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(strings.t('report_send'))),
        ],
      ),
    ),
  );
  final text = details.text;
  // The closing dialog still draws its field for a moment.
  Future<void>.delayed(const Duration(seconds: 1), details.dispose);
  if (send != true || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  try {
    await SupabaseConfig.client.from('reports').insert(userReportRow(
          userId: userId,
          reason: strings.t(userReportReasonKey(reason)),
          details: text,
          messageId: messageId,
          messageText: messageText,
          targetType: targetType,
          about: about,
        ));
    messenger.showSnackBar(SnackBar(content: Text(strings.t('report_sent'))));
  } catch (_) {
    messenger.showSnackBar(SnackBar(content: Text(strings.t('report_failed'))));
  }
}

/// "Şikayət et" on a job ad and an empty truck ad (owner, 31.12.2026): the
/// admins get it as its owner's, with the ad's name and link in the details.
/// A visitor signs in first.
Future<void> reportAd(BuildContext context, AppStrings s, {required String ownerId, required String name, required String path}) async {
  if (askSignIn(context)) return;
  await reportUser(context: context, strings: s, userId: ownerId, title: 'rpt_ad', about: reportAbout('Elan', name, path));
}

/// The same on a TIR park: it may have no owner, so the park itself is
/// reported (target_type 'other', no SQL needed).
Future<void> reportPark(BuildContext context, AppStrings s, {required String parkId, required String name}) async {
  if (askSignIn(context)) return;
  await reportUser(
      context: context,
      strings: s,
      userId: parkId,
      targetType: 'other',
      title: 'rpt_park',
      about: reportAbout('TIR parkı', name, '/tirpark/p/$parkId'));
}

String reportAbout(String kind, String name, String path) => '$kind: $name\n${appPageLink(path)}';

/// The quiet button at the end of the page, as on a load's page.
class ReportButton extends StatelessWidget {
  final AppStrings s;
  final VoidCallback onPressed;
  const ReportButton({super.key, required this.s, required this.onPressed});

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: onPressed,
          style: TextButton.styleFrom(foregroundColor: AppColors.textSoft),
          icon: const Icon(Icons.flag_outlined, size: 18),
          label: Text(s.t('report_button')),
        ),
      );
}
