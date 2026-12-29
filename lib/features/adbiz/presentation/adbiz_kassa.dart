import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/localization/locale_controller.dart';
import '../../../core/router/safe_navigation.dart';
import '../../../core/theme/app_theme.dart';
import '../../browser_work/adbiz_data.dart';
import '../../browser_work/adbiz_part.dart';
import '../../finance/domain/finance_models.dart' show money;
import '../data/adbiz_repository.dart';
import '../domain/adbiz_models.dart';
import 'adbiz_company_screen.dart' show AdbizGlass;
import 'adbiz_notebook_screen.dart' show adbizAmount;
import 'adbiz_month_taken.dart';
import 'adbiz_providers.dart';
import 'adbiz_salary.dart';
import 'adbiz_widgets.dart';

/// Kassa on the owner's panel (owner, 04–05.12.2026, SQL 0144 / 0145): one
/// row per worker with his open kassa; a tap opens his Kassa page (the
/// owner's picture). Seen only by the company's owner and the Baş admin.
class AdbizKassaCard extends StatelessWidget {
  final AppStrings s;
  final AdbizKassa kassa;
  /// The company's name as a chip (the Baş admin's page, several companies).
  final String? company;
  final String? title;
  const AdbizKassaCard({super.key, required this.s, required this.kassa, this.company, this.title});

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
          Expanded(child: Text(title ?? s.t('adb_kassa'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.adbText))),
          if (company != null) AdbizCompanyChip(company!),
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
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: AppColors.adbText)),
                      // "Yığılmış maaş" for the owner / Baş admin (0149).
                      if (r.owed > 0)
                        Text('${s.t('adb_salary_owed')}: ${adbizAmount(r.owed)}',
                            key: ValueKey('adb-kassa-owed-${r.userId}'),
                            style: TextStyle(fontSize: 12.5, color: AppColors.accent)),
                    ]),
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

/// ⋯ → "Maaş" (Baş admin only): the daily pay, the Sunday bonus and "Hər
/// gün əlavə" (0150, owner 05.12.2026), all editable; counted from today.
/// Returns (daily, Sunday bonus, extra) or null.
Future<(double, double, double)?> showAdbizSalaryDialog(BuildContext context, AppStrings s,
        {required double weekday, required double sunday, double extra = 0}) =>
    showDialog<(double, double, double)>(
        context: context, builder: (_) => _SalaryDialog(s: s, weekday: weekday, sunday: sunday, extra: extra));

class _SalaryDialog extends StatefulWidget {
  final AppStrings s;
  final double weekday, sunday, extra;
  const _SalaryDialog({required this.s, required this.weekday, required this.sunday, required this.extra});

  @override
  State<_SalaryDialog> createState() => _SalaryDialogState();
}

class _SalaryDialogState extends State<_SalaryDialog> {
  late final _wd = TextEditingController(text: _plain(widget.weekday));
  late final _su = TextEditingController(text: _plain(widget.sunday));
  late final _ex = TextEditingController(text: _plain(widget.extra));
  String? _err;

  @override
  void dispose() {
    _wd.dispose();
    _su.dispose();
    _ex.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    return AlertDialog(
      title: Text(s.t('adb_salary')),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            key: const ValueKey('adb-salary-weekday'),
            controller: _wd,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: s.t('adb_salary_daily'), suffixText: 'AZN'),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('adb-salary-sunday'),
            controller: _su,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: s.t('adb_salary_sunday_bonus'), suffixText: 'AZN'),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('adb-salary-extra'),
            controller: _ex,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: s.t('adb_salary_extra'), suffixText: 'AZN', helperText: s.t('adb_salary_hint'),
                errorText: _err),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.t('common_cancel'))),
        FilledButton(
          key: const ValueKey('adb-salary-save'),
          onPressed: () {
            final a = parseAmount(_wd.text);
            final b = parseAmount(_su.text);
            final c = _ex.text.trim().isEmpty ? 0.0 : parseAmount(_ex.text);
            if (a == null || b == null || c == null || a < 0 || b < 0 || c < 0) {
              setState(() => _err = s.t('adb_err_invalid_argument'));
              return;
            }
            Navigator.pop(context, (a, b, c));
          },
          child: Text(s.t('adb_save')),
        ),
      ],
    );
  }
}

String _plain(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

/// "Maaşı götür" after the worker closed his day (owner, 05.12.2026: "işçi
/// maaşı günü bağladıqda götürə bilər … hə və ya yox seçir"): Bəli = today's
/// salary leaves his kassa (once a day) → "Əməkdaşlığınız üçün təşəkkürlər";
/// Xeyr = nothing. Asked only when 0145 is run and not taken yet today.
Future<void> adbizAskSalary(BuildContext context, WidgetRef ref, AppStrings s) async {
  AdbizMyKassa? k;
  try {
    k = await ref.read(adbizRepositoryProvider).myKassa();
  } catch (_) {
    return; // 0145 not run / not a member: no question
  }
  // No daily pay today (a Sunday from 06.12, a day an admin opened — 0153): no question.
  if (k.salaryTaken || k.salaryToday <= 0 || !context.mounted) return;
  final yes = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      key: const ValueKey('adb-salary-ask'),
      title: Text(s.t('adb_salary_ask')),
      content: Text(s.t('adb_salary_ask_body', {'sum': adbizAmount(k!.salaryToday)})),
      actions: [
        TextButton(key: const ValueKey('adb-salary-no'), onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('adb_no'))),
        FilledButton(key: const ValueKey('adb-salary-yes'), onPressed: () => Navigator.pop(ctx, true), child: Text(s.t('adb_yes'))),
      ],
    ),
  );
  if (!context.mounted) return;
  if (yes == false) {
    // Not taken (owner, 05.12.2026, 0149): the salary piles up — shown with
    // its own icon and amount. Today's closed day is already in k.owed.
    await showAdbizOwedNotice(context, s, k.owed, k.owedDays);
    return;
  }
  if (yes != true) return;
  try {
    await ref.read(adbizRepositoryProvider).salaryTake();
    ref.invalidate(adbizMyKassaProvider);
    ref.invalidate(adbizKassaProvider);
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const ValueKey('adb-salary-thanks'),
        content: Text(s.t('adb_salary_thanks'), textAlign: TextAlign.center,
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: AppColors.text)),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
      ),
    );
  } catch (e) {
    if (context.mounted) adbizSnack(context, adbizError(s, e));
  }
}

/// "Yığılmış maaş" — the salary the worker did not take (0149): an icon, the
/// amount and the number of days.
Future<void> showAdbizOwedNotice(BuildContext context, AppStrings s, double owed, int days) => showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const ValueKey('adb-salary-owed'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: AppColors.online.withValues(alpha: 0.14), shape: BoxShape.circle),
            child: Icon(Icons.savings_outlined, size: 36, color: AppColors.online),
          ),
          const SizedBox(height: 12),
          Text(s.t('adb_salary_owed'), textAlign: TextAlign.center,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.text)),
          const SizedBox(height: 6),
          Text(adbizAmount(owed), key: const ValueKey('adb-salary-owed-amount'),
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w600, color: AppColors.online)),
          if (days > 0) Text(s.t('adb_salary_owed_days', {'n': '$days'}), style: TextStyle(fontSize: 14, color: AppColors.textSoft)),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
      ),
    );

/// The worker's notebook (owner, 05.12.2026: "İşçidə sadəcə kassa görünür"):
/// a card like Rasxod — only the open kassa amount. The salary is taken when
/// the day is closed (adbizAskSalary); the kassa is closed by the Baş admin
/// only. Hidden before 0145 is run.
class AdbizMyKassaCard extends ConsumerStatefulWidget {
  final AppStrings s;
  /// The day's Hədəf · Gəlir · Xərc · Kartla under the kassa (owner's picture,
  /// 05.12.2026 — in place of "Günün yekunu"); null = not shown. The target
  /// is null when the worker does not see it.
  final ({double? target, double income, double spent, double card})? day;

  /// The browser-scrolled page draws the card instead; null = not shown.
  final Widget Function(AdbizMyKassa? kassa)? page;
  const AdbizMyKassaCard({super.key, required this.s, this.day, this.page});

  @override
  ConsumerState<AdbizMyKassaCard> createState() => _AdbizMyKassaCardState();
}

class _AdbizMyKassaCardState extends ConsumerState<AdbizMyKassaCard> {
  Timer? _tick;

  AppStrings get s => widget.s;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(kAdbizResyncEvery, (_) {
      if (!mounted) return;
      ref.invalidate(adbizMyKassaProvider);
      ref.invalidate(adbizBonusProvider(null));
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = ref.watch(adbizMyKassaProvider).valueOrNull;
    if (widget.page != null) return widget.page!(k);
    if (k == null) return const SizedBox.shrink(); // 0145 not run yet
    return AdbizCard(
      key: const ValueKey('adb-my-kassa'),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.savings_outlined, color: AppColors.online, size: 28),
          const SizedBox(width: 8),
          Text(s.t('adb_kassa'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.text)),
        ]),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(color: AppColors.online.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.online, width: 1.6)),
          child: Row(children: [
            Expanded(child: Text(s.t('adb_kassa_now'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.text))),
            Text(adbizAmount(k.amount),
                key: const ValueKey('adb-my-kassa-amount'),
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: k.amount < 0 ? AppColors.danger : AppColors.online)),
          ]),
        ),
        // Hədəf · Gəlir · Xərc · Kartla (the salary not taken and the account
        // are on the worker's own card, AdbizMyAccountCard).
        if (widget.day != null) ...[
          const SizedBox(height: 14),
          _dayNumbers(widget.day!),
        ],
      ]),
    );
  }

  Widget _dayNumbers(({double? target, double income, double spent, double card}) d) {
    Widget n(String key, double v, Color c) => Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(money(v), key: ValueKey(key), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c)),
          ),
        );
    return Row(key: const ValueKey('adb-my-kassa-day'), mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      if (d.target != null) n('adb-my-kassa-target', d.target!, AppColors.text),
      n('adb-my-kassa-income', d.income, AppColors.online),
      n('adb-my-kassa-spent', d.spent, AppColors.danger),
      n('adb-my-kassa-card', d.card, AppColors.blue),
    ]);
  }
}

/// One line "💰 Yığılmış maaş (n gün) · 40 AZN" (0149) — the worker's card,
/// the Kassa page and the panel list.
class AdbizOwedLine extends StatelessWidget {
  final AppStrings s;
  final double owed;
  final int days;
  final bool light;
  const AdbizOwedLine({super.key, required this.s, required this.owed, required this.days, this.light = true});

  @override
  Widget build(BuildContext context) {
    final text = light ? AppColors.adbText : AppColors.text;
    final label = days > 0 ? '${s.t('adb_salary_owed')} · ${s.t('adb_salary_owed_days', {'n': '$days'})}' : s.t('adb_salary_owed');
    return Row(key: const ValueKey('adb-owed-line'), children: [
      Icon(Icons.savings_outlined, size: 20, color: AppColors.accent),
      const SizedBox(width: 8),
      Expanded(child: Text(label, style: TextStyle(fontSize: 14, color: text))),
      Text(adbizAmount(owed), key: const ValueKey('adb-owed-amount'),
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.accent)),
    ]);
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
      if (!mounted) return;
      ref.invalidate(adbizKassaDetailProvider(widget.userId));
      ref.invalidate(adbizMonthTakenProvider);
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(adbizKassaDetailProvider(widget.userId));
    ref.invalidate(adbizMonthTakenProvider);
  }

  // Never at once (owner, 05.12.2026: "Kassa birbaşa yox, bildirişlə
  // bağlansın. Və açılsın"): a question first, Xeyr / Bəli.
  Future<void> _close(AppStrings s, AdbizKassaDetail d) async {
    if (_busy) return;
    if (!await adbizKassaAsk(context, s,
        key: 'adb-kassa-close-ask',
        icon: Icons.lock_outline,
        color: AppColors.accent,
        title: s.t('adb_kassa_close_ask'),
        amount: adbizAmount(d.amount),
        body: '${d.name}\n${s.t('adb_kassa_close_body')}',
        ok: s.t('adb_kassa_yes_close'))) {
      return;
    }
    await _run(s, () => ref.read(adbizRepositoryProvider).kassaClose(d.userId), s.t('adb_kassa_closed_today'));
  }

  // "Kassanı aç" (0149): the last close is undone, the account goes on.
  Future<void> _reopen(AppStrings s, AdbizKassaDetail d) async {
    final id = d.lastCloseId;
    if (_busy || id == null) return;
    final last = d.history.where((h) => h.id == id).firstOrNull;
    if (!await adbizKassaAsk(context, s,
        key: 'adb-kassa-reopen-ask',
        icon: Icons.lock_open_outlined,
        color: AppColors.online,
        title: s.t('adb_kassa_reopen_ask'),
        amount: last != null ? adbizAmount(last.amount) : null,
        body: [if (last?.closedAt != null) '${s.t('adb_kassa_last_close')}: ${dmy(last!.closedAt!)}', s.t('adb_kassa_reopen_body')].join('\n'),
        ok: s.t('adb_kassa_yes_open'))) {
      return;
    }
    await _run(s, () => ref.read(adbizRepositoryProvider).kassaReopen(id), s.t('adb_kassa_reopened'));
  }

  Future<void> _run(AppStrings s, Future<void> Function() call, String done) async {
    setState(() => _busy = true);
    try {
      await call();
      ref.invalidate(adbizKassaDetailProvider(widget.userId));
      ref.invalidate(adbizKassaProvider);
      ref.invalidate(adbizMonthTakenProvider);
      if (mounted) adbizSnack(context, done);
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
    } else if (browserAdbizOn(context, ref)) {
      final taken = ref.watch(adbizMonthTakenProvider((widget.userId, DateTime.now().year, DateTime.now().month))).valueOrNull != null;
      body = AdbizMonthTakenCard(
        userId: widget.userId,
        page: (view) => browserAdbizKassa(AdbKassaData(
          s: s,
          d: d,
          chief: chief,
          busy: _busy,
          taken: taken ? view : null,
          onName: chief ? () => showAdbizBonusesSheet(context, s, widget.userId, d.name) : null,
          onClose: () => _close(s, d),
          onReopen: () => _reopen(s, d),
          onRefresh: _refresh,
        )),
      );
    } else {
      body = RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
          AdbizKassaView(
              s: s, d: d, onName: chief ? () => showAdbizBonusesSheet(context, s, widget.userId, d.name) : null),
          // "Bu ay götürdüyü" (0157) of this worker: the owner / Baş admin
          // see it here, the Baş admin corrects it; hidden until 0157.
          if (ref.watch(adbizMonthTakenProvider((widget.userId, DateTime.now().year, DateTime.now().month))).valueOrNull !=
              null) ...[
            const SizedBox(height: 14),
            AdbizMonthTakenCard(userId: widget.userId),
          ],
          if (chief) ...[
            const SizedBox(height: 14),
            AdbizKassaActions(
              s: s,
              d: d,
              busy: _busy,
              onClose: () => _close(s, d),
              onReopen: () => _reopen(s, d),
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
  /// The Baş admin taps the name → his bonuses (0152); null = a plain name.
  final VoidCallback? onName;
  const AdbizKassaView({super.key, required this.s, required this.d, this.onName});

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
      // 3. The worker's daily pay (05.12.2026: the name on one line, the
      // Sunday amount on one line, "Yığılmış maaş" under it).
      box(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: AppColors.adbTeal.withValues(alpha: 0.12), shape: BoxShape.circle),
            child: Icon(Icons.person_outline, size: 26, color: AppColors.adbTeal),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              InkWell(
                key: const ValueKey('adb-kassa-name'),
                onTap: onName,
                child: Text(onName == null ? d.name : '${d.name} ›', maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.adbText)),
              ),
              Text(s.t('adb_kassa_daily_pay'), style: TextStyle(fontSize: 14, color: AppColors.adbTextSoft)),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(adbizAmount(d.weekday), key: const ValueKey('adb-kassa-weekday'),
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: AppColors.online)),
              Text(
                  d.sundayBonus
                      ? '${s.t('adb_salary_sunday_bonus')} +${adbizAmount(d.sunday)}'
                      : '${s.t('adb_salary_sunday')} ${adbizAmount(d.sunday)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, color: AppColors.adbTextSoft)),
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
        ]),
        if (d.owed > 0) ...[
          const SizedBox(height: 10),
          Divider(height: 1, color: AppColors.adbLine),
          const SizedBox(height: 10),
          AdbizOwedLine(s: s, owed: d.owed, days: d.owedDays),
        ],
      ])),
    ]);
  }
}

/// The Baş admin's kassa buttons (owner, 05.12.2026: "kassanı gözəl dizayn
/// et … bildirişlə bağlansın. Və açılsın"): the state (open, or the last close
/// with its date and amount), "Kassanı bağla" and "Kassanı aç" side by side.
class AdbizKassaActions extends StatelessWidget {
  final AppStrings s;
  final AdbizKassaDetail d;
  final bool busy;
  final VoidCallback onClose, onReopen;
  const AdbizKassaActions(
      {super.key, required this.s, required this.d, required this.busy, required this.onClose, required this.onReopen});

  @override
  Widget build(BuildContext context) {
    final last = d.lastCloseId == null ? null : d.history.where((h) => h.id == d.lastCloseId).firstOrNull;
    final canOpen = last != null;
    return Container(
      key: const ValueKey('adb-kassa-actions'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.adbPanel,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.adbLine),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(canOpen ? Icons.lock_outline : Icons.lock_open_outlined, size: 22, color: canOpen ? AppColors.accent : AppColors.online),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              canOpen
                  ? '${s.t('adb_kassa_last_close')}: ${last.closedAt != null ? dmy(last.closedAt!) : ''} · ${adbizAmount(last.amount)}'
                  : s.t('adb_kassa_state_open'),
              key: const ValueKey('adb-kassa-state'),
              style: TextStyle(fontSize: 14.5, color: AppColors.adbText),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: SizedBox(
              height: 50,
              child: FilledButton.icon(
                key: const ValueKey('adb-kassa-close-chief'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: busy ? null : onClose,
                icon: const Icon(Icons.lock_outline, size: 20),
                label: FittedBox(child: Text(s.t('adb_kassa_close_btn'))),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SizedBox(
              height: 50,
              child: OutlinedButton.icon(
                key: const ValueKey('adb-kassa-reopen'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.online,
                  side: BorderSide(color: canOpen ? AppColors.online : AppColors.adbLine, width: 1.6),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: busy || !canOpen ? null : onReopen,
                icon: const Icon(Icons.lock_open_outlined, size: 20),
                label: FittedBox(child: Text(s.t('adb_kassa_reopen'))),
              ),
            ),
          ),
        ]),
      ]),
    );
  }
}

/// The kassa's question (close / open): an icon, the amount, Xeyr · Bəli.
Future<bool> adbizKassaAsk(BuildContext context, AppStrings s,
        {required String key,
        required IconData icon,
        required Color color,
        required String title,
        String? amount,
        required String body,
        required String ok}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: ValueKey(key),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.14), shape: BoxShape.circle),
            child: Icon(icon, size: 32, color: color),
          ),
          const SizedBox(height: 12),
          Text(title, textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.text)),
          if (amount != null) ...[
            const SizedBox(height: 6),
            Text(amount, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: color)),
          ],
          const SizedBox(height: 8),
          Text(body, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: AppColors.textSoft)),
        ]),
        actions: [
          TextButton(key: const ValueKey('adb-kassa-ask-no'), onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('adb_no'))),
          FilledButton(key: const ValueKey('adb-kassa-ask-yes'), onPressed: () => Navigator.pop(ctx, true), child: Text(ok)),
        ],
      ),
    ) ==
    true;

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
                      if (h.reopenedAt != null)
                        Text('${s.t('adb_kassa_reopened_tag')}: ${dmy(h.reopenedAt!)}',
                            key: ValueKey('adb-kassa-reopened-${h.id}'), style: TextStyle(fontSize: 12.5, color: AppColors.online)),
                    ]),
                  ),
                  Text(adbizAmount(h.amount),
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: h.reopenedAt != null ? AppColors.adbTextSoft : AppColors.adbText,
                          decoration: h.reopenedAt != null ? TextDecoration.lineThrough : null)),
                ]),
              ),
          ],
        ),
      ),
    );
  }
}
