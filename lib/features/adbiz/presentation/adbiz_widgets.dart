import 'package:flutter/material.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/neu_surface.dart' show neuRaisedDecoration;
import '../../finance/domain/finance_models.dart';
import '../data/adbiz_repository.dart';
import '../domain/adbiz_models.dart';

/// UTEP Reklam's own logo — only in this module (owner, 10.11.2026); the
/// rest of the app keeps its own. Owner, 10.11.2026 (later): no white plate —
/// the white logo at night, the logo in its own colours by day (both are
/// the owner's transparent files).
const kUtepLogo = 'assets/images/utep/utep_reklam_logo.png';
const kUtepLogoWhite = 'assets/images/utep/utep_reklam_logo_white.png';

/// The UTEP logo file for the current mode.
String utepLogoAsset(Brightness b) => b == Brightness.light ? kUtepLogo : kUtepLogoWhite;

class UtepLogo extends StatelessWidget {
  final double height;
  const UtepLogo({super.key, this.height = 34});

  @override
  Widget build(BuildContext context) => Padding(
        key: const ValueKey('utep-logo'),
        // The same room as the old white plate, so nothing around it moves.
        padding: EdgeInsets.symmetric(horizontal: height * 0.25, vertical: height * 0.12),
        child: Image.asset(utepLogoAsset(Theme.of(context).brightness),
            height: height, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
      );
}

/// The page's app bar title: the logo + the page name.
class UtepTitle extends StatelessWidget {
  final String title;
  const UtepTitle(this.title, {super.key});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        const UtepLogo(height: 30),
        const SizedBox(width: 10),
        Flexible(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis)),
      ]);
}

/// The server's refusal / error in words.
String adbizError(AppStrings s, Object e) {
  if (e is AdbizRefused) return s.t('adb_err_${e.reason}');
  if (e is AdbizNotReady) return s.t('adb_not_ready');
  return s.t('adb_err_generic');
}

void adbizSnack(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

class AdbizCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  const AdbizCard({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        // Neumorf (owner, 30.11.2026): raised like the app's other cards.
        decoration: AppColors.neumorph
            ? neuRaisedDecoration(radius: 16, color: color)
            : BoxDecoration(
                color: color ?? AppColors.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.line),
              ),
        child: child,
      );
}

/// A list row's card (companies, the day history): the theme's Card, or in
/// Neumorf (owner, 30.11.2026) a raised card like the rest of the app.
class AdbizListCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry margin;
  const AdbizListCard({super.key, required this.child, this.margin = const EdgeInsets.only(bottom: 8)});

  @override
  Widget build(BuildContext context) {
    if (!AppColors.neumorph) return Card(margin: margin, child: child);
    return Container(
      key: const ValueKey('adb-neu-card'),
      margin: margin,
      decoration: neuRaisedDecoration(radius: 18, depth: 0.8),
      child: Material(type: MaterialType.transparency, borderRadius: BorderRadius.circular(18), clipBehavior: Clip.antiAlias, child: child),
    );
  }
}

/// One number with its label (Hədəf · Toplanan · Qalan, Gəlir · Xərc …).
class AdbizStat extends StatelessWidget {
  final IconData icon;
  final String label, value;
  final Color color;
  final String? valueKey;
  const AdbizStat({super.key, required this.icon, required this.label, required this.value, required this.color, this.valueKey});

  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(icon, color: color, size: 26),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: AppColors.textSoft)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value,
                  key: valueKey == null ? null : ValueKey(valueKey),
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: color)),
            ),
          ]),
        ),
      ]);
}

String hhmm(DateTime? t) => t == null ? '' : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
String dmy(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

/// Title + amount editor (a job or an expense). Returns (title, amount).
Future<(String, double)?> askTitleAmount(BuildContext context, AppStrings s,
    {required String heading, String title = '', double? amount}) {
  final t = TextEditingController(text: title);
  final a = TextEditingController(text: amount == null ? '' : amount.toStringAsFixed(2));
  String? err;
  return showDialog<(String, double)>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
      void ok() {
        final v = parseAmount(a.text);
        if (t.text.trim().isEmpty || v == null) {
          set(() => err = s.t('adb_err_form'));
          return;
        }
        Navigator.pop(ctx, (t.text.trim(), v));
      }

      return AlertDialog(
        title: Text(heading),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              key: const ValueKey('adb-dlg-title'),
              controller: t,
              autofocus: true,
              maxLength: 120,
              decoration: InputDecoration(labelText: s.t('adb_job_name'))),
          TextField(
            key: const ValueKey('adb-dlg-amount'),
            controller: a,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: s.t('adb_amount'), suffixText: 'AZN'),
            onSubmitted: (_) => ok(),
          ),
          if (err != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(err!, style: TextStyle(color: AppColors.danger))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.t('common_cancel'))),
          FilledButton(key: const ValueKey('adb-dlg-save'), onPressed: ok, child: Text(s.t('adb_save'))),
        ],
      );
    }),
  );
}

/// The worker's price fix (owner, 20.11.2026): the new price + "Qeyd"
/// (required, 3–200 letters, empty — no ready text) → OK.
Future<(double, String)?> askAmountNote(BuildContext context, AppStrings s, {required String title, required double amount}) {
  final a = TextEditingController(text: amount == amount.roundToDouble() ? '${amount.toInt()}' : amount.toStringAsFixed(2));
  final n = TextEditingController();
  String? err;
  return showDialog<(double, String)>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
      void ok() {
        final v = parseAmount(a.text);
        if (v == null) {
          set(() => err = s.t('adb_err_form'));
          return;
        }
        if (n.text.trim().length < 3) {
          set(() => err = s.t('adb_err_note_required'));
          return;
        }
        Navigator.pop(ctx, (v, n.text.trim()));
      }

      return AlertDialog(
        title: Text(s.t('adb_fix_title')),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$title · ${s.t('adb_fix_now', {'amount': money(amount)})}', style: TextStyle(color: AppColors.textSoft)),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('adb-fix-amount'),
              controller: a,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: s.t('adb_fix_new'), suffixText: 'AZN'),
            ),
            TextField(
              key: const ValueKey('adb-fix-note'),
              controller: n,
              maxLength: 200,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(labelText: s.t('adb_fix_note')),
            ),
            Text(s.t('adb_fix_hint'), style: TextStyle(fontSize: 12, color: AppColors.textSoft)),
            if (err != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(err!, style: TextStyle(color: AppColors.danger))),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.t('common_cancel'))),
          FilledButton(key: const ValueKey('adb-fix-ok'), onPressed: ok, child: const Text('OK')),
        ],
      );
    }),
  );
}

Future<bool> adbizConfirm(BuildContext context, AppStrings s, String title, String body, {String? ok}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('common_cancel'))),
          FilledButton(key: const ValueKey('adb-confirm'), onPressed: () => Navigator.pop(ctx, true), child: Text(ok ?? s.t('adb_yes'))),
        ],
      ),
    ) ==
    true;
