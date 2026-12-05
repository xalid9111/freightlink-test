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
import 'adbiz_notebook_screen.dart' show adbizAmount;
import 'adbiz_providers.dart';
import 'adbiz_widgets.dart';

/// Kassa on the owner's panel (owner, 04–05.12.2026, SQL 0144 / 0145): one
/// row per worker with his open kassa; a tap opens his Kassa page (the
/// owner's picture). Seen only by the company's owner and the Baş admin.
class AdbizKassaCard extends StatelessWidget {
  final AppStrings s;
  final AdbizKassa kassa;
  const AdbizKassaCard({super.key, required this.s, required this.kassa});

  @override
  Widget build(BuildContext context) {
    final soft = TextStyle(fontSize: 12.5, color: AppColors.adbTextSoft);
    final k = kassa;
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
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              key: ValueKey('adb-kassa-${r.userId}'),
              borderRadius: BorderRadius.circular(14),
              onTap: () => context.pushOnce(
                  Uri(path: '/profile/adbiz/kassa/${r.userId}', queryParameters: {'name': r.name}).toString()),
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.adbLine)),
                child: Row(children: [
                  Expanded(
                    child: Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: AppColors.adbText)),
                  ),
                  Text(adbizAmount(r.amount),
                      key: ValueKey('adb-kassa-amount-${r.userId}'),
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: r.amount < 0 ? AppColors.danger : AppColors.online)),
                  Icon(Icons.chevron_right, color: AppColors.adbTextSoft),
                ]),
              ),
            ),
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

/// The worker's notebook (owner, 05.12.2026: "İşçidə sadəcə kassa görünür"):
/// a card like Rasxod — the open kassa amount, clearly, "Maaşı götürdüm"
/// (once a day → "Əməkdaşlığınız üçün təşəkkürlər") and "Kassa bağlandı"
/// (the money taken, 0 again). Hidden before 0145 is run.
class AdbizMyKassaCard extends ConsumerStatefulWidget {
  final AppStrings s;
  const AdbizMyKassaCard({super.key, required this.s});

  @override
  ConsumerState<AdbizMyKassaCard> createState() => _AdbizMyKassaCardState();
}

class _AdbizMyKassaCardState extends ConsumerState<AdbizMyKassaCard> {
  bool _busy = false;
  Timer? _tick;

  AppStrings get s => widget.s;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(kAdbizResyncEvery, (_) {
      if (mounted) ref.invalidate(adbizMyKassaProvider);
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _salary() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(adbizRepositoryProvider).salaryTake();
      ref.invalidate(adbizMyKassaProvider);
      ref.invalidate(adbizKassaProvider);
      if (mounted) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            key: const ValueKey('adb-salary-thanks'),
            content: Text(s.t('adb_salary_thanks'), textAlign: TextAlign.center,
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: AppColors.text)),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
          ),
        );
      }
    } catch (e) {
      if (mounted) adbizSnack(context, adbizError(s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _close() async {
    if (_busy) return;
    if (!await adbizConfirm(context, s, s.t('adb_kassa_close'), s.t('adb_kassa_close_worker_body'), ok: s.t('adb_kassa_close'))) return;
    setState(() => _busy = true);
    try {
      await ref.read(adbizRepositoryProvider).kassaClose();
      ref.invalidate(adbizMyKassaProvider);
      ref.invalidate(adbizKassaProvider);
      if (mounted) adbizSnack(context, s.t('adb_kassa_closed_today'));
    } catch (e) {
      if (mounted) adbizSnack(context, adbizError(s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = ref.watch(adbizMyKassaProvider).valueOrNull;
    if (k == null) return const SizedBox.shrink(); // 0145 not run yet
    return AdbizCard(
      key: const ValueKey('adb-my-kassa'),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.account_balance_wallet_outlined, color: AppColors.online, size: 28),
          const SizedBox(width: 8),
          Text(s.t('adb_kassa'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.text)),
        ]),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(color: AppColors.online.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            Expanded(child: Text(s.t('adb_kassa_now'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.text))),
            Text(adbizAmount(k.amount),
                key: const ValueKey('adb-my-kassa-amount'),
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: k.amount < 0 ? AppColors.danger : AppColors.online)),
          ]),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                key: const ValueKey('adb-salary-take'),
                onPressed: k.salaryTaken || _busy ? null : _salary,
                icon: Icon(k.salaryTaken ? Icons.check_circle_outline : Icons.payments_outlined),
                label: Text(s.t(k.salaryTaken ? 'adb_salary_taken' : 'adb_salary_take')),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                key: const ValueKey('adb-kassa-close-worker'),
                onPressed: _busy ? null : _close,
                icon: const Icon(Icons.lock_outline),
                label: Text(s.t('adb_kassa_close')),
              ),
            ),
          ),
        ]),
      ]),
    );
  }
}

/// The Kassa page of one worker (owner's picture, 05.12.2026) — the company's
/// owner and the Baş admin only: Hazırda kassada; Bugünkü hesab (Əvvəlki
/// qalıq, Nağd işlər, Karta daxil olub, İşçiyə ödənilib, Digər nağd xərclər,
/// Kassadan çıxarılıb, Gün sonu kassada); the worker's daily pay with
/// Ödənilib; the Baş admin's "Kassa bağlandı"; Kassa tarixçəsi.
class AdbizKassaScreen extends ConsumerStatefulWidget {
  final String userId;
  final String? userName;
  const AdbizKassaScreen({super.key, required this.userId, this.userName});

  @override
  ConsumerState<AdbizKassaScreen> createState() => _AdbizKassaScreenState();
}

class _AdbizKassaScreenState extends ConsumerState<AdbizKassaScreen> {
  bool _busy = false;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(kAdbizResyncEvery, (_) {
      if (mounted) ref.invalidate(adbizKassaDetailProvider(widget.userId));
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _close(AppStrings s, AdbizKassaDetail d) async {
    if (_busy) return;
    if (!await adbizConfirm(context, s, s.t('adb_kassa_close'), '${d.name} · ${adbizAmount(d.amount)}\n\n${s.t('adb_kassa_close_body')}',
        ok: s.t('adb_kassa_close'))) {
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(adbizRepositoryProvider).kassaClose(d.userId);
      ref.invalidate(adbizKassaDetailProvider(widget.userId));
      ref.invalidate(adbizKassaProvider);
      if (mounted) adbizSnack(context, s.t('adb_kassa_closed_today'));
    } catch (e) {
      if (mounted) adbizSnack(context, adbizError(s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final me = ref.watch(adbizMeProvider).valueOrNull;
    final chief = me?.chief == true;
    final async = ref.watch(adbizKassaDetailProvider(widget.userId));
    final d = async.valueOrNull;
    Widget body;
    if (d == null) {
      body = Center(
        child: async.hasError
            ? Padding(padding: const EdgeInsets.all(24), child: Text(adbizError(s, async.error!), textAlign: TextAlign.center))
            : const CircularProgressIndicator(),
      );
    } else {
      body = RefreshIndicator(
        onRefresh: () async => ref.invalidate(adbizKassaDetailProvider(widget.userId)),
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
          AdbizKassaView(s: s, d: d),
          if (chief) ...[
            const SizedBox(height: 14),
            SizedBox(
              height: 50,
              child: OutlinedButton.icon(
                key: const ValueKey('adb-kassa-close-chief'),
                onPressed: _busy ? null : () => _close(s, d),
                icon: const Icon(Icons.lock_outline),
                label: Text(s.t('adb_kassa_close')),
              ),
            ),
          ],
          const SizedBox(height: 14),
          AdbizKassaHistory(s: s, history: d.history),
        ]),
      );
    }
    return Scaffold(
      backgroundColor: AppColors.adbBg,
      appBar: AppBar(
        toolbarHeight: 72,
        backgroundColor: AppColors.adbBg,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.adbText,
        titleSpacing: 0,
        title: Row(children: [
          const UtepLogo(height: 36),
          Container(width: 1.5, height: 40, margin: const EdgeInsets.symmetric(horizontal: 14), color: AppColors.adbLine),
          Flexible(
            child: Text(s.t('adb_kassa'), maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: AppColors.adbText)),
          ),
        ]),
      ),
      body: body,
    );
  }
}

/// The page's three cards (the owner's picture), kept apart for the tests.
class AdbizKassaView extends StatelessWidget {
  final AppStrings s;
  final AdbizKassaDetail d;
  const AdbizKassaView({super.key, required this.s, required this.d});

  @override
  Widget build(BuildContext context) {
    final big = TextStyle(fontSize: 30, fontWeight: FontWeight.w600, color: d.amount < 0 ? AppColors.danger : AppColors.online);
    Widget box(Widget child) => Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.adbPanel,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.adbLine),
          ),
          child: child,
        );
    Widget line(String k, IconData icon, Color iconColor, String label, String value, Color valueColor, {bool band = false}) =>
        Container(
          key: ValueKey('adb-kassa-line-$k'),
          color: band ? AppColors.adbTextSoft.withValues(alpha: 0.08) : null,
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
          child: Row(children: [
            Icon(icon, size: 24, color: iconColor),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: TextStyle(fontSize: 15.5, color: band ? AppColors.adbTextSoft : AppColors.adbText))),
            Text(value, key: ValueKey('adb-kassa-val-$k'), style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: valueColor)),
          ]),
        );
    final minus = AppColors.accent;
    String neg(double v) => v == 0 ? adbizAmount(0) : '-${adbizAmount(v)}';
    final divider = Divider(height: 1, color: AppColors.adbLine);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // 1. Hazırda kassada.
      box(Row(children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(color: AppColors.adbTeal.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(16)),
          child: Icon(Icons.account_balance_wallet_outlined, size: 34, color: AppColors.adbTeal),
        ),
        Container(width: 1, height: 64, margin: const EdgeInsets.symmetric(horizontal: 16), color: AppColors.adbLine),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.t('adb_kassa_now'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: AppColors.adbText)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(adbizAmount(d.amount), key: const ValueKey('adb-kassa-now'), style: big),
            ),
          ]),
        ),
      ])),
      const SizedBox(height: 14),
      // 2. Bugünkü hesab.
      box(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.calculate_outlined, size: 28, color: AppColors.adbTeal),
          const SizedBox(width: 10),
          Text(s.t('adb_kassa_today'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.adbText)),
        ]),
        const SizedBox(height: 6),
        line('prev', Icons.savings_outlined, AppColors.adbTextSoft, s.t('adb_kassa_prev'), adbizAmount(d.previous), AppColors.adbText),
        divider,
        line('cash', Icons.add_circle_outline, AppColors.online, s.t('adb_kassa_cash_jobs'), '+${adbizAmount(d.cashToday)}',
            AppColors.online),
        line('card', Icons.credit_card, AppColors.adbTextSoft, s.t('adb_kassa_card_in'), adbizAmount(d.cardToday), AppColors.adbTextSoft,
            band: true),
        line('salary', Icons.remove_circle_outline, minus, s.t('adb_kassa_paid_worker'), neg(d.salaryToday), minus),
        divider,
        line('exp', Icons.remove_circle_outline, minus, s.t('adb_kassa_other_exp'), neg(d.expensesToday), minus),
        divider,
        line('out', Icons.remove_circle_outline, minus, s.t('adb_kassa_taken_out'), neg(d.closedToday),
            d.closedToday == 0 ? AppColors.adbTextSoft : minus),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(color: AppColors.adbTeal.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            Icon(Icons.account_balance_wallet_outlined, color: AppColors.adbTeal),
            const SizedBox(width: 12),
            Expanded(child: Text(s.t('adb_kassa_end'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.adbText))),
            Text(adbizAmount(d.amount), key: const ValueKey('adb-kassa-end'),
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: d.amount < 0 ? AppColors.danger : AppColors.online)),
          ]),
        ),
      ])),
      const SizedBox(height: 14),
      // 3. The worker's daily pay.
      box(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.person_outline, size: 40, color: AppColors.adbTeal),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.name, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.adbText)),
            Text(s.t('adb_kassa_daily_pay'), style: TextStyle(fontSize: 14.5, color: AppColors.adbTextSoft)),
            const SizedBox(height: 4),
            Text(adbizAmount(d.weekday), key: const ValueKey('adb-kassa-weekday'),
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: AppColors.online)),
            Text('${s.t('adb_salary_sunday')} ${adbizAmount(d.sunday)}', style: TextStyle(fontSize: 14, color: AppColors.adbTextSoft)),
          ]),
        ),
        Container(
          key: const ValueKey('adb-kassa-paid-chip'),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: (d.salaryTaken ? AppColors.online : AppColors.adbTextSoft).withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(d.salaryTaken ? Icons.check : Icons.schedule, size: 18, color: d.salaryTaken ? AppColors.online : AppColors.adbTextSoft),
            const SizedBox(width: 4),
            Text(s.t(d.salaryTaken ? 'adb_kassa_paid' : 'adb_kassa_unpaid'),
                style: TextStyle(fontWeight: FontWeight.w500, color: d.salaryTaken ? AppColors.online : AppColors.adbTextSoft)),
          ]),
        ),
      ])),
    ]);
  }
}

/// Kassa tarixçəsi: every close — the amount, the dates, who closed it.
class AdbizKassaHistory extends StatelessWidget {
  final AppStrings s;
  final List<AdbizKassaClose> history;
  const AdbizKassaHistory({super.key, required this.s, required this.history});

  @override
  Widget build(BuildContext context) {
    final soft = TextStyle(fontSize: 12.5, color: AppColors.adbTextSoft);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.adbPanel,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.adbLine),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: const ValueKey('adb-kassa-history'),
          tilePadding: EdgeInsets.zero,
          leading: Icon(Icons.history, color: AppColors.adbTeal, size: 28),
          iconColor: AppColors.adbText,
          collapsedIconColor: AppColors.adbText,
          title: Text(s.t('adb_kassa_history'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.adbText)),
          children: [
            if (history.isEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(s.t('adb_kassa_history_none'), style: soft)),
            for (final h in history)
              Padding(
                key: ValueKey('adb-kassa-close-row-${h.id}'),
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(h.closedAt != null ? dmy(h.closedAt!) : '', style: TextStyle(fontSize: 14, color: AppColors.adbText)),
                      if (h.closedByName.isNotEmpty) Text('${s.t('adb_kassa_closed_by')}: ${h.closedByName}', style: soft),
                    ]),
                  ),
                  Text(adbizAmount(h.amount), style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.adbText)),
                ]),
              ),
          ],
        ),
      ),
    );
  }
}
