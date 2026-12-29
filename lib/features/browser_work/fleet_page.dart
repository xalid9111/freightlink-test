import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/localization/app_strings.dart';
import '../../core/router/safe_navigation.dart';
import '../../core/theme/app_theme.dart';
import '../cargo/presentation/browser_loads/browser_loads_html.dart';
import '../cargo/presentation/browser_loads/browser_parts.dart' show cssColor;
import '../fleet/domain/fleet.dart';
import '../fleet/presentation/fleet_forms.dart';
import '../fleet/presentation/fleet_providers.dart';
import '../fleet/presentation/fleet_screen.dart' show FleetFilter, fleetFilterKey, fleetJobLine, fleetMonth;
import '../fleet/presentation/fleet_truck_screen.dart' show decideFleetExpense, fleetJobAction, fleetJobMenu, fleetJobStatus, removeOwnFleetExpense, unlinkFleetDriver;
import 'work_data.dart';
import 'work_html.dart';
import 'work_view.dart';

const _soft = 'var(--soft)', _accent = 'var(--ac)', _green = 'var(--on)', _red = 'var(--dg)';

String _waitingPill(AppStrings s) =>
    '<span class="wtp">${iconHtml(Icons.hourglass_top.codePoint, 14)}${tx(s.t('fl_driver_waiting'), s: 12.5, n: 1, tag: 'span')}</span>';

/// "Maşınlarım" with the browser's own scrolling (owner, 28.12.2026 — the
/// admins' trial). The header and Xəritə | Maşınlarım stay the classic ones.
class BrowserFleet extends StatelessWidget {
  final FleetPageData data;
  const BrowserFleet({super.key, required this.data});

  AppStrings get s => data.s;

  String _pill(String text, {int? icon, String? dot}) => '<span class="pl">${icon != null ? iconHtml(icon, 18) : '<i class="dt0" style="width:9px;height:9px;background:$dot"></i>'}'
      '<span>${esc(text)}</span></span>';

  String _totals() {
    final income = fleetIncome(data.ownJobs), spent = fleetSpent(data.ownExpenses), profit = fleetProfit(data.ownJobs, data.ownExpenses);
    final currencies = [
      for (final c in kFleetCurrencies)
        if (income.containsKey(c) || spent.containsKey(c)) c
    ];
    String tile(String label, double v, String cur, String color, {bool b = false, bool glow = false}) => '<div${glow ? ' class="glow"' : ''}>'
        '${tx(label, s: 12.5, c: _soft, n: 1)}${gap(4)}${fitted(tx('${fleetAmount(v)} $cur', s: 16, b: b, c: color, tag: 'span'))}</div>';
    return cardBox(
      [
        tx(s.t('fl_totals'), s: 17, b: true),
        gap(10),
        if (currencies.isEmpty) tx(s.t('fl_totals_empty'), c: _soft),
        for (final c in currencies)
          '<div class="t3${c == currencies.first ? '' : ' m10'}">'
              '${tile(s.t('fl_income'), income[c] ?? 0, c, 'var(--tx)', glow: true)}'
              '${tile(s.t('fl_expenses'), -(spent[c] ?? 0), c, 'var(--af)')}'
              '${tile(s.t('fl_profit_short'), profit[c] ?? 0, c, (profit[c] ?? 0) < 0 ? _red : _green, b: true, glow: true)}</div>',
      ].join(),
      r: 18,
      cls: 'glow',
      p: '14px',
    );
  }

  String _tabs() {
    String half(int icon, String key, bool on, String v) =>
        '<button type="button" class="tap${on ? ' on' : ''}" ${tapAttr('plan', v)}>${iconHtml(icon, 20)}<span class="l1">${esc(s.t(key))}</span></button>';
    return '<div class="sg">${half(Icons.local_shipping_outlined.codePoint, 'fl_tab_trucks', !data.plan, '')}'
        '${half(Icons.calendar_month_outlined.codePoint, 'fl_tab_plan', data.plan, '1')}</div>';
  }

  String _truck(FleetTruck t, {bool driver = false}) {
    final d = data.data;
    final busy = fleetTruckBusy(t.id, d.jobs, data.now);
    final job = fleetCurrentJob(t.id, d.jobs, data.now);
    final pending = driver ? 0 : d.expensesOf(t.id).where((e) => e.pending).length;
    final c = busy ? AppColors.accent : AppColors.online;
    final status = '<span class="st" style="color:${cssColor(c)};background:${cssColor(c, 0.14)};border-color:${cssColor(c, 0.6)}">'
        '<i class="dt0" style="width:7px;height:7px;background:currentColor"></i>${tx(s.t(busy ? 'fl_busy' : 'fl_free'), s: 12.5, tag: 'span')}</span>';
    return cardBox(
      [
        rowOf(cls: 'top', [
          signSquare(Icons.local_shipping.codePoint, 74, 16, 40, 'var(--ac10)'),
          '<s style="width:12px"></s>',
          grow([
            '<div class="rw top"><div class="nm">${tx(t.name, s: 18, b: true, n: 2)}</div>${fitted(status)}</div>',
            if ((t.plate ?? '').isNotEmpty) '${gap(6)}<span class="plt">${esc(t.plate)}</span>',
            if ((t.driverName ?? '').isNotEmpty || t.driverId != null)
              rowOf(cls: 'm6', style: 'color:$_soft;gap:5px', [iconHtml(Icons.person_outline.codePoint, 18), tx(t.driverName ?? s.t('fl_driver_linked'), n: 1)]),
            if (!driver && t.driverWaiting) gap(6) + _waitingPill(s),
          ].join()),
        ]),
        if (pending > 0)
          rowOf(cls: 'm8', style: 'color:$_accent;gap:6px', [
            iconHtml(Icons.hourglass_top.codePoint, 16),
            grow(tx(s.t('fl_pending_n', {'n': '$pending'}), n: 2)),
          ]),
        '<div class="hr" style="margin:8.5px 0"></div>',
        if (busy && job != null)
          rowOf([
            iconHtml(Icons.route_outlined.codePoint, 20),
            '<s style="width:8px"></s>',
            grow(tx([fleetTime(job.startAt), if (job.route.isNotEmpty) job.route].join(' • '), s: 15, n: 1)),
            iconHtml(Icons.chevron_right.codePoint, 24, color: _soft),
          ])
        else if (!driver)
          '<div class="wp" style="justify-content:flex-end">'
              '${workButton('tb', 'ad', s.t('fl_empty_ad'), icon: Icons.campaign_outlined.codePoint)}'
              '${workButton('ob', 'job-add', s.t('fl_add_job'), value: t.id, icon: Icons.work_outline.codePoint, style: 'color:$_accent;box-shadow:inset 0 0 0 1px $_accent')}</div>'
        else
          tx(s.t('fl_free_now'), c: _soft),
      ].join(),
      r: 20,
      p: '11px 11px 9px',
      action: 'open',
      value: t.id,
    );
  }

  String _job(FleetJob j) {
    final t = data.data.truck(j.truckId);
    return cardBox(
      rowOf([
        signSquare(Icons.local_shipping_outlined.codePoint, 46, 12, 24, 'var(--ac14)'),
        '<s style="width:12px"></s>',
        grow(tx(fleetJobLine(s, j, data.lang), s: 15.5, n: 1) +
            (t == null ? '' : tx([t.name, if ((t.plate ?? '').isNotEmpty) t.plate!].join(' · '), s: 13, c: _soft, n: 1))),
        iconHtml(Icons.chevron_right.codePoint, 24, color: _soft),
      ]),
      p: '11px',
      action: t == null ? null : 'open',
      value: j.truckId,
    );
  }

  String _empty(String key) => cardBox(
        '${iconHtml(Icons.local_shipping_outlined.codePoint, 40, color: _soft)}${gap(8)}${tx(s.t(key), c: _soft)}',
        r: 18,
        p: '18px',
        style: 'text-align:center;line-height:0',
      );

  List<PageBlock> _plan() {
    final list = data.upcoming;
    if (list.isEmpty) return [PageBlock('empty', cls: 'm12', _empty('fl_plan_empty'))];
    final out = <PageBlock>[];
    DateTime? day;
    for (final j in list) {
      final d = DateTime(j.startAt.year, j.startAt.month, j.startAt.day);
      if (day != d) {
        out.add(PageBlock('d$d', '${gap((out.isEmpty ? 12 : 10) + 6)}${tx(fleetDayLabel(s, d, data.lang), s: 16, b: true)}${gap(8)}'));
        day = d;
      } else {
        out.add(PageBlock('g${j.id}', gap(10)));
      }
      out.add(PageBlock('j${j.id}', _job(j)));
    }
    return out..add(PageBlock('end', gap(10)));
  }

  @override
  Widget build(BuildContext context) => WorkPageView(
        key: const ValueKey('browser-fleet'),
        top: 6,
        side: 14,
        bottom: 120,
        onRefresh: data.onRefresh,
        onTap: (action, v) async {
          switch (action) {
            case 'open':
              context.pushOnce('/fleet/t/$v');
            case 'ad':
              context.pushOnce('/trucks/new');
            case 'job-add':
              showFleetJobForm(context, truckId: v);
            case 'add':
              data.onAdd();
            case 'join':
              data.onJoin();
            case 'plan':
              data.onPlan(v.isNotEmpty);
            case 'filter':
              final f = await workMenu(
                context,
                [for (final f in FleetFilter.values) PopupMenuItem(value: f, child: Text(s.t(fleetFilterKey(f))))],
                initialValue: data.filter,
              );
              if (f != null) data.onFilter(f);
          }
        },
        blocks: [
          PageBlock(
              'count',
              '<div class="wp">'
                  '${_pill(s.t('fl_n_trucks', {'n': '${data.owned.length}'}), icon: Icons.local_shipping_outlined.codePoint)}'
                  '${_pill(s.t('fl_n_free', {'n': '${data.owned.length - data.busy}'}), dot: _green)}'
                  '${_pill(s.t('fl_n_busy', {'n': '${data.busy}'}), dot: _accent)}'
                  '${workButton('fb', 'add', s.t('fl_add_truck'), icon: Icons.add.codePoint, size: 20)}</div>'),
          if (data.owned.isNotEmpty) PageBlock('totals', cls: 'm12', _totals()),
          PageBlock('tabs', cls: 'm12', _tabs()),
          if (data.plan)
            ..._plan()
          else ...[
            PageBlock(
                'date',
                cls: 'm12',
                rowOf([
                  iconHtml(Icons.calendar_today_outlined.codePoint, 20),
                  '<s style="width:8px"></s>',
                  grow(tx('${s.t('fl_today')} • ${data.now.day} ${fleetMonth(data.now.month, data.lang)}', s: 16)),
                  '<button type="button" class="flt tap" ${tapAttr('filter')}>${iconHtml(Icons.filter_alt_outlined.codePoint, 18)}<s style="width:6px"></s>'
                      '${tx(s.t(fleetFilterKey(data.filter)), tag: 'span')}${iconHtml(Icons.expand_more.codePoint, 20)}</button>',
                ])),
            if (data.owned.isEmpty)
              PageBlock('empty', cls: 'm10', _empty('fl_empty'))
            else ...[
              for (final (i, t) in data.shown.indexed) PageBlock('t${t.id}', cls: i == 0 ? 'm10' : 'm12', _truck(t)),
              PageBlock('tend', gap(data.shown.isEmpty ? 10 : 12)),
            ],
            if (data.driven.isNotEmpty) ...[
              PageBlock('dh', '${gap(8)}${tx(s.t('fl_my_driving'), s: 18, b: true)}'),
              for (final (i, t) in data.driven.indexed) PageBlock('v${t.id}', cls: i == 0 ? 'm10' : 'm12', _truck(t, driver: true)),
              PageBlock('dend', gap(12)),
            ],
            if (data.upcoming.isNotEmpty) ...[
              PageBlock('uh', '${gap(10)}${tx(s.t('fl_upcoming'), s: 22, b: true)}'),
              for (final j in data.upcoming.take(5)) PageBlock('j${j.id}', cls: 'm10', _job(j)),
              PageBlock('uend', gap(10)),
            ],
          ],
          PageBlock('join', cls: 'm18', workButton('ob', 'join', s.t('fl_join'), icon: Icons.vpn_key_outlined.codePoint, cls: 'full')),
        ],
      );
}

/// One truck's page the same way; its top line and menu stay the classic ones.
class BrowserFleetTruck extends ConsumerWidget {
  final AppStrings s;
  final String lang;
  final FleetTruck truck;
  final List<FleetJob> jobs;
  final List<FleetExpense> expenses;
  final bool owner;
  final String? me;
  const BrowserFleetTruck({
    super.key,
    required this.s,
    required this.lang,
    required this.truck,
    required this.jobs,
    required this.expenses,
    required this.owner,
    required this.me,
  });

  String _profit() {
    final p = fleetProfit(jobs, expenses), spent = fleetSpent(expenses), waiting = fleetWaiting(expenses);
    final negative = p.values.any((v) => v < 0);
    final c = negative ? AppColors.accent : AppColors.online;
    String sum(double v, String cur, String color, String side) => fitted(tx('${fleetAmount(v)} $cur', s: 26, b: true, c: color, tag: 'span'), side: side);
    // The classic card's height counts the amounts as if they wrapped.
    String ghost(Iterable<String> amounts, String below) =>
        '<div class="gh" aria-hidden="true">${[for (final a in amounts) tx(a, s: 26, b: true)].join()}$below</div>';
    String waits() => [for (final e in waiting.entries) tx(s.t('fl_spent_waiting', {'amount': '${fleetAmount(e.value)} ${e.key}'}), s: 12, c: _soft)].join();
    return '<div class="rw top" style="align-items:stretch;padding:12px 16px 14px;border-radius:18px;background:${cssColor(c, 0.10)};border:1px solid ${cssColor(c, 0.7)}">'
        '${grow([
      tx(s.t(negative ? 'fl_profit_negative' : 'fl_profit'), s: 18),
      gap(6),
      if (p.isEmpty) tx('0', s: 26, b: true, c: _soft),
      '<div class="gs"><div>${[for (final e in p.entries) sum(e.value, e.key, e.value < 0 ? _accent : _green, 'left')].join()}</div>${ghost([for (final e in p.entries) '${fleetAmount(e.value)} ${e.key}'], '')}</div>',
    ].join())}'
        '<s style="width:1px;margin:0 11.5px;background:${cssColor(c, 0.35)}"></s>'
        '${grow(style: 'text-align:right', [
      tx(s.t('fl_spent'), s: 18),
      gap(6),
      if (spent.isEmpty) tx('0', s: 26, b: true, c: _red),
      '<div class="gs"><div>${[for (final e in spent.entries) sum(e.value, e.key, _red, 'right')].join()}${waits()}</div>${ghost([for (final e in spent.entries) '${fleetAmount(e.value)} ${e.key}'], waits())}</div>',
    ].join())}</div>';
  }

  String _agreed() {
    final income = fleetIncome(jobs);
    return cardBox(
      rowOf([
        '<div class="half">${tx(s.t('fl_agreed'), s: 16)}</div>',
        tx(income.isEmpty ? '—' : [for (final e in income.entries) '${fleetAmount(e.value)} ${e.key}'].join(' · '), s: 16, b: true, st: 'text-align:right;'),
      ]),
      p: '12px 16px',
    );
  }

  String _head(String title, [String? button]) =>
      rowOf([if (button == null) grow(tx(title, s: 20, b: true, n: 1)) else '<div class="half">${tx(title, s: 20, b: true, n: 1)}</div>${fitted(button, side: 'left')}']);

  String _job(FleetJob j) {
    final (key, color) = fleetJobStatus(j);
    final about = '${tx('${fleetDayLabel(s, j.startAt, lang)} • ${fleetTime(j.startAt)}', s: 13, c: _soft)}${gap(2)}'
        '${tx(j.route.isEmpty ? '—' : j.route, s: 16, n: 2)}${gap(2)}${tx(s.t(key), s: 12.5, c: cssColor(color))}';
    final price = owner && j.price != null;
    return cardBox(
      rowOf([
        price ? '<div class="hfj">$about</div>${fitted(tx('${fleetAmount(j.price!)} ${j.currency}', s: 15, b: true, tag: 'span'), cls: 'hfp')}' : grow(about),
        owner ? dotsHtml(Icons.adaptive.more.codePoint, 'job-menu', j.id) : '<s style="width:10px"></s>',
      ]),
      p: '10px 4px 10px 14px',
    );
  }

  String _expense(FleetExpense e) {
    final rejected = e.status == 'rejected';
    final color = rejected ? _soft : '';
    final canOpen = owner || (e.createdBy == me && e.pending);
    return cardBox(
      [
        rowOf([
          grow(tx(e.name, s: 16, c: color, n: 2)),
          tx('${fleetAmount(e.amount)} ${e.currency}', s: 16, b: true, c: color, st: 'white-space:nowrap;${rejected ? 'text-decoration:line-through;' : ''}'),
        ]),
        if (e.pending || rejected) gap(4) + tx(s.t(e.pending ? 'fl_waiting' : 'fl_rejected_state'), s: 13, c: e.pending ? _accent : _red),
        if (owner && e.pending)
          '<div class="rw m8" style="gap:10px">${workButton('ob', 'exp-no', s.t('fl_reject'), value: e.id, cls: 'x')}${workButton('fb', 'exp-yes', s.t('fl_approve'), value: e.id, cls: 'x')}</div>',
      ].join(),
      r: 14,
      p: '11px 13px',
      style: e.pending ? 'background:var(--ac10);border-color:$_accent' : '',
      action: canOpen ? 'exp' : null,
      value: e.id,
    );
  }

  String _driver() => cardBox(
        [
          rowOf([
            iconHtml(Icons.person_outline.codePoint, 24),
            '<s style="width:8px"></s>',
            grow(tx(truck.driverName?.isNotEmpty == true ? truck.driverName! : s.t('fl_no_driver'), s: 16)),
          ]),
          gap(6),
          truck.driverWaiting ? '<div class="rw">${_waitingPill(s)}</div>' : tx(s.t(truck.driverId != null ? 'fl_driver_linked' : 'fl_driver_not_linked'), c: _soft),
          gap(10),
          truck.driverId == null
              ? workButton('ob', 'link', s.t('fl_link_driver'), icon: Icons.link.codePoint, cls: 'full')
              : workButton('tb', 'unlink', s.t('fl_unlink_driver'), cls: 'full'),
        ].join(),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = expenses.where((e) => e.pending).length;
    FleetExpense? expense(String id) => expenses.where((e) => e.id == id).firstOrNull;
    return WorkPageView(
      key: const ValueKey('browser-fleet-truck'),
      css: '.wk .gs{display:grid;grid-template-columns:minmax(0,1fr)}.wk .gs>*{grid-area:1/1;min-width:0}.wk .gh{visibility:hidden}.wk .hfj{flex:0 0 calc((100% - max(48px,calc(24px*var(--ts) + 16px)))/2);min-width:0}.wk .hfp{max-width:calc((100% - max(48px,calc(24px*var(--ts) + 16px)))/2)}',
      top: 8,
      side: 16,
      bottom: 120,
      onRefresh: () => ref.refresh(fleetProvider.future),
      onTap: (action, v) async {
        switch (action) {
          case 'job-add':
            showFleetJobForm(context, truckId: truck.id);
          case 'exp-add':
            showFleetExpenseForm(context, truckId: truck.id);
          case 'job-menu':
            final job = jobs.where((j) => j.id == v).firstOrNull;
            if (job == null) return;
            final what = await workMenu(context, fleetJobMenu(s, job));
            if (what != null && context.mounted) await fleetJobAction(context, ref, s, job, what);
          case 'exp':
            final e = expense(v);
            if (e == null) return;
            owner ? showFleetExpenseForm(context, truckId: truck.id, expense: e, canRemove: true) : removeOwnFleetExpense(context, ref, s, e);
          case 'exp-no' || 'exp-yes':
            if (expense(v) case final e?) decideFleetExpense(context, ref, s, e, action == 'exp-yes');
          case 'link':
            showFleetDriverSearch(context, truckId: truck.id);
          case 'unlink':
            unlinkFleetDriver(context, ref, s, truck);
        }
      },
      blocks: [
        if (owner) ...[PageBlock('profit', _profit()), PageBlock('agreed', cls: 'm10', _agreed()), PageBlock('g1', gap(18))],
        PageBlock('jh', _head(s.t('fl_jobs'), owner ? workButton('tb', 'job-add', s.t('fl_add_job'), icon: Icons.add.codePoint) : null) + gap(6)),
        if (jobs.isEmpty) PageBlock('je', tx(s.t('fl_no_jobs'), c: _soft) + gap(8)),
        for (final j in jobs) PageBlock('j${j.id}', _job(j) + gap(10)),
        PageBlock('eh', cls: 'm14', _head(s.t('fl_expenses'), workButton('tb', 'exp-add', s.t('fl_add_expense'), icon: Icons.add.codePoint)) + gap(6)),
        if (owner && pending > 0) PageBlock('ep', tx(s.t('fl_pending_n', {'n': '$pending'}), c: _accent) + gap(8)),
        if (expenses.isEmpty) PageBlock('ee', tx(s.t('fl_no_expenses'), c: _soft)),
        for (final e in expenses) PageBlock('e${e.id}', _expense(e) + gap(8)),
        if (owner) PageBlock('driver', cls: 'm22', _driver()),
      ],
    );
  }
}
