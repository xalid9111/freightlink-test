import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/localization/app_strings.dart';
import '../../core/router/safe_navigation.dart';
import '../../core/theme/app_theme.dart';
import '../adbiz/domain/adbiz_models.dart';
import '../adbiz/presentation/adbiz_company_screen.dart' show AdbizPeriodTile, adbizFitSize;
import '../adbiz/presentation/adbiz_debts.dart' show AdbizPhoneFormatter;
import '../adbiz/presentation/adbiz_notebook_screen.dart'
    show AdbizNeonBarPainter, adbizAmount, adbizDayResult, adbizMonthTitle, adbizNum, adbizOwnDayGap;
import '../adbiz/presentation/adbiz_salary.dart' show adbizNumText;
import '../adbiz/presentation/adbiz_widgets.dart' show dmy, hhmm, utepLogoAsset;
import '../cargo/presentation/browser_loads/browser_field.dart';
import '../cargo/presentation/browser_loads/browser_loads_html.dart';
import '../cargo/presentation/browser_loads/browser_parts.dart' show cssColor;
import '../cargo/presentation/browser_loads/browser_view_stub.dart'
    if (dart.library.js_interop) '../cargo/presentation/browser_loads/browser_view_web.dart' show browserAssetUrl;
import '../finance/domain/finance_models.dart' show money;
import 'adbiz_data.dart';
import 'adbiz_html.dart';
import 'work_html.dart';
import 'work_view.dart';

// UTEP Reklam scrolled by the phone's own browser (owner, 28.12.2026, the
// admins' trial). Every number, right and action is the classic screens' own;
// here they are only drawn.

Widget _page(
  BuildContext context,
  AdbActions a,
  List<PageBlock> blocks, {
  required double top,
  required double bottom,
  String cls = '',
  Color? ground,
  Map<String, String> vars = const {},
  Future<void> Function()? onRefresh,
  ValueChanged<String>? onHold,
  Map<String, PageField> fields = const {},
  (String, int)? focus,
  Set<String> off = const {},
}) {
  final cs = Theme.of(context).colorScheme;
  return WorkPageView(
    css: adbizCss,
    cls: 'adb${cls.isEmpty ? '' : ' $cls'}',
    top: top,
    side: 16,
    bottom: bottom,
    blocks: blocks,
    onTap: (key, _) => a.run(key),
    onRefresh: onRefresh,
    onHold: onHold,
    fields: fields,
    focus: focus,
    off: off,
    vars: {
      if (ground != null) '--bg': cssColor(ground),
      '--swo': cssColor(cs.surfaceContainerHighest),
      '--swb': cssColor(cs.outline),
      '--swt': cssColor(AppColors.adbTeal),
      ...vars,
    },
  );
}

String _panel(String html, {String p = '16px'}) => '<div style="border-radius:20px;padding:$p;background:$aPanel;border:1px solid $aLine">$html</div>';

/// ListTile: a sign, the name, the line under it, ›.
String _tile(String icon, String title, String sub, {bool b = false}) => '<div class="nt" style="padding:8px 23px 8px 15px;min-height:calc(70px + 4px*var(--dn))">$icon'
    '<div class="x">${tx(title, s: 16, b: b, st: 'letter-spacing:.5px;line-height:round(1.5em,1px)')}'
    '${tx(sub, c: 'var(--iv)')}</div>${ico(Icons.chevron_right, 24, 'var(--iv)')}</div>';

const _tileCard = 'border-radius:18px;background:var(--card);border:1px solid var(--ln)';

// ---- one worker's kassa ------------------------------------------------------------------

class BrowserAdbizKassa extends StatefulWidget {
  final AdbKassaData data;
  const BrowserAdbizKassa({super.key, required this.data});

  @override
  State<BrowserAdbizKassa> createState() => _BrowserAdbizKassaState();
}

class _BrowserAdbizKassaState extends State<BrowserAdbizKassa> {
  /// Kassa tarixçəsi is open.
  bool _shown = false;

  @override
  Widget build(BuildContext context) {
    final x = widget.data, s = x.s, d = x.d;
    final a = AdbActions();
    return _page(context, a, top: 8, bottom: 32, ground: AppColors.adbBg, onRefresh: x.onRefresh, [
      PageBlock('now', _now(s, d)),
      PageBlock('today', cls: 'm14', _today(s, d)),
      PageBlock('pay', cls: 'm14', _pay(s, d, x.onName, a)),
      if (x.taken case final taken?) PageBlock('taken', cls: 'm14', takenCard(s, taken, a)),
      if (x.chief) PageBlock('acts', cls: 'm14', _acts(x, a)),
      PageBlock('hist', cls: 'm14', _history(s, d.history, a)),
    ]);
  }

  String _now(AppStrings s, AdbizKassaDetail d) => _panel(rowOf([
        '<span class="sq" style="width:64px;height:64px;border-radius:16px;background:${cssColor(AppColors.adbTeal, 0.12)};color:$aTeal">${ico(Icons.account_balance_wallet_outlined, 34)}</span>',
        '<s style="width:1px;height:64px;margin:0 16px;background:$aLine"></s>',
        grow(tx(s.t('adb_kassa_now'), s: 16, c: aText) + fitted(sum(adbizAmount(d.amount), 30, plusMinus(d.amount)))),
      ]));

  String _today(AppStrings s, AdbizKassaDetail d) {
    String line(IconData icon, String iconColor, String label, String value, String c, {bool band = false}) => rowOf([
          ico(icon, 24, iconColor),
          wide(12),
          grow(tx(label, s: 15.5, c: band ? aSoft : aText)),
          sum(value, 15.5, c),
        ], style: 'padding:11px 4px${band ? ';background:${cssColor(AppColors.adbTextSoft, 0.08)}' : ''}');
    String neg(double v) => v == 0 ? adbizAmount(0) : '-${adbizAmount(v)}';
    const minus = Icons.remove_circle_outline;
    return _panel([
      rowOf([ico(Icons.calculate_outlined, 28, aTeal), wide(10), grow(tx(s.t('adb_kassa_today'), s: 18, b: true, c: aText))]),
      gap(6),
      line(Icons.savings_outlined, aSoft, s.t('adb_kassa_prev'), adbizAmount(d.previous), aText),
      rule(),
      line(Icons.add_circle_outline, green, s.t('adb_kassa_cash_jobs'), '+${adbizAmount(d.cashToday)}', green),
      line(Icons.credit_card, aSoft, s.t('adb_kassa_card_in'), adbizAmount(d.cardToday), aSoft, band: true),
      line(minus, accent, s.t('adb_kassa_paid_worker'), neg(d.salaryToday), accent),
      rule(),
      line(minus, accent, s.t('adb_kassa_other_exp'), neg(d.expensesToday), accent),
      rule(),
      line(minus, accent, s.t('adb_kassa_taken_out'), neg(d.closedToday), d.closedToday == 0 ? aSoft : accent),
      gap(10),
      rowOf([
        ico(Icons.account_balance_wallet_outlined, 24, aTeal),
        wide(12),
        grow(tx(s.t('adb_kassa_end'), s: 17, b: true, c: aText)),
        sum(adbizAmount(d.amount), 20, plusMinus(d.amount)),
      ], style: 'padding:12px 14px;border-radius:14px;background:${cssColor(AppColors.adbTeal, 0.12)}'),
    ].join());
  }

  String _pay(AppStrings s, AdbizKassaDetail d, VoidCallback? onName, AdbActions a) {
    final paid = d.salaryTaken, c = paid ? green : aSoft;
    final days = d.owedDays > 0 ? '${s.t('adb_salary_owed')} · ${s.t('adb_salary_owed_days', {'n': '${d.owedDays}'})}' : s.t('adb_salary_owed');
    return _panel([
      rowOf([
        '<span class="sq" style="width:44px;height:44px;border-radius:50%;background:${cssColor(AppColors.adbTeal, 0.12)};color:$aTeal">${ico(Icons.person_outline, 26)}</span>',
        wide(12),
        grow('<div${onName == null ? '' : ' class="tap" style="width:fit-content;max-width:100%" ${a.tap('name', onName)}'}>'
            '${tx(onName == null ? d.name : '${d.name} ›', s: 17, b: true, c: aText, n: 1)}</div>${tx(s.t('adb_kassa_daily_pay'), c: aSoft)}'),
      ]),
      gap(12),
      rowOf([
        grow([
          tx(adbizAmount(d.weekday), s: 24, b: true, c: green),
          tx(d.sundayBonus ? '${s.t('adb_salary_sunday_bonus')} +${adbizAmount(d.sunday)}' : '${s.t('adb_salary_sunday')} ${adbizAmount(d.sunday)}', c: aSoft, n: 1),
        ].join()),
        '<div class="rw" style="flex:none;gap:4px;padding:6px 12px;border-radius:20px;background:${cssColor(paid ? AppColors.online : AppColors.adbTextSoft, 0.14)};color:$c">'
            '${ico(paid ? Icons.check : Icons.schedule, 18)}${tx(s.t(paid ? 'adb_kassa_paid' : 'adb_kassa_unpaid'), tag: 'span', cls: 'nw')}</div>',
      ]),
      if (d.owed > 0) ...[
        rule(10),
        rowOf([ico(Icons.savings_outlined, 20, accent), wide(8), grow(tx(days, c: aText)), sum(adbizAmount(d.owed), 15, accent)]),
      ],
    ].join());
  }

  String _acts(AdbKassaData x, AdbActions a) {
    final s = x.s, d = x.d;
    final last = d.lastCloseId == null ? null : d.history.where((h) => h.id == d.lastCloseId).firstOrNull;
    String btn(String key, VoidCallback f, bool on, IconData icon, String label, String look) =>
        '<button type="button" class="x rw bt${on ? ' tap' : ''}" ${on ? a.tap(key, f) : 'disabled'} style="height:50px;padding:0 24px 0 16px!important;border-radius:14px;$look">'
        '${ico(icon, 20)}<div class="ft ctr x" data-fit=""><span>${esc(label)}</span></div></button>';
    return _panel([
      rowOf([
        ico(last != null ? Icons.lock_outline : Icons.lock_open_outlined, 22, last != null ? accent : green),
        wide(8),
        grow(tx(
            last != null
                ? '${s.t('adb_kassa_last_close')}: ${last.closedAt != null ? dmy(last.closedAt!) : ''} · ${adbizAmount(last.amount)}'
                : s.t('adb_kassa_state_open'),
            s: 14.5,
            c: aText)),
      ]),
      gap(12),
      '<div class="rw" style="gap:10px">${btn('close', x.onClose, !x.busy, Icons.lock_outline, s.t('adb_kassa_close_btn'), x.busy ? 'background:var(--tx12)' : 'background:$accent;color:#fff!important')}'
          '${btn('reopen', x.onReopen, !x.busy && last != null, Icons.lock_open_outlined, s.t('adb_kassa_reopen'), 'box-shadow:inset 0 0 0 1.6px ${last != null ? green : aLine};${!x.busy && last != null ? 'color:$green!important' : ''}')}</div>',
    ].join());
  }

  String _history(AppStrings s, List<AdbizKassaClose> list, AdbActions a) => _panel(p: '0 16px', [
        '<div class="rw tap" ${a.tap('hist', () => setState(() => _shown = !_shown))} style="min-height:calc(56px + 4px*var(--dn));padding:8px 0">${[
          ico(Icons.history, 28, aTeal),
          wide(16),
          grow(tx(s.t('adb_kassa_history'), s: 17, b: true, c: aText)),
          wide(16),
          ico(_shown ? Icons.expand_less : Icons.expand_more, 24, aText),
        ].join()}</div>',
        if (_shown) ...[
          if (list.isEmpty) '<div style="padding-bottom:12px;text-align:center">${tx(s.t('adb_kassa_history_none'), s: 12.5, c: aSoft)}</div>',
          for (final h in list)
            rowOf([
              grow([
                tx(h.closedAt != null ? dmy(h.closedAt!) : '', c: aText),
                if (h.closedByName.isNotEmpty) tx('${s.t('adb_kassa_closed_by')}: ${h.closedByName}', s: 12.5, c: aSoft),
                if (h.reopenedAt != null) tx('${s.t('adb_kassa_reopened_tag')}: ${dmy(h.reopenedAt!)}', s: 12.5, c: green),
              ].join()),
              tx(adbizAmount(h.amount), b: true, c: h.reopenedAt != null ? aSoft : aText, st: h.reopenedAt != null ? 'text-decoration:line-through' : '', tag: 'span', cls: 'nw'),
            ], cls: 'top', style: 'padding-bottom:10px'),
        ],
      ].join());
}

// ---- "Mənim hesabım" -----------------------------------------------------------------------

class BrowserAdbizAccount extends StatelessWidget {
  final AdbMyAccountData data;
  const BrowserAdbizAccount({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final s = data.s, b = data.b;
    final a = AdbActions();
    String label(String key) => tx(s.t(key).toUpperCase(), s: 13, c: aSoft, st: 'letter-spacing:.4px');
    String part(String title, String calc, double v) => '<div class="x" style="padding:10px;border-radius:12px;background:$aHigh">${[
          tx(title, s: 12, c: aSoft, n: 1),
          if (calc.isNotEmpty) tx(calc, s: 12, c: aSoft, n: 1),
          gap(2),
          tx(adbizAmount(v), s: 17, b: true, c: aText),
        ].join()}</div>';
    String day(int i, List<String> parts) => rowOf(parts, style: 'padding:10px 0${i == 0 ? '' : ';border-top:1px solid $aLine'}');
    String date(DateTime d, String c) => '<div style="flex:none;width:104px">${tx(dmy(d), s: 14.5, c: c)}</div>';
    final rows = b.running.take(31).toList();
    return _page(context, a, top: 14, bottom: 96, ground: AppColors.adbBg, onRefresh: data.onRefresh, [
      PageBlock(
          'today',
          _panel(rowOf([
            grow(label('adb_today_daily') + gap(4) + tx(adbizAmount(b.salaryToday), s: 22, b: true, c: aText)),
            '<div style="flex:0 1 auto;padding:6px 10px;border-radius:10px;border:1px solid ${b.salaryTaken ? aIncome : aLine}">'
                '${tx(s.t(b.salaryTaken ? 'adb_daily_taken' : 'adb_daily_not_taken'), c: b.salaryTaken ? aIncome : aSoft)}</div>',
          ]))),
      if (data.taken case final taken?) PageBlock('taken', cls: 'm12', takenCard(s, taken, a)),
      PageBlock(
          'balance',
          cls: 'm12',
          _panel([
            label('adb_bonus_balance'),
            gap(6),
            fitted(sum(adbizAmount(b.balance), 40, aGold)),
            tx(s.t('adb_bonus_month_end'), s: 13, c: aSoft),
            gap(14),
            rowOf([
              part(s.t('adb_salary_extra'), s.t('adb_bonus_days_calc', {'n': '${b.extraDays}', 'x': adbizNumText(b.extra)}), b.extraSum),
              wide(8),
              part(s.t('adb_salary_sunday_bonus'), s.t('adb_bonus_days_calc', {'n': '${b.sundayDays}', 'x': adbizNumText(b.sunday)}), b.sundaySum),
            ]),
            if (b.adminTaken > 0) '${gap(8)}<div class="rw"><div style="max-width:100%">${part(s.t('adb_admin_bonus_part'), '', b.adminTaken)}</div></div>',
            if (b.lastPaidAmount != null && b.lastPaidAt != null)
              gap(10) + tx(s.t('adb_bonus_last_paid', {'sum': adbizAmount(b.lastPaidAmount!), 'date': dmy(b.lastPaidAt!.toLocal())}), s: 13, c: aSoft),
          ].join())),
      PageBlock(
          'days',
          cls: 'm12',
          _panel([
            tx(s.t('adb_recent_days'), s: 16, b: true, c: aText),
            if (rows.isEmpty) gap(8) + tx(s.t('adb_bonus_none'), c: aSoft),
            for (final (i, (d, total)) in rows.indexed)
              day(i, [
                date(d.date, d.sunday > 0 ? aGold : aText),
                grow(tx([if (d.sunday > 0) '+${adbizNumText(d.sunday)}', if (d.extra > 0) '+${adbizNumText(d.extra)}'].join(' '), s: 14.5, c: aIncome)),
                sum(adbizAmount(total), 14.5, aText),
              ]),
            // Days an admin opened: only for the owner / Baş admin.
            if (data.other)
              for (final d in b.adminDays.reversed.take(31)) day(1, [date(d, aSoft), grow(tx(s.t('adb_admin_opened_day'), s: 14.5, c: aSoft))]),
          ].join())),
    ]);
  }
}

// ---- "Reklam idarəetməsi" ------------------------------------------------------------------

class BrowserAdbizAdmin extends StatelessWidget {
  final AdbAdminData data;
  const BrowserAdbizAdmin({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final s = data.s, list = data.companies;
    final a = AdbActions();
    void open(AdbizKassaRow r) => context.pushOnce('/profile/adbiz/kassa/${r.userId}');
    return _page(
      context,
      a,
      top: 12,
      bottom: 96,
      onRefresh: data.onRefresh,
      onHold: (id) {
        final c = list.where((c) => c.id == id).firstOrNull;
        if (c != null) data.onDelete(c);
      },
      [
        PageBlock(
            'head',
            '<div style="padding:6.72px 14px;line-height:0;text-align:center"><img alt="" style="height:56px" src="${esc(browserAssetUrl(utepLogoAsset(Theme.of(context).brightness)))}"></div>'
                '${gap(10)}${tx(s.t('adb_admin_note'), c: soft, st: 'text-align:center')}${gap(14)}'
                '${data.loading ? '<div class="wait" style="padding:0"><i></i></div>' : ''}'),
        for (final c in list)
          if (data.kassa[c.id] case final kassa?) ...[
            PageBlock('kassa-${c.id}', kassaCard(s, kassa, a, open, id: '-${c.id}', company: c.name, title: s.t('adb_kassa_general')) + gap(12)),
            PageBlock('pay-${c.id}', salaryCard(s, kassa, a, data, id: '-${c.id}', company: c.name) + gap(12)),
          ],
        if (list.isNotEmpty) PageBlock('title', '<div style="padding:10px 2px 8px">${tx(s.t('adb_companies').toUpperCase(), s: 13, c: soft, st: 'letter-spacing:.5px')}</div>'),
        for (final c in list)
          PageBlock(
              'c-${c.id}',
              '<div class="tap" data-sw="${esc(c.id)}" ${a.tap('company-${c.id}', () => context.pushOnce('/profile/adbiz/company/${c.id}'))} style="margin-bottom:8px;$_tileCard">'
              '${_tile(ico(Icons.campaign_outlined, 24, c.isActive ? accent : soft), c.name, '${s.t('adb_company_target')}: ${money(c.dailyTarget)}${c.isActive ? '' : ' · ${s.t('adb_company_off')}'}', b: true)}</div>'),
      ],
    );
  }
}

// ---- one company -----------------------------------------------------------------------------

Map<String, PageField> _debtFields(AdbDebtsView d) => {
      'debt-title': PageField(d.title),
      'debt-phone': PageField(d.phone, formats: const [AdbizPhoneFormatter()]),
      'debt-amount': PageField(d.amount, onSubmit: d.add),
    };

class BrowserAdbizCompany extends StatelessWidget {
  final AdbCompanyData data;
  final AdbDebtsView debts;
  const BrowserAdbizCompany({super.key, required this.data, required this.debts});

  @override
  Widget build(BuildContext context) {
    final d = data, s = d.s, c = d.company, r = d.r;
    final a = AdbActions();
    void open(AdbizKassaRow r) => context.pushOnce('/profile/adbiz/kassa/${r.userId}');
    final width = MediaQuery.sizeOf(context).width;
    final ground = cssColor(AppColors.adbBg), glow = cssColor(AppColors.adbBgGlow);
    final blocks = [
      PageBlock('period', _period(a, width)),
      PageBlock('totals', cls: 'm14', _totals(MediaQuery.textScalerOf(context), width)),
      if (d.tilesError != null)
        PageBlock('tiles', cls: 'm14', tx(d.tilesError, c: aSoft))
      else if (d.tiles.isNotEmpty)
        PageBlock('tiles', cls: 'm14', _tiles(a)),
      PageBlock(
          'days',
          cls: 'm14',
          rowOf([
            ico(Icons.calendar_today_outlined, 20, aSoft),
            wide(10),
            grow(tx('${s.t('adb_days_open')}: ${r?.daysOpen ?? 0}  ·  ${s.t('adb_days_closed')}: ${r?.daysClosed ?? 0}', s: 15, c: aSoft, cls: 'dbl')),
          ], style: 'padding:0 12px')),
      PageBlock(
          'whead',
          cls: 'm22',
          rowOf([
                grow(tx(s.t('adb_workers'), s: 22, b: true, c: aText)),
                if (d.canStaff)
                  workButton('fb', a.put('member-add', d.onAddMember), s.t(d.chief ? 'adb_add_member' : 'adb_add_worker'),
                      icon: Icons.add.codePoint, on: !d.busy, style: 'padding:calc(14px + 2px*max(0,var(--dn))) calc(16px + 4px*max(0,var(--dn)))!important;border-radius:14px${d.busy ? '' : ';background:$aTeal'}'),
              ]) +
              gap(12)),
      if (r != null && r.workers.isEmpty) PageBlock('w-none', '<div style="padding:12px 12px 2px">${tx(s.t('adb_no_workers'), s: 15, c: aSoft)}</div>'),
      for (final w in r?.workers ?? const <AdbizWorkerSum>[]) PageBlock('w-${w.userId}', _worker(w, a)),
      ...debtBlocks(s, debts, a, cls: 'm14'),
      if (d.kassa case final kassa?) PageBlock('kassa', cls: 'm14', kassaCard(s, kassa, a, open)),
      if (c != null) PageBlock('target', cls: 'm14', _target(c, a)),
      if (c != null) PageBlock('words', cls: 'm14', _words(c, a)),
      PageBlock('exps', cls: 'm14', _expenses(a)),
      PageBlock('arch', cls: 'm14', _archive(a)),
    ];
    // The menus open over the button just tapped.
    for (final w in r?.workers ?? const <AdbizWorkerSum>[]) {
      a.put('w-menu-${w.userId}', () async {
        final v = await workMenu<String>(context, [for (final (v, label) in d.workerMenu(w)) PopupMenuItem(value: v, child: Text(label))]);
        if (v != null) d.onWorkerMenu(v, w);
      });
    }
    a.put('debt-worker', () async {
      final v = await workMenu<String>(context, [for (final w in debts.workers) PopupMenuItem(value: w.id, child: Text(w.name))], initialValue: debts.worker);
      if (v != null) debts.pick(v);
    });
    // The ground's light runs from corner to corner, as in the classic page.
    return LayoutBuilder(
      builder: (context, box) => _page(
      context,
      a,
      top: 8,
      bottom: 32,
      cls: 'cmpn',
      vars: {'--grd': 'linear-gradient(${180 + math.atan(box.maxWidth / math.max(1, box.maxHeight)) * 180 / math.pi}deg,$glow,$ground 30%,$ground 75%,$glow)'},
      ground: AppColors.adbBg,
      onRefresh: d.onRefresh,
      fields: _debtFields(debts),
      off: {if (debts.busy) 'debt-add'},
      blocks,
      ),
    );
  }

  String _period(AdbActions a, double width) {
    final d = data, s = d.s;
    String pill(AdbizPeriod p, String key) {
      final on = p == d.period;
      return '<button type="button" class="tap l1" ${a.tap('p-${p.name}', () => d.onPeriod(p))} style="color:${on && AppColors.isDay ? '#fff' : aText}'
          '${on ? ';background:${cssColor(AppColors.adbTeal, AppColors.isDay ? 1 : 0.45)}' : ''}">${esc(s.t(key))}</button>';
    }

    final pills = '<div class="prd" style="border:1px solid $aLine">${pill(AdbizPeriod.day, 'adb_period_day')}${pill(AdbizPeriod.month, 'adb_period_month')}${pill(AdbizPeriod.year, 'adb_period_year')}</div>';
    final date = '<div class="rw" style="flex:none">${iconBtn(a, 'prev', Icons.chevron_left, () => d.onShift(-1), c: aText)}${sum(d.periodLabel, 17, aText)}'
        '${iconBtn(a, 'next', Icons.chevron_right, () => d.onShift(1), c: aText)}</div>';
    return glass(p: '10px', width - 54 < 340 ? '$pills${gap(6)}<div class="rw" style="justify-content:center">$date</div>' : rowOf([grow(pills), '<s style="width:1px;height:40px;margin:0 6px;background:$aLine"></s>', date]));
  }

  String _totals(TextScaler scaler, double width) {
    final d = data, s = d.s, r = d.r;
    final income = adbizAmount(r?.income ?? 0), card = adbizAmount(r?.card ?? 0);
    final size = adbizFitSize([income, d.minusText, card], (width - 66.6 - 16) / 3 - 20, scaler);
    String chip(String label, String value, Color mark, String c) =>
        '<div style="flex:1 1 0;min-width:0;display:flex;flex-direction:column;justify-content:space-between;padding:9px 9px 10px;border-radius:14px;border:1px solid $aLine;background:${cssColor(AppColors.adbBg, 0.55)}">'
        '<div class="rw top" style="justify-content:center"><s style="width:8px;height:8px;margin:4px 5px 0 0;border-radius:2px;background:${cssColor(mark)}"></s>'
        '${tx(label, s: 11.5, c: aSoft, n: 2, st: 'text-align:center;line-height:1.25;min-width:0')}</div>'
        '${gap(6)}<div class="ft ctr" data-fit=""><span>${sum(value, size, c)}</span></div></div>';
    return '<div style="padding:0 6px 8px">${tx(d.caption, c: aSoft)}</div>'
        '${glass(hi: true, p: '14.3px 16.3px', [
          tx(s.t('adb_net_income').toUpperCase(), s: 12.5, c: aSoft, st: 'letter-spacing:.5px'),
          gap(2),
          fitted(sum(adbizAmount(d.net), 34, aGold)),
          if (d.oldNet != 0) tx(s.t('adb_old_included', {'amount': adbizAmount(d.oldNet)}), s: 12.5, c: aSoft),
          gap(12),
          '<div style="display:flex;gap:8px">${chip(s.t('adb_income'), income, AppColors.adbIncome, aText)}${chip(s.t('adb_minus'), d.minusText, AppColors.adbSpend, aSpend)}'
              '${chip(s.t('adb_card_moved'), card, AppColors.adbNet, aText)}</div>',
        ].join())}';
  }

  String _tiles(AdbActions a) {
    final d = data, s = d.s;
    return [
      for (final t in d.tiles)
        '<div class="rw tap" ${a.tap('tile-${t.key}', () => d.onTile(t.key))} style="margin-bottom:6px;border-radius:14px;padding:${t.selected ? '11.6px 13.6px' : '11px 13px'};'
            'background:${t.selected ? aHigh : aPanel};box-shadow:inset 0 0 0 ${t.selected ? '1.6px $aTeal' : '1px $aLine'}">'
            '<div style="flex:none;width:74px">${tx(t.title, b: true, c: aText, n: 1)}</div>'
            '<div style="flex:none;width:calc((100% - 86px)*.5);height:8px;border-radius:4px;background:$aLine"><div style="height:8px;border-radius:4px;background:$aIncome;width:${(AdbizPeriodTile.share(t.sum.net, d.maxNet) * 100).toStringAsFixed(2)}%"></div></div>'
            '${wide(12)}<div style="flex:0 1 auto;max-width:calc((100% - 86px)*.5);min-width:0">${fitted('<div style="text-align:right">${tx(AdbizPeriodTile.whole(t.sum.net), b: true, c: aText)}'
                '${tx(s.t('adb_row_gap', {'amount': AdbizPeriodTile.whole(t.sum.gap)}), s: 11.5, c: aSpend)}</div>', side: 'right')}</div></div>',
      gap(8),
      tx(s.t('adb_tiles_legend'), s: 12.5, c: aSoft),
      if (d.oldMonth case (final title, final line))
        gap(10) +
            glass(p: '8px 4px 8px 14px', rowOf([
              ico(Icons.history, 24, aTeal),
              wide(10),
              grow(tx(title, s: 15, b: true, c: aText) + tx(line, s: 13.5, c: aSoft, cls: 'dbl')),
              iconBtn(a, 'old-edit', Icons.edit_outlined, d.busy ? null : d.onOldMonth, c: d.busy ? '' : aText, label: title),
            ])),
    ].join();
  }

  String _worker(AdbizWorkerSum w, AdbActions a) {
    final d = data, s = d.s;
    final owner = w.role == 'owner', c = owner ? AppColors.adbTeal : AppColors.adbNet;
    return glass(
      p: '12px 4px 12px 14px',
      style: 'margin-bottom:10px',
      tap: a.tap('w-${w.userId}', () => d.onWorker(w)),
      rowOf([
        '<span class="sq" style="width:52px;height:52px;border-radius:50%;background:${cssColor(c, 0.18)};color:${cssColor(c)}">${ico(owner ? Icons.workspace_premium_outlined : Icons.person_outline, 28)}</span>',
        wide(14),
        grow(tx(w.name, s: 17, b: true, c: w.isActive ? aText : aSoft, n: 1) +
            tx([
              s.t(owner ? 'adb_role_owner' : 'adb_role_worker'),
              if (!w.isActive) s.t('adb_inactive'),
              if (w.personalTarget != null) '${s.t('adb_target_short')}: ${adbizAmount(w.personalTarget!)}',
            ].join(' · '), c: aSoft)),
        '<div style="flex:none;text-align:right">${tx(adbizAmount(w.total), s: 19, b: true, c: aIncome, st: 'white-space:nowrap')}'
            '${d.v113 && w.card > 0 ? '<div class="rw" style="justify-content:flex-end;gap:4px;color:$aNet">${ico(Icons.credit_card, 14)}${sum(adbizAmount(w.card), 13, aNet, b: false)}</div>' : ''}</div>',
        iconBtn(a, 'w-menu-${w.userId}', Icons.more_horiz, () {}, c: aSoft, label: w.name),
      ]),
    );
  }

  String _target(AdbizCompany c, AdbActions a) {
    final d = data, s = d.s, m = d.monthTarget;
    final on = d.v113 && !d.busy;
    return [
      glass(hi: true, p: '14.3px 12.3px 14.3px 16.3px', rowOf([
        ico(Icons.track_changes, 40, aTeal),
        '<s style="width:1px;height:50px;margin:0 14px;background:$aLine"></s>',
        grow(tx(s.t('adb_daily_target'), s: 16, c: aText) + fitted(sum(adbizAmount(c.dailyTarget), 30, aText))),
        if (d.chief) iconBtn(a, 'c-edit', Icons.edit_outlined, d.onEditCompany, c: aText, label: s.t('adb_daily_target')),
        '<s style="width:1px;height:36px;margin:0 6px;background:$aLine"></s>',
        '<button type="button" role="switch" aria-checked="${c.showTarget}" aria-label="${esc(s.t('adb_show_target'))}" class="asw${c.showTarget ? ' on' : ''}${on ? ' tap' : ''}" '
            '${on ? a.tap('c-show', () => d.onShowTarget(!c.showTarget)) : 'disabled style="opacity:.4"'}><i></i></button>',
      ])),
      if (m != null || d.chief)
        gap(10) +
            glass(p: '10px 8px 10px 16px', rowOf([
              ico(Icons.calendar_month_outlined, 28, aTeal),
              wide(12),
              grow(tx(s.t('adb_month_target'), s: 15, c: aText) +
                  (m == null ? tx(s.t('adb_month_target_none'), s: 15, c: red) : tx(adbizAmount(m), s: 22, b: true, c: aText))),
              if (d.chief) iconBtn(a, 'm-edit', Icons.edit_outlined, d.busy ? null : d.onMonthTarget, c: d.busy ? '' : aText, label: s.t('adb_month_target')),
            ])),
      '<div style="padding:6px 12px 0">${tx(!d.v113 ? s.t('adb_need_sql') : s.t(c.showTarget ? 'adb_show_target' : 'adb_hide_target_note'), s: 13, c: aSoft)}</div>',
    ].join();
  }

  String _words(AdbizCompany c, AdbActions a) {
    final d = data, s = d.s;
    String pair(String label, String? text, String none, {bool first = false}) =>
        '${first ? '' : gap(8)}${tx(s.t(label), s: 12.5, c: aSoft)}${tx(text ?? s.t(none), s: 15.5, c: text == null ? aSoft : aText, st: 'white-space:pre-line')}';
    return glass(p: '14px 8px 14px 16px', rowOf(cls: 'top', [
      '<div style="padding-top:2px">${ico(Icons.campaign_outlined, 30, aTeal)}</div>',
      wide(14),
      grow([
        tx(s.t('adb_words'), s: 17, b: true, c: aText),
        tx(s.t('adb_words_hint'), s: 12.5, c: aSoft),
        gap(10),
        if (!d.v113)
          tx(s.t('adb_need_sql'), c: aSoft)
        else ...[
          pair('adb_caption', c.targetLabel, 'adb_to_target', first: true),
          pair('adb_task_all', c.taskNote, 'adb_task_none'),
          if (c.v114) ...[
            pair('adb_result_miss_text', c.resultMissText, 'adb_result_default'),
            pair('adb_result_hit_text', c.resultHitText, 'adb_result_default'),
          ],
        ],
      ].join()),
      if (d.v113) iconBtn(a, 'words', Icons.edit_outlined, d.busy ? null : d.onWords, c: d.busy ? '' : aText, label: s.t('adb_words')),
    ]));
  }

  String _dense(String title, {String sub = '', String lead = '', required String end, String tap = ''}) =>
      '<div class="dl${sub.isEmpty ? '' : ' two2'}${tap.isEmpty ? '' : ' tap'}" $tap>${lead.isEmpty ? '' : lead + wide(16)}'
      '${grow(tx(title, s: 13, c: aText, st: 'letter-spacing:.5px;line-height:1.5') + (sub.isEmpty ? '' : tx(sub, s: 12, c: aSoft, st: 'position:relative;top:3px')))}${wide(16)}$end</div>';

  String _expenses(AdbActions a) {
    final d = data, s = d.s;
    return glass(p: '10px 4px 6px', [
      rowOf([
        ico(Icons.receipt_long_outlined, 24, aSpend),
        wide(10),
        grow(tx(s.t('adb_expenses'), s: 17, b: true, c: aText)),
        workButton('tb', a.put('x-add', d.onAddExpense), s.t('adb_add_expense'), icon: Icons.add.codePoint, on: !d.busy, style: 'color:$aTeal!important'),
      ], style: 'padding:0 12px'),
      if (d.expenses.isEmpty) '<div style="padding:12px">${tx(s.t('adb_no_expenses'), s: 15, c: aSoft)}</div>',
      for (final x in d.expenses)
        _dense(x.title,
            sub: dmy(x.spentOn),
            end: sum(money(x.amount), 15, aSpend) +
                iconBtn(a, 'x-edit-${x.id}', Icons.edit_outlined, () => d.onEditExpense(x), size: 20, c: aNet, side: 40, label: s.t('cargo_edit')) +
                iconBtn(a, 'x-del-${x.id}', Icons.delete_outline, () => d.onDeleteExpense(x), size: 20, c: aSpend, side: 40, label: s.t('adb_delete'))),
    ].join());
  }

  String _archive(AdbActions a) {
    final d = data, s = d.s, list = d.r?.byDay ?? const <(DateTime, double)>[];
    return glass(p: '10px 4px 6px', [
      rowOf([ico(Icons.inventory_2_outlined, 24, aTeal), wide(10), grow(tx(s.t('adb_archive'), s: 17, b: true, c: aText))], style: 'padding:0 12px'),
      if (list.isEmpty) '<div style="padding:12px">${tx(s.t('adb_no_days'), s: 15, c: aSoft)}</div>',
      for (final (day, v) in list)
        _dense(dmy(day),
            lead: ico(Icons.event_note_outlined, 24, aSoft),
            tap: a.tap('d-${isoDate(day)}', () => d.onDay(day)),
            end: sum(money(v), 15, aIncome) +
                iconBtn(a, 'd-del-${isoDate(day)}', Icons.delete_outline, d.busy ? null : () => d.onDeleteDay(day),
                    size: 20, c: d.busy ? '' : aSpend, side: 40, label: s.t('adb_delete_day'))),
    ].join());
  }
}

// ---- the work notebook -----------------------------------------------------------------------

class BrowserAdbizNotebook extends StatefulWidget {
  final AdbNotebookData data;

  /// Null = no open day.
  final AdbDayParts? day;
  const BrowserAdbizNotebook({super.key, required this.data, required this.day});

  @override
  State<BrowserAdbizNotebook> createState() => _BrowserAdbizNotebookState();
}

class _BrowserAdbizNotebookState extends State<BrowserAdbizNotebook> {
  /// The living bar goes from the share it last had to the new one.
  String? _barDay;
  double _from = 0, _to = 0;

  void _bar(AdbDayView v) {
    if (_barDay != v.day.id) {
      _barDay = v.day.id;
      _from = 0;
      _to = v.p.bar;
    } else if (v.p.bar != _to) {
      _from = _to;
      _to = v.p.bar;
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data, s = d.s, parts = widget.day;
    final a = AdbActions();
    final v = parts?.view;
    if (v != null) _bar(v);
    String iconLabel(IconData i, String label, double size) => '${ico(i, 18)}<span style="font-size:calc(${size}px*var(--ts))">${esc(label)}</span>';
    final blocks = [
      if (parts == null || v == null)
        PageBlock(
            'open',
            cardBox(p: '20px', '<div style="text-align:center">${ico(Icons.wb_sunny_outlined, 44, accent)}${gap(10)}'
                '${tx(s.t(d.manager ? 'adb_not_opened_worker' : 'adb_open_hint'), s: 15)}${gap(14)}'
                '<button type="button" class="bt fbn wi full${d.busy ? '' : ' tap'}" style="height:52px" ${d.busy ? 'disabled' : a.tap('day-open', d.open)}>'
                '${d.busy ? '<i class="spn"></i>' : ico(Icons.play_arrow_rounded, 18)}<span style="font-size:calc(16px*var(--ts))">${esc(s.t('adb_open_day'))}</span></button></div>'))
      else ...[
        PageBlock('head', _head(v)),
        ..._numbers(v),
        if (v.showTarget && v.month != null) PageBlock('month', cls: 'm10', _month(v, v.month!)),
        if (v.tasks.isNotEmpty)
          PageBlock(
              'task',
              cls: 'm10',
              cardBox(rowOf(cls: 'top', [
                ico(Icons.assignment_outlined, 26, accent),
                wide(12),
                grow(tx(s.t('adb_task'), s: 16, b: true) + [for (final t in v.tasks) gap(4) + tx(t, s: 15, st: 'white-space:pre-line')].join()),
              ]))),
        if (v.canAdd) ..._form(v, a),
        PageBlock('jobs', cls: 'm10', _jobs(v, a)),
        ..._spent(v, a),
        if (parts.kassa case final k?) PageBlock('kassa', cls: 'm10', myKassaCard(s, k)),
        if (parts.account case final acc?) PageBlock('acc', cls: 'm10', myAccountCard(s, acc, a)),
        ...debtBlocks(s, parts.debts, a, cls: 'm10'),
        PageBlock('acts', cls: 'm12', _acts(v, a)),
      ],
      if (d.manager)
        PageBlock(
            'other',
            cls: 'm10',
            '<button type="button" class="bt ob wi${d.busy ? '' : ' tap'}" ${d.busy ? 'disabled' : a.tap('day-other', d.otherDate)}>${iconLabel(Icons.event_outlined, s.t('adb_open_other_date'), 15)}</button>'),
      if (d.history.isNotEmpty) PageBlock('h-title', cls: 'm18', tx(s.t('adb_history'), s: 17, b: true) + gap(8)),
      for (final h in d.history) PageBlock('h-${h.id}', _past(h, a)),
    ];
    return _page(
      context,
      a,
      top: 12,
      bottom: 32,
      vars: {
        for (final (i, c) in AdbizNeonBarPainter.heat.indexed) '--h$i': cssColor(c),
        '--cor': cssColor(AppColors.adbNeonCore, 0.9),
        '--trk': cssColor(AppColors.adbTrack),
        '--stc': cssColor(AppColors.adbStar),
        '--stg': cssColor(AppColors.adbStar, 0.75),
      },
      fields: parts == null || v == null
          ? const {}
          : {
              if (v.canAdd) ...{
                'job-title': PageField(v.title, next: 'job-amount'),
                'job-amount': PageField(v.amount, onSubmit: v.add),
                'exp-title': PageField(v.xTitle, next: 'exp-amount'),
                'exp-amount': PageField(v.xAmount, onSubmit: v.addExpense),
              },
              ..._debtFields(parts.debts),
            },
      focus: v?.focus,
      off: {if (v?.xBusy == true) 'exp-add', if (parts?.debts.busy == true) 'debt-add'},
      blocks,
    );
  }

  AppStrings get s => widget.data.s;

  String _head(AdbDayView v) {
    final c = v.open ? green : soft;
    return cardBox(rowOf([
      ico(Icons.calendar_month_outlined, 30, accent),
      wide(12),
      grow(tx(s.t(v.isToday ? 'adb_today' : 'adb_work_day'), s: 17, b: true) + tx(dmy(v.day.workDate), c: soft)),
      '<div class="rw" style="flex:none;gap:6px;padding:6px 12px;border-radius:20px;color:$c;background:${cssColor(v.open ? AppColors.online : AppColors.textSoft, 0.14)}">'
          '${ico(Icons.circle, 9)}${tx(s.t(v.open ? 'adb_day_open' : 'adb_day_closed'), s: 13, tag: 'span', cls: 'nw')}</div>',
    ]));
  }

  /// DayMoneyCard: the bar has a piece of its own, so nothing else restarts it.
  List<PageBlock> _numbers(AdbDayView v) {
    final p = v.p, done = p.reached;
    String col(IconData icon, String label, String value, String c, {bool plain = false}) => grow(
        '<div style="line-height:0">${ico(icon, 32, c)}</div>${gap(8)}${tx(label, c: plain ? soft : c, n: 1)}${gap(4)}<div class="ft ctr" data-fit=""><span>${sum(value, 24, c)}</span></div>',
        style: 'text-align:center');
    const sep = '<s style="width:1px;height:80px;background:var(--ln)"></s>';
    if (!v.showTarget) {
      return [
        PageBlock(
            'nums',
            cls: 'm10',
            cardBox(p: '18px 14px', rowOf([
              col(Icons.trending_up, s.t('adb_income_day'), adbizAmount(p.collected), green),
              sep,
              col(Icons.payments_outlined, s.t('adb_spent'), adbizAmount(p.spent), red),
            ]))),
      ];
    }
    final left = adbizAmount(p.remaining), c = done ? green : red;
    String line(double h) => '<div style="height:${h}px;display:flex;align-items:center"><i class="hr" style="flex:1"></i></div>';
    String share(double v) => '${(v.clamp(0.0, 1.0) * 100).toStringAsFixed(2)}%';
    return [
      PageBlock(
          'nums',
          cls: 'm10',
          piece(first: true, p: '18px 14px 0', [
            rowOf([
              col(Icons.track_changes, s.t('adb_target_short'), adbizAmount(p.target), 'var(--tx)', plain: true),
              sep,
              col(Icons.savings_outlined, s.t('adb_minus'), left, c),
            ]),
            line(28),
            tx('${adbizNum(p.net < 0 ? 0 : p.net)}/${adbizNum(p.target)}', s: 15, st: 'text-align:right'),
            gap(8),
          ].join())),
      PageBlock(
          'bar',
          piece('<div class="bar${done ? ' lit' : ''}" style="--v0:${share(_from)};--v:${share(_to)};--tip:${cssColor(AdbizNeonBarPainter.heatAt(_to.clamp(0.0, 1.0)), 0.85)}">'
              '<div class="bcp" style="background:var(--trk);box-shadow:0 0 0 .8px ${cssColor(AppColors.adbNeon, 0.6)},inset 0 0 0 .8px ${cssColor(AppColors.adbNeon, 0.6)}"></div>'
              '${_to <= 0 ? '' : '<div class="bwy"><div class="bgl"><i class="bfl"></i></div><i class="bfl"></i><div class="btp"><i class="hal"></i><i class="ray"></i></div></div>'}'
              '<div class="str">${ico(Icons.auto_awesome, 22, cssColor(AppColors.adbStarIcon))}</div></div>')),
      PageBlock(
          'left',
          piece(last: true, p: '0 14px 18px', [
            line(30),
            tx(v.company?.targetLabel ?? s.t('adb_to_target'), s: 17, b: true, st: 'text-align:center'),
            gap(4),
            '<div class="ft ctr" data-fit=""><span style="font-weight:700;font-size:calc(46px*var(--ts));line-height:1.1;color:$c">${esc(left)}</span></div>',
            if (done) gap(6) + tx(s.t('adb_target_reached'), c: green, st: 'text-align:center'),
          ].join())),
    ];
  }

  /// "Bu ay"; the worker does not see the monthly target nor the collected sum.
  String _month(AdbDayView v, AdbizMonth m) {
    final gapSum = ((m.gap - v.debt) * 100).roundToDouble() / 100;
    final ok = m.target != null && gapSum >= 0;
    final c = ok ? green : red;
    String row(String key, double x, String vc) => rowOf([grow(tx(s.t(key), s: 14.5, c: soft)), sum(adbizAmount(x), 16, vc)], cls: 'm6');
    return '<div style="border-radius:16px;padding:12px 14px 14px;background:var(--card);border:1px solid ${cssColor(ok ? AppColors.online : AppColors.danger, 0.6)}">${[
      rowOf([
        ico(Icons.calendar_month_outlined, 22, c),
        wide(8),
        grow(tx('${s.t('adb_month_this')} · ${adbizMonthTitle(m.month, widget.data.lang)}', s: 16, b: true)),
        tx(s.t('adb_month_days', {'n': '${m.days}'}), s: 14.5, c: soft, tag: 'span', cls: 'nw'),
      ]),
      if (!v.masked) ...[row('adb_month_target', m.target ?? 0, 'var(--tx)'), row('adb_month_collected', m.collected, green)],
      '<div class="m10" style="height:10px;border-radius:6px;overflow:hidden;background:var(--ln)"><div style="height:10px;background:$c;width:${(m.share * 100).toStringAsFixed(2)}%"></div></div>',
      gap(10),
      if (ok)
        tx(s.t('adb_month_reached', {'over': adbizSigned(gapSum)}), s: 16, b: true, c: c, st: 'text-align:center')
      else
        rowOf([
          grow(tx(s.t('adb_month_gap'), s: 14.5)),
          '<div style="flex:none;text-align:right">${tx('${adbizSigned(gapSum)} AZN', s: 16, b: true, c: c)}'
              '${v.debt > 0 ? tx(s.t('adb_debt_in_minus', {'amount': adbizAmount(v.debt)}), s: 12, c: soft) : ''}</div>',
        ]),
    ].join()}</div>';
  }

  List<PageBlock> _form(AdbDayView v, AdbActions a) => [
        PageBlock(
            'job-in',
            cls: 'm10',
            piece(first: true, p: '14px 14px 0', [
              rowOf([ico(Icons.add_circle_outline, 24, accent), wide(10), grow(tx(s.t('adb_new_job'), s: 16, b: true))]),
              gap(12),
              rowOf([
                grow(field('job-title', s.t('adb_job_name'), icon: Icons.work_outline, max: 120, enter: 'next'), style: 'flex-grow:3'),
                wide(10),
                grow(field('job-amount', s.t('adb_amount'), icon: Icons.payments_outlined, mode: 'decimal'), style: 'flex-grow:2'),
              ]),
            ].join())),
        PageBlock(
            'job-end',
            piece(last: true, p: '0 14px 14px', [
              if (v.v113) '<div class="rw m6" style="justify-content:flex-end">${_tick(a, 'job-card', v.ticked, v.busy ? null : v.tick)}</div>',
              if (v.error != null) gap(6) + tx(v.error, c: red),
              gap(12),
              '<button type="button" class="bt fbn wi full${v.busy ? '' : ' tap'}" style="height:50px" ${v.busy ? 'disabled' : a.tap('job-add', v.add)}>'
                  '${v.busy ? '<i class="spn"></i>' : ico(Icons.add_circle_outline, 18)}<span style="font-size:calc(16px*var(--ts))">${esc(s.t(v.busy ? 'adb_saving' : 'adb_add_job'))}</span></button>',
            ].join())),
      ];

  /// AdbizCardTick.
  String _tick(AdbActions a, String key, bool on, ValueChanged<bool>? change, {bool small = false}) {
    final c = on ? blue : soft;
    final free = change != null;
    final body = '<u>${on ? '<svg width="18" height="18" viewBox="0 0 18 18"><rect width="18" height="18" rx="2" fill="${free ? blue : 'var(--tx38)'}"/><path d="M3.6 9.2 7.2 12.8 14.4 5.4" fill="none" stroke="${free ? '#fff' : 'var(--card)'}" stroke-width="2"/></svg>' : '<i${free ? '' : ' style="box-shadow:inset 0 0 0 2px var(--tx38)"'}></i>'}</u>'
        '${wide(4)}<span class="rw"${free || on ? '' : ' style="opacity:.5"'}>${ico(Icons.credit_card, small ? 15 : 18)}${wide(3)}<span style="font-size:calc(${small ? 12.5 : 14}px*var(--ts));line-height:var(--lh)">${esc(s.t('adb_card'))}</span></span>';
    return '<button type="button" role="checkbox" aria-checked="$on" class="ck2${small ? ' cmp2' : ''}${free ? ' tap' : ''}" style="color:$c!important" ${free ? a.tap(key, () => change(!on)) : 'disabled'}>$body</button>';
  }

  /// One job / one rasxod.
  String _row(int n, String title, DateTime? at, String amount, {String c = '', String? fix, String end = '', String buttons = ''}) => rowOf([
        '<span class="sq" style="width:30px;height:30px;border-radius:8px;background:${cssColor(AppColors.line, AppColors.line.a * 0.6)}">${tx('$n', b: true, tag: 'span')}</span>',
        wide(12),
        grow([
          tx(title, s: 15.5),
          if (hhmm(at) case final time when time.isNotEmpty) tx(time, s: 11.5, c: soft),
          if (fix != null) tx(fix, s: 11.5, c: accent),
        ].join()),
        '<div style="flex:none;display:flex;flex-direction:column;align-items:flex-end">${sum(amount, 15.5, c)}$end</div>',
        buttons,
      ], style: 'margin-bottom:6px;padding:6px 8px;border-radius:10px;border:1px solid var(--ln)');

  String _jobs(AdbDayView v, AdbActions a) {
    final list = v.entries;
    String job(int i) {
      final e = list[i];
      return _row(
        i + 1,
        e.title,
        e.createdAt,
        money(e.amount),
        fix: e.isFixed
            ? s.t('adb_fixed', {'from': money(e.fixedFrom!), 'to': money(e.amount)}) + (e.fixNote == null ? '' : ' · ${e.fixNote}')
            : null,
        end: v.v113 ? _tick(a, 'card-${e.id}', e.paidCard, v.manager || v.open ? (x) => v.setCard(e, x) : null, small: true) : '',
        buttons: [
          if (v.canFix || v.canWorkerFix)
            iconBtn(a, 'job-edit-${e.id}', Icons.edit_outlined, () => v.canFix ? v.edit(e) : v.workerFix(e), size: 20, c: blue, side: 40, label: s.t('cargo_edit')),
          if (v.canFix) iconBtn(a, 'job-del-${e.id}', Icons.delete_outline, () => v.delete(e), size: 20, c: red, side: 40, label: s.t('adb_delete')),
        ].join(),
      );
    }

    return cardBox(p: '12px', [
      '<div class="wp" style="gap:6px 8px;justify-content:space-between"><div class="rw">${ico(Icons.format_list_bulleted, 24, accent)}${wide(10)}'
          '${tx('${s.t('adb_jobs_today')} (${list.length})', s: 16, b: true)}</div>'
          '${v.canFix ? '' : '<div class="rw" style="gap:6px;padding:5px 10px;border-radius:20px;border:1px solid var(--ln)">${ico(Icons.lock_outline, 15, accent)}${tx(s.t(v.canWorkerFix ? 'adb_fix_worker_today' : 'adb_fix_admin_only'), s: 12, c: soft)}</div>'}</div>',
      gap(10),
      if (list.isEmpty) '<div style="padding:8px">${tx(s.t('adb_no_jobs'), c: soft)}</div>',
      for (var i = list.length - 1; i >= 0; i--) job(i),
      gap(6),
      _total(Icons.functions, s.t('adb_total_income'), money(v.p.collected), green, AppColors.online),
      if (v.v113 && v.card > 0)
        rowOf([ico(Icons.credit_card, 18, blue), wide(8), grow(tx(s.t('adb_card_total'), c: soft)), sum(money(v.card), 14, blue)], style: 'padding:8px 12px 0'),
    ].join());
  }

  String _total(IconData? icon, String label, String value, String c, Color ground, {String end = '', String tap = ''}) =>
      '<div class="rw${tap.isEmpty ? '' : ' tap'}" $tap style="padding:12px;border-radius:10px;background:${cssColor(ground, 0.13)}">'
      '${icon == null ? '' : ico(icon, 24, c) + wide(10)}${grow(tx(label, s: 15.5, b: true))}${sum(value, 17, c)}${end.isEmpty ? '' : wide(6) + end}</div>';

  List<PageBlock> _spent(AdbDayView v, AdbActions a) => [
        PageBlock(
            'exp-in',
            cls: 'm10',
            piece(first: true, p: '12px 12px 0', [
              rowOf([
                ico(Icons.savings_outlined, 28, red),
                wide(8),
                grow(tx(s.t('adb_spent'), s: 16, b: true) + tx(s.t('adb_add_day_expense'), s: 12.5, c: soft)),
              ]),
              if (v.canAdd)
                rowOf(cls: 'm10', [
                  grow(field('exp-title', s.t('adb_expense_name'), dense: true, max: 120, enter: 'next'), style: 'flex-grow:3'),
                  wide(8),
                  grow(field('exp-amount', s.t('adb_amount'), dense: true, mode: 'decimal'), style: 'flex-grow:2'),
                  wide(8),
                  plusBtn(a, 'exp-add', v.addExpense, s.t('adb_add_day_expense')),
                ]),
            ].join())),
        PageBlock(
            'exp-end',
            piece(last: true, p: '0 12px 12px', [
              if (v.xError != null) gap(6) + tx(v.xError, c: red),
              gap(10),
              _total(null, s.t('adb_day_expenses_total'), money(v.p.spent), red, AppColors.danger,
                  end: ico(v.xShown ? Icons.expand_less : Icons.chevron_right, 24, soft), tap: a.tap('exp-show', v.showExpenses)),
              if (v.xShown)
                for (final (i, x) in v.expenses.indexed)
                  _row(i + 1, x.title, x.createdAt, money(x.amount), c: red, buttons: !v.canFix ? '' : [
                    iconBtn(a, 'exp-edit-${x.id}', Icons.edit_outlined, () => v.editExpense(x), size: 20, c: blue, side: 40, label: s.t('cargo_edit')),
                    iconBtn(a, 'exp-del-${x.id}', Icons.delete_outline, () => v.deleteExpense(x), size: 20, c: red, side: 40, label: s.t('adb_delete')),
                  ].join()),
            ].join())),
      ];

  String _acts(AdbDayView v, AdbActions a) {
    String wideBtn(String key, String kind, IconData icon, String label, VoidCallback f, double h, {double size = 15, String style = ''}) =>
        '<button type="button" class="bt $kind wi full${v.busy ? '' : ' tap'}" style="height:${h}px;${v.busy ? '' : style}" ${v.busy ? 'disabled' : a.tap(key, f)}>'
        '${ico(icon, 18)}<span style="font-size:calc(${size}px*var(--ts))">${esc(label)}</span></button>';
    final p = v.p;
    String banner() {
      final (ok, title, body) = adbizDayResult(s, p, company: v.company);
      final c = ok ? AppColors.online : AppColors.danger, cc = ok ? green : red;
      return '<div class="rw" style="margin-bottom:10px;padding:14px;border-radius:14px;background:${cssColor(c, 0.12)};border:1px solid ${cssColor(c, 0.5)}">'
          '${ico(ok ? Icons.celebration_outlined : Icons.flag_outlined, 30, cc)}${wide(12)}${grow([
        tx(title, s: 16, b: true, c: cc),
        gap(2),
        tx(body, st: 'white-space:pre-line'),
        gap(8),
        rowOf([
          grow(tx(s.t(ok ? 'adb_day_plus' : 'adb_day_minus', {'date': dmy(v.day.workDate)}), s: 15)),
          wide(8),
          sum('${adbizSigned(adbizOwnDayGap(p))} AZN', 16, cc),
        ]),
      ].join())}</div>';
    }

    return [
      if (!v.open && v.showTarget && p.target > 0) banner(),
      if (v.day.isOpen && v.canAdd)
        wideBtn('day-close', 'ob', Icons.check, s.t('adb_close_day'), v.close, 54, size: 17) + gap(6) + tx(s.t('adb_auto_close_note'), s: 12.5, c: soft, st: 'text-align:center'),
      if (v.workerReopen || (!v.open && v.manager)) wideBtn('day-reopen', 'ob', Icons.lock_open, s.t('adb_reopen'), v.reopen, 50),
      if (v.manager) gap(10) + wideBtn('day-delete', 'tb', Icons.delete_outline, s.t('adb_delete_day'), v.deleteDay, 48, size: 14, style: 'color:$red!important'),
      if (!v.open && !v.manager && !v.workerReopen)
        tx(s.t(v.day.closedAutomatically(widget.data.today) ? 'adb_closed_auto' : 'adb_closed_note'), c: soft, st: 'text-align:center'),
    ].join();
  }

  String _past(AdbizDay h, AdbActions a) {
    final open = h.openOn(widget.data.today);
    return '<div class="tap" ${a.tap('h-${h.id}', () => widget.data.pick(h.id))} style="margin-bottom:6px;$_tileCard">'
        '${_tile(ico(open ? Icons.lock_open : Icons.lock_outline, 24, open ? green : soft), dmy(h.workDate), '${s.t(open ? 'adb_day_open' : 'adb_day_closed')} · ${s.t('adb_target')}: ${money(h.target)}')}</div>';
  }
}
