import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../data/adbiz_repository.dart';
import '../domain/adbiz_models.dart';
import 'adbiz_company_screen.dart' show AdbizGlass;
import 'adbiz_notebook_screen.dart' show adbizAmount;
import 'adbiz_providers.dart';
import 'adbiz_widgets.dart';

/// Kassa (owner, 04.12.2026, SQL 0144: "Məqsəd kassadakı pulu aşkar etməkdir"):
/// only on the owner's panel. Each worker since his last "Kassa bağlandı":
/// Nağd (jobs not paid by card) · Rasxod · Maaş → Kassada; Cəmi kassa; the
/// Baş admin closes a worker's kassa here; "Kassa tarixçəsi" keeps the amount,
/// the date and who closed it.
class AdbizKassaCard extends ConsumerStatefulWidget {
  final AppStrings s;
  final AdbizKassa kassa;
  final bool chief;
  final VoidCallback? onChanged;
  const AdbizKassaCard({super.key, required this.s, required this.kassa, required this.chief, this.onChanged});

  @override
  ConsumerState<AdbizKassaCard> createState() => _AdbizKassaCardState();
}

class _AdbizKassaCardState extends ConsumerState<AdbizKassaCard> {
  bool _busy = false;

  AppStrings get s => widget.s;

  Future<void> _close(AdbizKassaRow r) async {
    if (_busy) return;
    if (!await adbizConfirm(context, s, s.t('adb_kassa_close'), '${r.name} · ${adbizAmount(r.amount)}\n\n${s.t('adb_kassa_close_body')}',
        ok: s.t('adb_kassa_close'))) {
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(adbizRepositoryProvider).kassaClose(r.userId);
      widget.onChanged?.call();
      if (mounted) adbizSnack(context, s.t('adb_kassa_closed_today'));
    } catch (e) {
      if (mounted) adbizSnack(context, adbizError(s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final soft = TextStyle(fontSize: 12.5, color: AppColors.adbTextSoft);
    final k = widget.kassa;
    return AdbizGlass(
      key: const ValueKey('adb-kassa'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.point_of_sale_outlined, color: AppColors.adbTeal),
          const SizedBox(width: 8),
          Expanded(child: Text(s.t('adb_kassa'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.adbText))),
        ]),
        const SizedBox(height: 4),
        Text(s.t('adb_kassa_hint'), style: soft),
        const SizedBox(height: 10),
        if (k.rows.isEmpty) Padding(padding: const EdgeInsets.all(8), child: Text(s.t('adb_no_workers'), style: soft)),
        for (final r in k.rows)
          Container(
            key: ValueKey('adb-kassa-${r.userId}'),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.adbLine)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(
                  child: Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: AppColors.adbText)),
                ),
                Text(adbizAmount(r.amount),
                    key: ValueKey('adb-kassa-amount-${r.userId}'),
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: r.amount < 0 ? AppColors.danger : AppColors.online)),
              ]),
              const SizedBox(height: 4),
              Text(
                '${s.t('adb_kassa_cash')}: ${adbizAmount(r.cash)} · ${s.t('adb_kassa_expenses')}: ${adbizAmount(r.expenses)} · '
                '${s.t('adb_kassa_salary')}: ${adbizAmount(r.salary)}',
                key: ValueKey('adb-kassa-parts-${r.userId}'),
                style: TextStyle(fontSize: 13, color: AppColors.adbText),
              ),
              const SizedBox(height: 2),
              Text(
                [
                  if (r.from != null) '${s.t('adb_kassa_since')}: ${dmy(r.from!)}',
                  '${s.t('adb_salary')}: ${adbizAmount(r.weekday)} / ${s.t('adb_salary_sunday')} ${adbizAmount(r.sunday)}',
                ].join(' · '),
                style: soft,
              ),
              if (widget.chief)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    key: ValueKey('adb-kassa-close-${r.userId}'),
                    onPressed: _busy ? null : () => _close(r),
                    icon: const Icon(Icons.lock_outline, size: 18),
                    label: Text(s.t('adb_kassa_close')),
                  ),
                ),
            ]),
          ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(color: AppColors.adbTeal.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            Expanded(child: Text(s.t('adb_kassa_total'), style: TextStyle(fontSize: 15, color: AppColors.adbText))),
            Text(adbizAmount(k.total),
                key: const ValueKey('adb-kassa-total'),
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: k.total < 0 ? AppColors.danger : AppColors.online)),
          ]),
        ),
        Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            key: const ValueKey('adb-kassa-history'),
            tilePadding: EdgeInsets.zero,
            iconColor: AppColors.adbText,
            collapsedIconColor: AppColors.adbTextSoft,
            title: Text(s.t('adb_kassa_history'), style: TextStyle(fontSize: 15, color: AppColors.adbText)),
            children: [
              if (k.history.isEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(s.t('adb_kassa_history_none'), style: soft)),
              for (final h in k.history)
                Padding(
                  key: ValueKey('adb-kassa-close-row-${h.id}'),
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(h.name, style: TextStyle(fontSize: 14, color: AppColors.adbText)),
                        Text(
                          [
                            if (h.from != null && h.through != null) '${dmy(h.from!)} – ${dmy(h.through!)}',
                            if (h.closedAt != null) '${s.t('adb_kassa_closed_at')}: ${dmy(h.closedAt!)}',
                            if (h.closedByName.isNotEmpty) '${s.t('adb_kassa_closed_by')}: ${h.closedByName}',
                          ].join(' · '),
                          style: soft,
                        ),
                      ]),
                    ),
                    Text(adbizAmount(h.amount), style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.adbText)),
                  ]),
                ),
            ],
          ),
        ),
      ]),
    );
  }
}

/// ⋯ → "Maaş" (Baş admin only): the weekday and the Sunday amount, both
/// editable; counted from today. Returns (weekday, sunday) or null.
Future<(double, double)?> showAdbizSalaryDialog(BuildContext context, AppStrings s, {required double weekday, required double sunday}) =>
    showDialog<(double, double)>(context: context, builder: (_) => _SalaryDialog(s: s, weekday: weekday, sunday: sunday));

class _SalaryDialog extends StatefulWidget {
  final AppStrings s;
  final double weekday, sunday;
  const _SalaryDialog({required this.s, required this.weekday, required this.sunday});

  @override
  State<_SalaryDialog> createState() => _SalaryDialogState();
}

class _SalaryDialogState extends State<_SalaryDialog> {
  late final _wd = TextEditingController(text: _plain(widget.weekday));
  late final _su = TextEditingController(text: _plain(widget.sunday));
  String? _err;

  @override
  void dispose() {
    _wd.dispose();
    _su.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    return AlertDialog(
      title: Text(s.t('adb_salary')),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(
          key: const ValueKey('adb-salary-weekday'),
          controller: _wd,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: s.t('adb_salary_weekday'), suffixText: 'AZN'),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey('adb-salary-sunday'),
          controller: _su,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: s.t('adb_salary_sunday'), suffixText: 'AZN', helperText: s.t('adb_salary_hint'),
              errorText: _err),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.t('common_cancel'))),
        FilledButton(
          key: const ValueKey('adb-salary-save'),
          onPressed: () {
            final a = parseAmount(_wd.text);
            final b = parseAmount(_su.text);
            if (a == null || b == null || a < 0 || b < 0) {
              setState(() => _err = s.t('adb_err_invalid_argument'));
              return;
            }
            Navigator.pop(context, (a, b));
          },
          child: Text(s.t('adb_save')),
        ),
      ],
    );
  }
}

String _plain(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

/// The worker's notebook: ONE button "Kassa bağlandı" (no amounts), shown on
/// his own closed day of today; asked first; once a day.
class AdbizKassaCloseButton extends ConsumerStatefulWidget {
  final AppStrings s;
  const AdbizKassaCloseButton({super.key, required this.s});

  @override
  ConsumerState<AdbizKassaCloseButton> createState() => _AdbizKassaCloseButtonState();
}

class _AdbizKassaCloseButtonState extends ConsumerState<AdbizKassaCloseButton> {
  bool _busy = false;

  Future<void> _press() async {
    final s = widget.s;
    if (_busy) return;
    if (!await adbizConfirm(context, s, s.t('adb_kassa_close'), s.t('adb_kassa_close_worker_body'), ok: s.t('adb_kassa_close'))) return;
    setState(() => _busy = true);
    try {
      await ref.read(adbizRepositoryProvider).kassaClose();
      ref.invalidate(adbizKassaClosedTodayProvider);
      if (mounted) adbizSnack(context, s.t('adb_kassa_closed_today'));
    } catch (e) {
      if (mounted) adbizSnack(context, adbizError(s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final closed = ref.watch(adbizKassaClosedTodayProvider).valueOrNull;
    if (closed == null) return const SizedBox.shrink(); // 0144 not run yet
    return SizedBox(
      height: 50,
      child: OutlinedButton.icon(
        key: const ValueKey('adb-kassa-close-worker'),
        onPressed: closed || _busy ? null : _press,
        icon: Icon(closed ? Icons.check_circle_outline : Icons.point_of_sale_outlined),
        label: Text(s.t(closed ? 'adb_kassa_closed_today' : 'adb_kassa_close')),
      ),
    );
  }
}
