import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/localization/locale_controller.dart';
import '../../../core/router/safe_navigation.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/gif.dart';
import '../../../core/widgets/framed_image.dart';
import '../../../core/widgets/image_frame_editor.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../../repositories/profile_repository.dart';
import '../../auth/presentation/providers/auth_providers.dart';
import 'package:image_picker/image_picker.dart';
import '../../browser_work/adbiz_data.dart';
import '../../browser_work/adbiz_part.dart';
import '../data/adbiz_repository.dart';
import '../domain/adbiz_models.dart';
import 'adbiz_company_screen.dart' show AdbizGlass;
import 'adbiz_bonus_ribbon.dart';
import 'adbiz_kassa.dart';
import 'adbiz_month_taken.dart';
import 'adbiz_notebook_screen.dart' show adbizAmount;
import 'adbiz_providers.dart';
import 'adbiz_widgets.dart';

/// "İşçi maaşları", "Hər gün əlavə" and "Hesabda yığılıb" (owner, 05.12.2026,
/// approved mockup, SQL 0150): every day the worker opens adds the extra
/// (+ the Sunday bonus on a Sunday) to his account; it stays in the kassa
/// until the Baş admin presses "Ödənildi". The daily pay stays the worker's
/// choice (adbizAskSalary).

/// The company's name as a small rounded chip.
class AdbizCompanyChip extends StatelessWidget {
  final String name;
  const AdbizCompanyChip(this.name, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(maxWidth: 150),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: AppColors.adbLine)),
        child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: AppColors.adbTextSoft)),
      );
}

/// "İşçi maaşları" on the Baş admin's page: per worker the daily pay, the
/// Sunday bonus, "Hər gün əlavə", ✎ and the account with "Ödənildi".
class AdbizSalaryCard extends StatelessWidget {
  final AppStrings s;
  final AdbizKassa kassa;
  final String? company;
  final void Function(AdbizKassaRow row) onEdit, onPay;
  /// 🎁 Bonus / Bonusu sil (0151, the Baş admin); null = not offered.
  final void Function(AdbizKassaRow row)? onBonus, onBonusRemove;
  /// "Geri qaytar" on the last "Ödənildi" (0153, the Baş admin); null = not offered.
  final void Function(AdbizKassaRow row)? onUnpay;
  const AdbizSalaryCard(
      {super.key,
      required this.s,
      required this.kassa,
      this.company,
      required this.onEdit,
      required this.onPay,
      this.onBonus,
      this.onBonusRemove,
      this.onUnpay});

  @override
  Widget build(BuildContext context) {
    final soft = TextStyle(fontSize: 12.5, color: AppColors.adbTextSoft);
    return AdbizGlass(
      key: const ValueKey('adb-salaries'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.account_balance_wallet_outlined, color: AppColors.adbTeal),
          const SizedBox(width: 8),
          Expanded(child: Text(s.t('adb_salaries'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.adbText))),
          if (company != null) AdbizCompanyChip(company!),
        ]),
        const SizedBox(height: 4),
        Text(s.t('adb_salary_hint'), style: soft),
        if (kassa.rows.isEmpty) Padding(padding: const EdgeInsets.all(8), child: Text(s.t('adb_no_workers'), style: soft)),
        for (final r in kassa.rows) ...[const SizedBox(height: 8), _row(r)],
      ]),
    );
  }

  Widget _row(AdbizKassaRow r) => Container(
        key: ValueKey('adb-salary-row-${r.userId}'),
        padding: const EdgeInsets.fromLTRB(12, 6, 6, 12),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.adbLine)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Text(r.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: AppColors.adbText)),
            ),
            IconButton(
              key: ValueKey('adb-salary-edit-${r.userId}'),
              tooltip: s.t('adb_salary'),
              icon: Icon(Icons.edit_outlined, color: AppColors.adbTeal, size: 20),
              onPressed: () => onEdit(r),
            ),
          ]),
          Wrap(spacing: 6, runSpacing: 6, children: [
            _chip(s.t('adb_salary_daily'), adbizAmount(r.weekday)),
            // A rate saved before 0150: Sunday's own pay, no bonus / extra yet.
            if (r.sundayBonus) ...[
              _chip(s.t('adb_salary_sunday_bonus'), '+${adbizAmount(r.sunday)}'),
              _chip(s.t('adb_salary_extra'), '+${adbizAmount(r.extra)}'),
            ] else
              _chip(s.t('adb_sunday_short'), adbizAmount(r.sunday)),
          ]),
          // The Baş admin's bonus (0151): set → the worker sees it; open = can be removed.
          if (onBonus != null) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (r.adminOpen != null)
                Text(s.t('adb_admin_bonus_open', {'sum': adbizAmount(r.adminOpen!)}),
                    key: ValueKey('adb-admin-bonus-open-${r.userId}'),
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.adbIncome)),
              OutlinedButton.icon(
                key: ValueKey('adb-admin-bonus-${r.userId}'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.adbIncome,
                  side: BorderSide(color: AppColors.adbIncome),
                  visualDensity: VisualDensity.compact,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => onBonus!(r),
                icon: const Icon(Icons.card_giftcard_outlined, size: 18),
                label: Text(s.t('adb_admin_bonus')),
              ),
              if (r.adminOpen != null && onBonusRemove != null)
                OutlinedButton.icon(
                  key: ValueKey('adb-admin-bonus-remove-${r.userId}'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    side: BorderSide(color: AppColors.danger),
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () => onBonusRemove!(r),
                  icon: const Icon(Icons.close, size: 18),
                  label: Text(s.t('adb_admin_bonus_remove')),
                ),
            ]),
          ],
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
            decoration: BoxDecoration(color: AppColors.adbGold.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.t('adb_bonus_balance'), style: TextStyle(fontSize: 12, color: AppColors.adbTextSoft)),
                  Text(adbizAmount(r.payable),
                      key: ValueKey('adb-bonus-balance-${r.userId}'),
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.adbGold)),
                  Text(s.t('adb_bonus_leaves_kassa'), style: TextStyle(fontSize: 12, color: AppColors.adbTextSoft)),
                ]),
              ),
              OutlinedButton(
                key: ValueKey('adb-bonus-pay-${r.userId}'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.adbTeal,
                  side: BorderSide(color: r.payable > 0 ? AppColors.adbTeal : AppColors.adbLine),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: r.payable > 0 ? () => onPay(r) : null,
                child: Text(s.t('adb_bonus_pay')),
              ),
            ]),
          ),
          // "Geri qaytar" (0153): the last payout, pressed by mistake, comes back.
          if (onUnpay != null && r.lastPayoutAmount != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(children: [
                Expanded(
                  child: Text(
                      s.t('adb_bonus_last_paid', {
                        'sum': adbizAmount(r.lastPayoutAmount!),
                        'date': r.lastPayoutAt == null ? '' : dmy(r.lastPayoutAt!.toLocal()),
                      }) +
                      (r.lastPayoutMethod == 'card' ? ' · ${s.t('adb_pay_card')}' : ''),
                      key: ValueKey('adb-bonus-last-paid-${r.userId}'),
                      style: TextStyle(fontSize: 12.5, color: AppColors.adbTextSoft)),
                ),
                OutlinedButton.icon(
                  key: ValueKey('adb-bonus-unpay-${r.userId}'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    side: BorderSide(color: AppColors.danger),
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () => onUnpay!(r),
                  icon: const Icon(Icons.undo, size: 18),
                  label: Text(s.t('adb_bonus_unpay')),
                ),
              ]),
            ),
        ]),
      );

  Widget _chip(String label, String value) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(color: AppColors.adbPanelHi, borderRadius: BorderRadius.circular(10)),
        child: Text.rich(TextSpan(children: [
          TextSpan(text: '$label ', style: TextStyle(fontSize: 12, color: AppColors.adbTextSoft)),
          TextSpan(text: value, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.adbText)),
        ])),
      );
}

/// ✎ on a worker: the daily pay, the Sunday bonus and "Hər gün əlavə" (0150).
Future<void> adbizEditSalary(BuildContext context, WidgetRef ref, AppStrings s, AdbizKassaRow? row, String userId) async {
  final r = await showAdbizSalaryDialog(context, s,
      weekday: row?.weekday ?? 20,
      // An old rate's Sunday pay is not a bonus: start the bonus at 10 then.
      sunday: row == null || !row.sundayBonus ? 10 : row.sunday,
      extra: row?.extra ?? 0);
  if (r == null || !context.mounted) return;
  try {
    await ref.read(adbizRepositoryProvider).salarySet2(userId, r.$1, r.$2, r.$3);
    ref.invalidate(adbizKassaProvider);
    ref.invalidate(adbizBonusProvider);
    if (context.mounted) adbizSnack(context, s.t('adb_saved'));
  } catch (e) {
    if (context.mounted) adbizSnack(context, adbizError(s, e));
  }
}

/// "Ödənildi" (0150; 0156, owner 21.12.2026: "B razıyam"): the Baş admin
/// writes the amount (the whole account by default; less leaves the rest in
/// the account) and how it was paid — from the kassa (cash, leaves the
/// kassa) or by card (does not leave the kassa).
Future<void> adbizPayBonus(BuildContext context, WidgetRef ref, AppStrings s, AdbizKassaRow row) async {
  final r = await showDialog<(double, String)>(
    context: context,
    builder: (_) => AdbizPayBonusDialog(
        s: s, name: row.name, balance: row.payable, salary: row.payableSalary, salaryDays: row.owedDays),
  );
  if (r == null || !context.mounted) return;
  final whole = (r.$1 - row.payable).abs() < 0.005;
  try {
    final paid = await ref.read(adbizRepositoryProvider).bonusPay(row.userId,
        amount: whole && r.$2 == 'cash' ? null : r.$1, method: r.$2, salary: row.salaryPay);
    ref.invalidate(adbizMonthTakenProvider);
    ref.invalidate(adbizMyKassaProvider);
    ref.invalidate(adbizKassaProvider);
    ref.invalidate(adbizKassaDetailProvider);
    ref.invalidate(adbizBonusProvider);
    if (context.mounted) adbizSnack(context, paid > 0 ? s.t('adb_bonus_paid') : s.t('adb_bonus_nothing'));
  } catch (e) {
    if (context.mounted) adbizSnack(context, adbizError(s, e));
  }
}

/// The "Ödənildi" window: amount + Kassadan (nağd) · Kartla.
class AdbizPayBonusDialog extends StatefulWidget {
  final AppStrings s;
  final String name;
  /// All that can be paid; [salary] of it is the piled-up daily pay (0162).
  final double balance, salary;
  final int salaryDays;
  const AdbizPayBonusDialog(
      {super.key, required this.s, required this.name, required this.balance, this.salary = 0, this.salaryDays = 0});

  @override
  State<AdbizPayBonusDialog> createState() => _AdbizPayBonusDialogState();
}

class _AdbizPayBonusDialogState extends State<AdbizPayBonusDialog> {
  late final TextEditingController _ctrl = TextEditingController(text: adbizNumText(widget.balance));
  String _method = 'cash';

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  double? get _amount => double.tryParse(_ctrl.text.trim().replaceAll(',', '.'));
  bool get _ok {
    final a = _amount;
    return a != null && a > 0 && a <= widget.balance + 0.005;
  }

  Widget _part(String key, String label, double sum) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 14, color: AppColors.textSoft))),
          const SizedBox(width: 8),
          Text(adbizAmount(sum), key: ValueKey(key), style: TextStyle(fontSize: 14, color: AppColors.text)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final a = _amount;
    // The daily pay goes first; only the account's part leaves the kassa now.
    final pay = (a ?? 0).clamp(0, widget.balance).toDouble();
    final salary = pay < widget.salary ? pay : widget.salary;
    final left = a == null ? widget.balance : (widget.balance - a).clamp(0, widget.balance).toDouble();
    return AlertDialog(
      key: const ValueKey('adb-bonus-pay-ask'),
      title: Text(s.t('adb_bonus_pay_ask')),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.name, style: TextStyle(color: AppColors.textSoft)),
          const SizedBox(height: 8),
          if (widget.salary > 0) ...[
            _part('adb-pay-part-account', s.t('adb_pay_account_part'), widget.balance - widget.salary),
            _part(
                'adb-pay-part-salary',
                widget.salaryDays > 0
                    ? '${s.t('adb_salary_owed')} · ${s.t('adb_salary_owed_days', {'n': '${widget.salaryDays}'})}'
                    : s.t('adb_salary_owed'),
                widget.salary),
            const SizedBox(height: 8),
          ],
          TextField(
            key: const ValueKey('adb-bonus-pay-amount'),
            controller: _ctrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: s.t('adb_bonus_pay_amount'), suffixText: 'AZN'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 6),
          Text(
            _ok ? s.t('adb_bonus_pay_left', {'sum': adbizAmount(left)}) : s.t('adb_bonus_pay_bad'),
            key: const ValueKey('adb-bonus-pay-left'),
            style: TextStyle(fontSize: 12.5, color: _ok ? AppColors.textSoft : AppColors.danger),
          ),
          const SizedBox(height: 12),
          Text(s.t('adb_bonus_pay_how'), style: TextStyle(fontSize: 13, color: AppColors.textSoft)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            ChoiceChip(
              key: const ValueKey('adb-bonus-pay-cash'),
              label: Text(s.t('adb_pay_cash')),
              selected: _method == 'cash',
              onSelected: (_) => setState(() => _method = 'cash'),
            ),
            ChoiceChip(
              key: const ValueKey('adb-bonus-pay-card'),
              label: Text(s.t('adb_pay_card')),
              selected: _method == 'card',
              onSelected: (_) => setState(() => _method = 'card'),
            ),
          ]),
          const SizedBox(height: 8),
          Text(
            _method == 'card'
                ? s.t('adb_bonus_pay_card_note')
                : s.t('adb_bonus_pay_cash_note', {'sum': adbizAmount(widget.salary > 0 ? pay - salary : a ?? 0)}),
            key: const ValueKey('adb-bonus-pay-note'),
            style: TextStyle(fontSize: 12.5, color: AppColors.textSoft),
          ),
          if (salary > 0)
            Text(
              s.t(_method == 'card' ? 'adb_pay_salary_card_note' : 'adb_pay_salary_cash_note', {'sum': adbizAmount(salary)}),
              key: const ValueKey('adb-pay-salary-note'),
              style: TextStyle(fontSize: 12.5, color: AppColors.textSoft),
            ),
        ]),
      ),
      actions: [
        TextButton(key: const ValueKey('adb-kassa-ask-no'), onPressed: () => Navigator.pop(context), child: Text(s.t('adb_no'))),
        FilledButton(
          key: const ValueKey('adb-kassa-ask-yes'),
          onPressed: _ok ? () => Navigator.pop(context, (double.parse(_amount!.toStringAsFixed(2)), _method)) : null,
          child: Text(s.t('adb_bonus_yes_pay')),
        ),
      ],
    );
  }
}

/// "Geri qaytar" (0153): asked first; the last payout returns to the account and the kassa.
Future<void> adbizUnpayBonus(BuildContext context, WidgetRef ref, AppStrings s, AdbizKassaRow row) async {
  final sum = adbizAmount(row.lastPayoutAmount ?? 0);
  if (!await adbizKassaAsk(context, s,
      key: 'adb-bonus-unpay-ask',
      icon: Icons.undo,
      color: AppColors.danger,
      title: s.t('adb_bonus_unpay_ask'),
      amount: sum,
      body: s.t(row.lastPayoutSalary > 0 ? 'adb_bonus_unpay_salary_body' : row.lastPayoutMethod == 'card' ? 'adb_bonus_unpay_card_body' : 'adb_bonus_unpay_body',
          {'name': row.name, 'sum': sum, 'salary': adbizAmount(row.lastPayoutSalary)}),
      ok: s.t('adb_bonus_unpay_yes'))) {
    return;
  }
  try {
    final back = await ref.read(adbizRepositoryProvider).bonusUnpay(row.userId);
    ref.invalidate(adbizMonthTakenProvider);
    ref.invalidate(adbizMyKassaProvider);
    ref.invalidate(adbizKassaProvider);
    ref.invalidate(adbizKassaDetailProvider);
    ref.invalidate(adbizBonusProvider);
    if (context.mounted) adbizSnack(context, back > 0 ? s.t('adb_bonus_unpaid') : s.t('adb_bonus_nothing'));
  } catch (e) {
    if (context.mounted) adbizSnack(context, adbizError(s, e));
  }
}

/// The bonus amount dialog (🎁 Bonus 0151, Redaktə et 0152).
Future<double?> adbizAskBonusAmount(BuildContext context, AppStrings s, String name, double? initial,
    {String? title}) async {
  final ctrl = TextEditingController(text: initial == null ? '' : adbizNumText(initial));
  final amount = await showDialog<double>(
    context: context,
    builder: (ctx) => AlertDialog(
      key: const ValueKey('adb-admin-bonus-dialog'),
      title: Text(title ?? s.t('adb_admin_bonus_set')),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(name, style: TextStyle(color: AppColors.textSoft)),
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey('adb-admin-bonus-amount'),
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: s.t('adb_admin_bonus_amount')),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.t('adb_no'))),
        FilledButton(
          key: const ValueKey('adb-admin-bonus-save'),
          onPressed: () {
            final v = double.tryParse(ctrl.text.trim().replaceAll(',', '.'));
            if (v != null && v > 0) Navigator.pop(ctx, v);
          },
          child: Text(s.t('adb_save')),
        ),
      ],
    ),
  );
  ctrl.dispose();
  return amount;
}

/// The Baş admin taps the worker's name on the Kassa page (owner, 05.12.2026,
/// approved mockup, SQL 0152): his bonuses not paid yet — taken (in the
/// account) or waiting — each with Redaktə et and Sil (asked first).
Future<void> showAdbizBonusesSheet(BuildContext context, AppStrings s, String userId, String name) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.adbBg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => AdbizBonusesSheet(s: s, userId: userId, name: name),
    );

class AdbizBonusesSheet extends ConsumerStatefulWidget {
  final AppStrings s;
  final String userId, name;
  const AdbizBonusesSheet({super.key, required this.s, required this.userId, required this.name});

  @override
  ConsumerState<AdbizBonusesSheet> createState() => _AdbizBonusesSheetState();
}

class _AdbizBonusesSheetState extends ConsumerState<AdbizBonusesSheet> {
  List<AdbizAdminBonus>? _list;
  Object? _error;
  bool _busy = false;

  AppStrings get s => widget.s;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final l = await ref.read(adbizRepositoryProvider).adminBonusList(widget.userId);
      if (mounted) setState(() => _list = l);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _change(Future<void> Function() call, String done) async {
    setState(() => _busy = true);
    try {
      await call();
      ref.invalidate(adbizKassaProvider);
      ref.invalidate(adbizKassaDetailProvider);
      ref.invalidate(adbizBonusProvider);
      if (mounted) adbizSnack(context, done);
      await _load();
    } catch (e) {
      if (mounted) adbizSnack(context, adbizError(s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit(AdbizAdminBonus b) async {
    final v = await adbizAskBonusAmount(context, s, widget.name, b.amount, title: s.t('adb_bonus_edit'));
    if (v == null || !mounted) return;
    await _change(() => ref.read(adbizRepositoryProvider).adminBonusEdit(b.id, v), s.t('adb_saved'));
  }

  Future<void> _delete(AdbizAdminBonus b) async {
    if (!await adbizKassaAsk(context, s,
        key: 'adb-bonus-delete-ask',
        icon: Icons.delete_outline,
        color: AppColors.danger,
        title: s.t('adb_bonus_delete_ask'),
        amount: adbizAmount(b.amount),
        body: s.t('adb_bonus_delete_body', {'name': widget.name}),
        ok: s.t('adb_bonus_yes_delete'))) {
      return;
    }
    if (!mounted) return;
    await _change(() => ref.read(adbizRepositoryProvider).adminBonusDelete(b.id), s.t('adb_admin_bonus_removed'));
  }

  @override
  Widget build(BuildContext context) {
    final soft = TextStyle(fontSize: 13, color: AppColors.adbTextSoft);
    final list = _list;
    final account = ref.watch(adbizBonusProvider(widget.userId)).valueOrNull;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: ListView(key: const ValueKey('adb-bonuses-sheet'), shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 18, 16, 20), children: [
          Text(s.t('adb_bonuses_title', {'name': widget.name}),
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.adbText)),
          const SizedBox(height: 4),
          Text(s.t('adb_bonuses_hint'), style: soft),
          const SizedBox(height: 6),
          if (list == null)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Center(
                  child: _error != null
                      ? Text(adbizError(s, _error!), textAlign: TextAlign.center, style: soft)
                      : const CircularProgressIndicator()),
            )
          else if (list.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Text(s.t('adb_bonuses_none'), style: soft))
          else
            for (final b in list) _item(b, soft),
          if (account != null) ...[
            const SizedBox(height: 10),
            Divider(color: AppColors.adbLine),
            Row(children: [
              Expanded(child: Text(s.t('adb_bonus_balance'), style: TextStyle(fontSize: 15, color: AppColors.adbText))),
              Text(adbizAmount(account.balance),
                  key: const ValueKey('adb-bonuses-balance'),
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.adbGold)),
            ]),
          ],
          const SizedBox(height: 8),
          Text(s.t('adb_bonuses_paid_note'), style: soft),
        ]),
      ),
    );
  }

  Widget _item(AdbizAdminBonus b, TextStyle soft) {
    final c = b.taken ? AppColors.adbIncome : AppColors.adbGold;
    return Padding(
      key: ValueKey('adb-bonus-item-${b.id}'),
      padding: const EdgeInsets.only(top: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.adbLine)),
          child: Row(children: [
            const Icon(Icons.card_giftcard_outlined, color: AppColors.adbBonusGift),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(adbizAmount(b.amount), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.adbText)),
                Text('${b.setAt == null ? '' : '${dmy(b.setAt!)} · '}${s.t(b.taken ? 'adb_bonus_taken_note' : 'adb_bonus_open_note')}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: soft),
              ]),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: c.withValues(alpha: 0.6))),
              child: Text(s.t(b.taken ? 'adb_bonus_state_taken' : 'adb_bonus_state_open'), style: TextStyle(fontSize: 12.5, color: c)),
            ),
          ]),
        ),
        const SizedBox(height: 6),
        Wrap(alignment: WrapAlignment.end, spacing: 8, children: [
          OutlinedButton.icon(
            key: ValueKey('adb-bonus-edit-${b.id}'),
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.adbIncome, side: BorderSide(color: AppColors.adbIncome)),
            onPressed: _busy ? null : () => _edit(b),
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: Text(s.t('adb_bonus_edit')),
          ),
          OutlinedButton.icon(
            key: ValueKey('adb-bonus-delete-${b.id}'),
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger, side: BorderSide(color: AppColors.danger)),
            onPressed: _busy ? null : () => _delete(b),
            icon: const Icon(Icons.delete_outline, size: 18),
            label: Text(s.t('adb_delete')),
          ),
        ]),
      ]),
    );
  }
}

/// 🎁 Bonus (0151, the Baş admin): the amount (an open one prefilled).
Future<void> adbizSetAdminBonus(BuildContext context, WidgetRef ref, AppStrings s, AdbizKassaRow row) async {
  final amount = await adbizAskBonusAmount(context, s, row.name, row.adminOpen);
  if (amount == null || !context.mounted) return;
  try {
    await ref.read(adbizRepositoryProvider).adminBonusSet(row.userId, amount);
    ref.invalidate(adbizKassaProvider);
    ref.invalidate(adbizBonusProvider);
    if (context.mounted) adbizSnack(context, s.t('adb_saved'));
  } catch (e) {
    if (context.mounted) adbizSnack(context, adbizError(s, e));
  }
}

/// "Bonusu sil" (0151, the Baş admin): asked first; only a bonus not taken.
Future<void> adbizRemoveAdminBonus(BuildContext context, WidgetRef ref, AppStrings s, AdbizKassaRow row) async {
  final open = row.adminOpen;
  if (open == null) return;
  if (!await adbizKassaAsk(context, s,
      key: 'adb-admin-bonus-remove-ask',
      icon: Icons.card_giftcard_outlined,
      color: AppColors.danger,
      title: s.t('adb_admin_bonus_remove_ask'),
      amount: adbizAmount(open),
      body: s.t('adb_admin_bonus_remove_body', {'name': row.name, 'sum': adbizAmount(open)}),
      ok: s.t('adb_admin_bonus_remove'))) {
    return;
  }
  try {
    await ref.read(adbizRepositoryProvider).adminBonusRemove(row.userId);
    ref.invalidate(adbizKassaProvider);
    ref.invalidate(adbizBonusProvider);
    if (context.mounted) adbizSnack(context, s.t('adb_admin_bonus_removed'));
  } catch (e) {
    if (context.mounted) adbizSnack(context, adbizError(s, e));
  }
}

/// The worker's own card (owner's approved picture, 05.12.2026): his photo
/// with a camera (he changes it here), his name in capitals, the Baş admin's
/// bonus on a green ribbon with "Bonusu götür" (0151), the warning and
/// "Hesabda yığılıb" = the daily pay not taken + the account (0150 / 0151) ›
/// Mənim hesabım. Hidden before 0145 is run.
class AdbizMyAccountCard extends ConsumerStatefulWidget {
  final AppStrings s;

  /// The browser-scrolled page draws the card instead; null = not shown.
  final Widget Function(AdbAccountView? view)? page;
  const AdbizMyAccountCard({super.key, required this.s, this.page});

  @override
  ConsumerState<AdbizMyAccountCard> createState() => _AdbizMyAccountCardState();
}

class _AdbizMyAccountCardState extends ConsumerState<AdbizMyAccountCard> {
  bool _busy = false, _uploading = false;

  AppStrings get s => widget.s;

  /// "Bonusu götür": asked first, then it joins the account.
  Future<void> _take(double amount) async {
    if (_busy) return; // a double tap never takes twice
    if (!await adbizKassaAsk(context, s,
        key: 'adb-bonus-take-ask',
        icon: Icons.card_giftcard_outlined,
        color: AppColors.online,
        title: s.t('adb_bonus_take_ask'),
        amount: adbizAmount(amount),
        body: s.t('adb_bonus_take_body', {'sum': adbizAmount(amount)}),
        ok: s.t('adb_bonus_take_yes'))) {
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(adbizRepositoryProvider).adminBonusTake();
      ref.invalidate(adbizBonusProvider);
      if (mounted) adbizSnack(context, s.t('adb_bonus_taken'));
    } catch (e) {
      if (mounted) adbizSnack(context, adbizError(s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 📷: the worker's own profile photo, the same way as on Profil.
  Future<void> _changePhoto(String uid) async {
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1024, maxHeight: 1024, imageQuality: 85);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      final gif = isGifBytes(bytes);
      if (gif && bytes.length > kGifMaxBytes) {
        if (mounted) adbizSnack(context, s.t('profile_gif_too_big'));
        return;
      }
      if (!mounted) return;
      final framing = await Navigator.of(context, rootNavigator: true).push<ImageFraming>(MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => ImageFrameEditorScreen(
            image: MemoryImage(bytes), aspect: 1, circle: true, title: s.t('profile_change_photo'), s: s),
      ));
      if (framing == null) return;
      setState(() => _uploading = true);
      await ref.read(profileRepositoryProvider).uploadAvatar(bytes, contentType: gif ? 'image/gif' : file.mimeType, framing: framing);
      ref.invalidate(publicProfileProvider(uid));
    } catch (_) {
      if (mounted) adbizSnack(context, s.t('profile_photo_error'));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = ref.watch(adbizMyKassaProvider).valueOrNull;
    if (k == null) return widget.page?.call(null) ?? const SizedBox.shrink(); // 0145 not run yet
    final b = ref.watch(adbizBonusProvider(null)).valueOrNull;
    final uid = ref.watch(currentUserIdProvider);
    final profile = uid == null ? null : ref.watch(publicProfileProvider(uid)).valueOrNull;
    final name = (profile?.fullName ?? ref.watch(currentUserProvider)?.fullName ?? '').trim();
    final initials = name.isEmpty
        ? '?'
        : name.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2).map((p) => p.characters.first.toUpperCase()).join();
    final open = b?.adminOpen;
    // "Hesabda yığılıb": the daily pay not taken + the account (owner: "birləşsin").
    final total = k.owed + (b?.balance ?? 0);
    void openAccount() => context.pushOnce('/profile/adbiz/account');
    if (widget.page != null) {
      return widget.page!(AdbAccountView(
        kassa: k,
        photo: profile?.avatarUrl,
        initials: initials,
        name: name,
        bonus: open,
        total: total,
        uploading: _uploading,
        take: _busy || open == null ? null : () => _take(open),
        changePhoto: uid == null || _uploading ? null : () => _changePhoto(uid),
        open: openAccount,
      ));
    }
    return Container(
      key: const ValueKey('adb-my-account-card'),
      decoration: BoxDecoration(
          color: AppColors.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.online, width: 2.4)),
      padding: const EdgeInsets.fromLTRB(14, 16, 0, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Stack(clipBehavior: Clip.none, children: [
            UserAvatar(imageUrl: profile?.avatarUrl, initials: initials, radius: 30),
            Positioned(
              right: -4,
              bottom: -2,
              child: Material(
                color: AppColors.card,
                shape: const CircleBorder(),
                child: InkWell(
                  key: const ValueKey('adb-my-photo'),
                  customBorder: const CircleBorder(),
                  onTap: uid == null || _uploading ? null : () => _changePhoto(uid),
                  child: Padding(
                    padding: const EdgeInsets.all(5),
                    child: _uploading
                        ? SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.text))
                        : Icon(Icons.photo_camera_outlined, size: 16, color: AppColors.text),
                  ),
                ),
              ),
            ),
          ]),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Text(name.toUpperCase(),
                  key: const ValueKey('adb-my-name'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 20, letterSpacing: 1, color: AppColors.text)),
            ),
          ),
        ]),
        // The Baş admin's bonus (0151): the owner's own design (SVG,
        // 05.12.2026) — gift, BONUS, the amount to the card's right edge,
        // "Bonusu Götür" under it.
        if (open != null) ...[
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: Transform.translate(
              // Over the card's 2.4 frame, as in the design.
              offset: const Offset(2.4, 0),
              child: AdbizBonusRibbon(
                amount: adbizAmount(open),
                bonusWord: s.t('adb_bonus_word'),
                takeLabel: s.t('adb_bonus_take'),
                onTake: _busy ? null : () => _take(open),
              ),
            ),
          ),
          const SizedBox(height: 4),
        ] else
          const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.only(right: 14),
          child: Text(s.t('adb_day_warning'),
              key: const ValueKey('adb-my-warning'), style: TextStyle(fontSize: 13.5, color: AppColors.textSoft)),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.only(right: 14),
          child: InkWell(
            key: const ValueKey('adb-my-bonus'),
            borderRadius: BorderRadius.circular(14),
            onTap: openAccount,
            child: Container(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.online, width: 1.4)),
              child: Row(children: [
                const SizedBox(width: 10),
                Icon(Icons.account_balance_wallet_outlined, size: 20, color: AppColors.adbGold),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(s.t('adb_bonus_balance'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: AppColors.text)),
                ),
                Container(
                  constraints: const BoxConstraints(minHeight: 52),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.online, width: 1.4)),
                  child: Text(adbizNumText(total),
                      key: const ValueKey('adb-my-bonus-amount'),
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: AppColors.online)),
                ),
                Icon(Icons.chevron_right, color: AppColors.text),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

/// "Mənim hesabım" (the approved mockup): today's daily pay, the account in
/// big numbers, how it was made and the last days with the running total.
class AdbizAccountScreen extends ConsumerStatefulWidget {
  /// Null = the worker himself; else the owner / Baş admin looks at [userId].
  final String? userId;
  const AdbizAccountScreen({super.key, this.userId});

  @override
  ConsumerState<AdbizAccountScreen> createState() => _AdbizAccountScreenState();
}

class _AdbizAccountScreenState extends ConsumerState<AdbizAccountScreen> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(kAdbizResyncEvery, (_) {
      if (!mounted) return;
      ref.invalidate(adbizBonusProvider(widget.userId));
      ref.invalidate(adbizMonthTakenProvider);
    });
  }

  Future<void> _refresh() async {
    ref.invalidate(adbizBonusProvider(widget.userId));
    ref.invalidate(adbizMonthTakenProvider);
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    ref.watch(currentLocaleProvider);
    final async = ref.watch(adbizBonusProvider(widget.userId));
    final b = async.valueOrNull;
    return Scaffold(
      backgroundColor: AppColors.adbBg,
      appBar: AppBar(title: Text(s.t('adb_my_account'))),
      body: SafeArea(
        top: false,
        child: b == null
            ? Center(
                child: async.isLoading
                    ? const CircularProgressIndicator()
                    : Text(async.hasError ? adbizError(s, async.error!) : s.t('adb_bonus_none'),
                        style: TextStyle(color: AppColors.adbTextSoft)))
            : browserAdbizOn(context, ref)
            ? AdbizMonthTakenCard(
                userId: widget.userId,
                page: (view) => browserAdbizAccount(AdbMyAccountData(
                    s: s,
                    b: b,
                    other: widget.userId != null,
                    taken: ref.watch(adbizMonthTakenProvider((widget.userId, DateTime.now().year, DateTime.now().month))).valueOrNull == null
                        ? null
                        : view,
                    onRefresh: _refresh)))
            : RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 96), children: [
                  _today(s, b),
                  const SizedBox(height: 12),
                  // "Bu ay götürdüyü" (0157); hidden until the SQL is run.
                  if (ref.watch(adbizMonthTakenProvider((widget.userId, DateTime.now().year, DateTime.now().month))).valueOrNull != null) ...[
                    AdbizMonthTakenCard(userId: widget.userId),
                    const SizedBox(height: 12),
                  ],
                  _balance(s, b),
                  const SizedBox(height: 12),
                  _days(s, b),
                ]),
              ),
      ),
    );
  }

  TextStyle get _label => TextStyle(fontSize: 13, letterSpacing: 0.4, color: AppColors.adbTextSoft);

  Widget _today(AppStrings s, AdbizBonus b) => AdbizGlass(
        key: const ValueKey('adb-account-today'),
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.t('adb_today_daily').toUpperCase(), style: _label),
              const SizedBox(height: 4),
              Text(adbizAmount(b.salaryToday), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: AppColors.adbText)),
            ]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: b.salaryTaken ? AppColors.adbIncome : AppColors.adbLine)),
            child: Text(b.salaryTaken ? s.t('adb_daily_taken') : s.t('adb_daily_not_taken'),
                key: const ValueKey('adb-account-taken'),
                style: TextStyle(fontSize: 14, color: b.salaryTaken ? AppColors.adbIncome : AppColors.adbTextSoft)),
          ),
        ]),
      );

  Widget _balance(AppStrings s, AdbizBonus b) => AdbizGlass(
        key: const ValueKey('adb-account-balance'),
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.t('adb_bonus_balance').toUpperCase(), style: _label),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(adbizAmount(b.balance),
                key: const ValueKey('adb-account-amount'),
                style: TextStyle(fontSize: 40, fontWeight: FontWeight.w600, color: AppColors.adbGold)),
          ),
          Text(s.t('adb_bonus_month_end'), style: TextStyle(fontSize: 13, color: AppColors.adbTextSoft)),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
                child: _part(
                    s.t('adb_salary_extra'), s.t('adb_bonus_days_calc', {'n': '${b.extraDays}', 'x': adbizNumText(b.extra)}), b.extraSum)),
            const SizedBox(width: 8),
            Expanded(
                child: _part(s.t('adb_salary_sunday_bonus'),
                    s.t('adb_bonus_days_calc', {'n': '${b.sundayDays}', 'x': adbizNumText(b.sunday)}), b.sundaySum)),
          ]),
          // The Baş admin's bonus taken into the account (0151).
          if (b.adminTaken > 0) ...[
            const SizedBox(height: 8),
            _part(s.t('adb_admin_bonus_part'), '', b.adminTaken),
          ],
          if (b.lastPaidAmount != null && b.lastPaidAt != null) ...[
            const SizedBox(height: 10),
            Text(s.t('adb_bonus_last_paid', {'sum': adbizAmount(b.lastPaidAmount!), 'date': dmy(b.lastPaidAt!.toLocal())}),
                key: const ValueKey('adb-account-last-paid'), style: TextStyle(fontSize: 13, color: AppColors.adbTextSoft)),
          ],
        ]),
      );

  Widget _part(String title, String calc, double sum) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: AppColors.adbPanelHi, borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: AppColors.adbTextSoft)),
          if (calc.isNotEmpty)
            Text(calc, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: AppColors.adbTextSoft)),
          const SizedBox(height: 2),
          Text(adbizAmount(sum), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.adbText)),
        ]),
      );

  Widget _days(AppStrings s, AdbizBonus b) {
    final rows = b.running.take(31).toList();
    return AdbizGlass(
      key: const ValueKey('adb-account-days'),
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.t('adb_recent_days'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.adbText)),
        if (rows.isEmpty)
          Padding(
              padding: const EdgeInsets.only(top: 8), child: Text(s.t('adb_bonus_none'), style: TextStyle(color: AppColors.adbTextSoft))),
        for (var i = 0; i < rows.length; i++)
          Container(
            key: ValueKey('adb-account-day-$i'),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(border: i == 0 ? null : Border(top: BorderSide(color: AppColors.adbLine))),
            child: Row(children: [
              SizedBox(
                width: 104,
                child: Text(dmy(rows[i].$1.date),
                    style: TextStyle(fontSize: 14.5, color: rows[i].$1.sunday > 0 ? AppColors.adbGold : AppColors.adbText)),
              ),
              Expanded(
                child: Text(
                  [
                    if (rows[i].$1.sunday > 0) '+${adbizNumText(rows[i].$1.sunday)}',
                    if (rows[i].$1.extra > 0) '+${adbizNumText(rows[i].$1.extra)}'
                  ].join(' '),
                  style: TextStyle(fontSize: 14.5, color: AppColors.adbIncome),
                ),
              ),
              Text(adbizAmount(rows[i].$2), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: AppColors.adbText)),
            ]),
          ),
        // Days an admin opened (0153): nothing written; shown to the owner /
        // Baş admin only (the server never sends them to the worker).
        if (widget.userId != null)
          for (final d in b.adminDays.reversed.take(31))
            Container(
              key: ValueKey('adb-account-admin-day-${isoDate(d)}'),
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.adbLine))),
              child: Row(children: [
                SizedBox(width: 104, child: Text(dmy(d), style: TextStyle(fontSize: 14.5, color: AppColors.adbTextSoft))),
                Expanded(
                    child: Text(s.t('adb_admin_opened_day'),
                        style: TextStyle(fontSize: 14.5, color: AppColors.adbTextSoft))),
              ]),
            ),
      ]),
    );
  }
}

/// 3 / 3.5 — no trailing zeros (the amounts' own way, without "AZN").
String adbizNumText(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);
