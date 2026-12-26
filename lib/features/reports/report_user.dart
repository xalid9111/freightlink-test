import 'package:flutter/material.dart';

import '../../core/config/supabase_config.dart';
import '../../core/localization/app_strings.dart';
import '../../core/theme/app_theme.dart';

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
}) {
  var quoted = (messageText ?? '').trim();
  if (quoted.length > 500) quoted = '${quoted.substring(0, 500)}…';
  final text = [
    if (details.trim().isNotEmpty) details.trim(),
    if (messageId != null) 'Mesaj: ${quoted.isEmpty ? '(fayl / şəkil)' : '«$quoted»'}',
    if (messageId != null) 'Mesaj ID: $messageId',
  ].join('\n');
  return {
    'target_type': 'user',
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
}) async {
  var reason = kUserReportReasons.first;
  final details = TextEditingController();
  final send = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) => AlertDialog(
        key: const ValueKey('report-user-dialog'),
        title: Text(strings.t(messageId == null ? 'rpt_user' : 'rpt_msg')),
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
        ));
    messenger.showSnackBar(SnackBar(content: Text(strings.t('report_sent'))));
  } catch (_) {
    messenger.showSnackBar(SnackBar(content: Text(strings.t('report_failed'))));
  }
}
