// "Bu ay götürdüyü" (owner, 21.12.2026: "işçi ay ərzində nə qədər
// götürdüyünü görsün, eləcə də Baş admin; admin götürülən pulu düzənləyə
// bilsin"; answers "1 bəli, 2 B, 3 B, 4 bəli"; SQL 0157). On "Mənim hesabım"
// (the worker) and on a worker's account page (the owner / Baş admin): the
// month's total with its parts, the rows by date; the Baş admin adds a
// correction (+ / −, kassadan / kartla, a note) and takes one back. The
// worker sees the total, never the corrections.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/localization/locale_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/birth_date_field.dart' show monthName;
import '../../browser_work/adbiz_data.dart';
import '../data/adbiz_repository.dart';
import '../domain/adbiz_models.dart';
import 'adbiz_company_screen.dart' show AdbizGlass;
import 'adbiz_notebook_screen.dart' show adbizAmount;
import 'adbiz_providers.dart';
import 'adbiz_widgets.dart';

class AdbizMonthTakenCard extends ConsumerStatefulWidget {
  /// Null = the worker himself; else the owner / Baş admin looks at [userId].
  final String? userId;
  final DateTime? now;

  /// The browser-scrolled page draws the card instead (the same numbers and actions).
  final Widget Function(AdbTakenView view)? page;
  const AdbizMonthTakenCard({super.key, this.userId, this.now, this.page});

  @override
  ConsumerState<AdbizMonthTakenCard> createState() => _AdbizMonthTakenCardState();
}

class _AdbizMonthTakenCardState extends ConsumerState<AdbizMonthTakenCard> {
  late DateTime _month = DateTime((widget.now ?? DateTime.now()).year, (widget.now ?? DateTime.now()).month);

  (String?, int, int) get _key => (widget.userId, _month.year, _month.month);

  void _step(int by) => setState(() => _month = DateTime(_month.year, _month.month + by));

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final lang = ref.watch(currentLocaleProvider).languageCode;
    final m = ref.watch(adbizMonthTakenProvider(_key)).valueOrNull;
    final name = monthName(_month.month, lang);
    final title = '${name.isEmpty ? '' : name[0].toUpperCase() + name.substring(1)} ${_month.year}';
    final now = widget.now ?? DateTime.now();
    final atNow = _month.year == now.year && _month.month == now.month;
    if (widget.page != null) {
      return widget.page!(AdbTakenView(
        title: title,
        atNow: atNow,
        m: m,
        step: _step,
        add: m != null && m.canEdit && widget.userId != null ? () => _add(s) : null,
        delete: (it) => _delete(s, it),
      ));
    }
    final soft = TextStyle(fontSize: 13, color: AppColors.adbTextSoft);
    return AdbizGlass(
      key: const ValueKey('adb-month-taken'),
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text(s.t('adb_taken_title').toUpperCase(),
                style: TextStyle(fontSize: 13, letterSpacing: 0.4, color: AppColors.adbTextSoft)),
          ),
          IconButton(
            key: const ValueKey('adb-month-taken-prev'),
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.chevron_left, color: AppColors.adbText),
            onPressed: () => _step(-1),
          ),
          Text(title,
              key: const ValueKey('adb-month-taken-month'), style: TextStyle(fontSize: 14, color: AppColors.adbText)),
          IconButton(
            key: const ValueKey('adb-month-taken-next'),
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.chevron_right, color: atNow ? AppColors.adbLine : AppColors.adbText),
            onPressed: atNow ? null : () => _step(1),
          ),
        ]),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(adbizAmount(m?.total ?? 0),
              key: const ValueKey('adb-month-taken-total'),
              style: TextStyle(fontSize: 34, fontWeight: FontWeight.w600, color: AppColors.adbGold)),
        ),
        if (m != null) ...[
          // The worker sees only the total on top (owner, 21.12.2026, 0158 c).
          if (m.adjust != null) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _chip(s.t('adb_taken_daily', {'n': '${m.salaryDays}'}), m.salary),
              _chip(s.t('adb_pay_cash'), m.payoutCash),
              _chip(s.t('adb_pay_card'), m.payoutCard),
              if (m.adjust != null) _chip(s.t('adb_taken_adjust'), m.adjust!, key: 'adb-month-taken-adjust'),
            ]),
          ],
          if (m.owed > 0) ...[
            const SizedBox(height: 8),
            Text(s.t('adb_taken_owed', {'sum': adbizAmount(m.owed)}),
                key: const ValueKey('adb-month-taken-owed'), style: soft),
          ],
          if (m.items.isNotEmpty) const SizedBox(height: 8),
          for (var i = 0; i < m.items.length; i++) _row(s, m, m.items[i], i),
          if (m.canEdit && widget.userId != null) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const ValueKey('adb-month-taken-add'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.adbTeal,
                side: BorderSide(color: AppColors.adbTeal),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () => _add(s),
              icon: const Icon(Icons.edit_note, size: 20),
              label: Text(s.t('adb_taken_edit')),
            ),
          ],
        ],
      ]),
    );
  }

  Widget _chip(String label, double sum, {String? key}) => Container(
        key: key == null ? null : ValueKey(key),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: AppColors.adbPanelHi, borderRadius: BorderRadius.circular(10)),
        child: Text.rich(TextSpan(children: [
          TextSpan(text: '$label ', style: TextStyle(fontSize: 12, color: AppColors.adbTextSoft)),
          TextSpan(
              text: adbizAmount(sum),
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: AppColors.adbText)),
        ])),
      );

  Widget _row(AppStrings s, AdbizMonthTaken m, AdbizTakenItem it, int i) {
    final what = adbizTakenWhat(s, it);
    final adjust = it.kind == 'adjust';
    return Container(
      key: ValueKey('adb-month-taken-row-$i'),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.adbLine))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 92, child: Text(dmy(it.date), style: TextStyle(fontSize: 13.5, color: AppColors.adbText))),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(what, style: TextStyle(fontSize: 13.5, color: AppColors.adbText)),
            if (adjust && (it.note ?? '').isNotEmpty)
              Text(it.note!, style: TextStyle(fontSize: 12, color: AppColors.adbTextSoft)),
          ]),
        ),
        Text(adjust && it.amount > 0 ? '+${adbizAmount(it.amount)}' : adbizAmount(it.amount),
            style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: adjust && it.amount < 0 ? AppColors.danger : AppColors.adbText)),
        if (adjust && m.canEdit && it.id != null)
          IconButton(
            key: ValueKey('adb-month-taken-del-$i'),
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.delete_outline, size: 20, color: AppColors.danger),
            onPressed: () => _delete(s, it),
          ),
      ]),
    );
  }

  Future<void> _add(AppStrings s) async {
    final userId = widget.userId;
    if (userId == null) return;
    final r = await showDialog<AdbizAdjustDraft>(
      context: context,
      builder: (_) => AdbizAdjustDialog(s: s, today: widget.now ?? DateTime.now()),
    );
    if (r == null || !mounted) return;
    try {
      await ref.read(adbizRepositoryProvider).payAdjustAdd(userId, r.date, r.amount, r.method, r.note, type: r.type);
      _refresh();
      if (mounted) adbizSnack(context, s.t('adb_saved'));
    } catch (e) {
      if (mounted) adbizSnack(context, adbizError(s, e));
    }
  }

  Future<void> _delete(AppStrings s, AdbizTakenItem it) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        key: const ValueKey('adb-month-taken-del-ask'),
        title: Text(s.t('adb_taken_delete_ask')),
        content: Text('${dmy(it.date)} · ${adbizAmount(it.amount)}${(it.note ?? '').isEmpty ? '' : ' · ${it.note}'}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(s.t('adb_no'))),
          FilledButton(
              key: const ValueKey('adb-month-taken-del-yes'),
              onPressed: () => Navigator.pop(c, true),
              child: Text(s.t('adb_bonus_yes_delete'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ref.read(adbizRepositoryProvider).payAdjustDelete(it.id!);
      _refresh();
    } catch (e) {
      if (mounted) adbizSnack(context, adbizError(s, e));
    }
  }

  void _refresh() {
    ref.invalidate(adbizMonthTakenProvider);
    ref.invalidate(adbizKassaProvider);
    ref.invalidate(adbizKassaDetailProvider);
  }
}

/// What a row of the month is: the daily pay, a payout, a correction.
String adbizTakenWhat(AppStrings s, AdbizTakenItem it) => switch (it.kind) {
      'salary' => s.t('adb_taken_row_daily'),
      'payout' => '${s.t('adb_bonus_pay')} · ${s.t(it.method == 'card' ? 'adb_pay_card' : 'adb_pay_cash')}',
      _ => '${s.t(switch (it.type) {
          'bonus' => 'adb_taken_bonus',
          'extra' => 'adb_taken_extra',
          _ => 'adb_taken_adjust',
        })} · ${s.t(it.method == 'card' ? 'adb_pay_card' : 'adb_pay_cash')}',
    };

/// What the correction window gives back.
class AdbizAdjustDraft {
  final DateTime date;
  final double amount; // signed: + given more, − written too much
  final String method; // 'cash' (from the kassa) | 'card'
  final String note;

  /// 'bonus' | 'extra' (0158, only with +): the worker sees the row; null = hidden from him.
  final String? type;
  const AdbizAdjustDraft(this.date, this.amount, this.method, this.note, {this.type});
}

/// "Düzəliş et": + / −, amount, kassadan / kartla, date, note (required).
class AdbizAdjustDialog extends StatefulWidget {
  final AppStrings s;
  final DateTime today;
  const AdbizAdjustDialog({super.key, required this.s, required this.today});

  @override
  State<AdbizAdjustDialog> createState() => _AdbizAdjustDialogState();
}

class _AdbizAdjustDialogState extends State<AdbizAdjustDialog> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  bool _plus = true;
  String _method = 'cash';
  String? _type; // 'bonus' | 'extra' (0158); a second tap takes it off
  late DateTime _date = DateTime(widget.today.year, widget.today.month, widget.today.day);

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  double? get _value => double.tryParse(_amount.text.trim().replaceAll(',', '.'));
  bool get _ok {
    final v = _value;
    return v != null && v > 0 && v <= 100000 && _note.text.trim().isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    return AlertDialog(
      key: const ValueKey('adb-adjust-dialog'),
      title: Text(s.t('adb_taken_edit')),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            ChoiceChip(
              key: const ValueKey('adb-adjust-plus'),
              label: Text(s.t('adb_adjust_plus')),
              selected: _plus,
              onSelected: (_) => setState(() => _plus = true),
            ),
            ChoiceChip(
              key: const ValueKey('adb-adjust-minus'),
              label: Text(s.t('adb_adjust_minus')),
              selected: !_plus,
              onSelected: (_) => setState(() {
                _plus = false;
                _type = null;
              }),
            ),
          ]),
          // "Bonus" · "Əlavə" (owner, 21.12.2026, 0158): shown to the worker.
          if (_plus) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              ChoiceChip(
                key: const ValueKey('adb-adjust-bonus'),
                label: Text(s.t('adb_adjust_bonus')),
                selected: _type == 'bonus',
                onSelected: (_) => setState(() => _type = _type == 'bonus' ? null : 'bonus'),
              ),
              ChoiceChip(
                key: const ValueKey('adb-adjust-extra'),
                label: Text(s.t('adb_adjust_extra')),
                selected: _type == 'extra',
                onSelected: (_) => setState(() => _type = _type == 'extra' ? null : 'extra'),
              ),
            ]),
          ],
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('adb-adjust-amount'),
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: s.t('adb_bonus_pay_amount'), suffixText: 'AZN'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            ChoiceChip(
              key: const ValueKey('adb-adjust-cash'),
              label: Text(s.t('adb_pay_cash')),
              selected: _method == 'cash',
              onSelected: (_) => setState(() => _method = 'cash'),
            ),
            ChoiceChip(
              key: const ValueKey('adb-adjust-card'),
              label: Text(s.t('adb_pay_card')),
              selected: _method == 'card',
              onSelected: (_) => setState(() => _method = 'card'),
            ),
          ]),
          const SizedBox(height: 6),
          Text(s.t(_method == 'card' ? 'adb_adjust_card_note' : 'adb_adjust_cash_note'),
              key: const ValueKey('adb-adjust-note-hint'), style: TextStyle(fontSize: 12.5, color: AppColors.textSoft)),
          const SizedBox(height: 6),
          TextButton.icon(
            key: const ValueKey('adb-adjust-date'),
            onPressed: () async {
              final d = await showDatePicker(
                  context: context, initialDate: _date, firstDate: DateTime(2026, 1, 1), lastDate: widget.today);
              if (d != null) setState(() => _date = d);
            },
            icon: const Icon(Icons.event, size: 18),
            label: Text(dmy(_date)),
          ),
          TextField(
            key: const ValueKey('adb-adjust-text'),
            controller: _note,
            maxLength: 200,
            decoration: InputDecoration(labelText: s.t('adb_adjust_note')),
            onChanged: (_) => setState(() {}),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.t('adb_no'))),
        FilledButton(
          key: const ValueKey('adb-adjust-save'),
          onPressed: _ok
              ? () => Navigator.pop(
                  context,
                  AdbizAdjustDraft(
                      _date, (_plus ? 1 : -1) * double.parse(_value!.toStringAsFixed(2)), _method, _note.text.trim(),
                      type: _plus ? _type : null))
              : null,
          child: Text(s.t('adb_save')),
        ),
      ],
    );
  }
}
