import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/localization/locale_controller.dart';
import '../../../core/router/safe_navigation.dart';
import '../../../core/theme/app_theme.dart';
import '../data/adbiz_repository.dart';
import '../domain/adbiz_models.dart';
import 'adbiz_company_screen.dart' show AdbizGlass;
import 'adbiz_kassa.dart';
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
  const AdbizSalaryCard({super.key, required this.s, required this.kassa, this.company, required this.onEdit, required this.onPay});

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
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
            decoration: BoxDecoration(color: AppColors.adbGold.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.t('adb_bonus_balance'), style: TextStyle(fontSize: 12, color: AppColors.adbTextSoft)),
                  Text(adbizAmount(r.bonusBalance),
                      key: ValueKey('adb-bonus-balance-${r.userId}'),
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.adbGold)),
                  Text(s.t('adb_bonus_leaves_kassa'), style: TextStyle(fontSize: 12, color: AppColors.adbTextSoft)),
                ]),
              ),
              OutlinedButton(
                key: ValueKey('adb-bonus-pay-${r.userId}'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.adbTeal,
                  side: BorderSide(color: r.bonusBalance > 0 ? AppColors.adbTeal : AppColors.adbLine),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: r.bonusBalance > 0 ? () => onPay(r) : null,
                child: Text(s.t('adb_bonus_pay')),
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

/// "Ödənildi": asked first; the account leaves the kassa (0150).
Future<void> adbizPayBonus(BuildContext context, WidgetRef ref, AppStrings s, AdbizKassaRow row) async {
  if (!await adbizKassaAsk(context, s,
      key: 'adb-bonus-pay-ask',
      icon: Icons.payments_outlined,
      color: AppColors.adbGold,
      title: s.t('adb_bonus_pay_ask'),
      amount: adbizAmount(row.bonusBalance),
      body: s.t('adb_bonus_pay_body', {'name': row.name, 'sum': adbizAmount(row.bonusBalance)}),
      ok: s.t('adb_bonus_yes_pay'))) {
    return;
  }
  try {
    final paid = await ref.read(adbizRepositoryProvider).bonusPay(row.userId);
    ref.invalidate(adbizKassaProvider);
    ref.invalidate(adbizKassaDetailProvider);
    ref.invalidate(adbizBonusProvider);
    if (context.mounted) adbizSnack(context, paid > 0 ? s.t('adb_bonus_paid') : s.t('adb_bonus_nothing'));
  } catch (e) {
    if (context.mounted) adbizSnack(context, adbizError(s, e));
  }
}

/// In the worker's Kassa card: "Hesabda yığılıb · 19 AZN ›" → Mənim hesabım.
/// Hidden before 0150 is run and while nothing is set for him.
class AdbizMyBonusLine extends ConsumerWidget {
  final AppStrings s;
  const AdbizMyBonusLine({super.key, required this.s});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = ref.watch(adbizBonusProvider(null)).valueOrNull;
    if (b == null || (!b.sundayBonus && b.balance <= 0)) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: InkWell(
        key: const ValueKey('adb-my-bonus'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.pushOnce('/profile/adbiz/account'),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.adbGold, width: 1.2)),
          child: Row(children: [
            Icon(Icons.account_balance_wallet_outlined, size: 20, color: AppColors.adbGold),
            const SizedBox(width: 8),
            Expanded(child: Text(s.t('adb_bonus_balance'), style: TextStyle(fontSize: 14.5, color: AppColors.text))),
            Text(adbizAmount(b.balance),
                key: const ValueKey('adb-my-bonus-amount'),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.adbGold)),
            Icon(Icons.chevron_right, color: AppColors.textSoft),
          ]),
        ),
      ),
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
      if (mounted) ref.invalidate(adbizBonusProvider(widget.userId));
    });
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
            : RefreshIndicator(
                onRefresh: () async => ref.invalidate(adbizBonusProvider(widget.userId)),
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 96), children: [
                  _today(s, b),
                  const SizedBox(height: 12),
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
      ]),
    );
  }
}

/// 3 / 3.5 — no trailing zeros (the amounts' own way, without "AZN").
String adbizNumText(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);
