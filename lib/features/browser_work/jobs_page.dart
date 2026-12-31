import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/localization/app_strings.dart';
import '../../core/localization/locale_controller.dart';
import '../../core/router/safe_navigation.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/light_image.dart' show avatarLightUrl;
import '../../core/widgets/framed_image.dart' show ImageFraming;
import '../auth/presentation/providers/auth_providers.dart';
import '../cargo/presentation/browser_loads/browser_loads_html.dart';
import '../cargo/presentation/browser_loads/browser_parts.dart' show cssColor;
import '../favorites/browser_lists/browser_lists_html.dart';
import '../jobs/data/jobs_repository.dart';
import '../jobs/domain/job_applications.dart';
import '../jobs/domain/job_feed.dart';
import '../jobs/domain/job_match.dart';
import '../jobs/domain/job_models.dart';
import '../jobs/presentation/job_applications_screen.dart' show actOnJobApplication, jobAppColor, jobAppFacts, jobNoticeIcon, jobNoticeTime;
import '../jobs/presentation/job_center_screen.dart' show deleteJobVacancy, kJobFeedStep, refreshJobCenter, refreshMyJobAds, sayJobTabLocked, setJobSeeking, setJobVacancyActive;
import '../jobs/presentation/job_feed_widgets.dart';
import '../jobs/presentation/job_item_screen.dart' show applyToJob, jobApplyState, jobItemMatch, jobItemRows, offerJob, reportJobItem;
import '../jobs/presentation/job_results_screen.dart' show JobResult, checkLabel, jobInitials, setJobAdHidden;
import '../jobs/presentation/job_widgets.dart';
import '../jobs/presentation/jobs_providers.dart';
import 'jobs_data.dart';
import 'work_html.dart';
import 'work_view.dart';

const _soft = 'var(--soft)', _accent = 'var(--ac)', _blue = 'var(--bl)', _red = 'var(--dg)';

const _css = '''
.wk .rol{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:12px}
.wk .rol>div{border-radius:18px;color:#fff;display:flex}.wk .rol .wd{align-items:center;padding:16px 8px 16px 10px}.wk .rol .nw{flex-direction:column;justify-content:space-between;padding:14px 10px 14px 12px}
.wk .wh{flex:none;display:grid;place-items:center;border-radius:12px;background:rgba(255,255,255,.2)}.wk .wh.arr{border-radius:50%;background:rgba(255,255,255,.28)}
.wk .cl2{max-height:calc(2*var(--lh));overflow:hidden}
.wk .lnk{color:var(--bl)!important;font-size:calc(15px*var(--ts))!important;gap:0;padding:0 6px!important;flex-direction:row-reverse;flex:none}
.wk .lnk.pln{font-size:calc(14px*var(--ts))!important}
.wk .kts{display:flex;gap:10px}.wk .kts>div{flex:1 1 0;min-width:0;padding:10px 6px;border-radius:14px;background:var(--card);box-shadow:inset 0 0 0 1px var(--ln);text-align:center}
.wk .kts .sel{background:var(--bltab);box-shadow:inset 0 0 0 1.5px var(--bl)}.wk .kts .lck{opacity:.5}
.wk .kts .ft{display:flex;align-items:flex-start;justify-content:center}.wk .kts .ft>span{display:flex;flex:none;align-items:center;gap:8px;transform-origin:50% 0}
.wk .fcs{display:flex;flex-wrap:wrap;gap:4px 14px}.wk .fc{display:inline-flex;align-items:center;gap:6px;max-width:100%}.wk .fc p{min-width:0}
.wk .mbd{display:inline-block;font-size:calc(12.5px*var(--ts));padding:3px 8px;border-radius:10px;line-height:var(--lh)}.wk .mbd span{line-height:var(--lh)}
.wk .two{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:10px;padding-bottom:10px}
.wk .tle{display:flex;flex-direction:column;padding:11px;min-height:var(--tile)}.wk .tle .ttl{font-size:calc(15px*var(--ts));line-height:1.2;font-weight:700;-webkit-line-clamp:3}
.wk .chp{padding:5px 8px;border-radius:8px;background:var(--bl12);color:var(--bl);text-align:center}
.wk .crc{flex:none;width:36px;height:36px;border-radius:50%;background:var(--alt);display:grid;place-items:center}
.wk .cnt0{flex:none;min-width:calc(16px*max(1,var(--ts)));height:calc(16px*max(1,var(--ts)));padding:0 4px;border-radius:12px;background:var(--dg);color:var(--bdfg);font-size:calc(11px*var(--ts));letter-spacing:.5px;line-height:calc(16px*max(1,var(--ts)));text-align:center}
.wk .cmp{min-height:32px;margin:4px 0}
.wk .swt{flex:none;width:60px;height:48px;display:grid;place-items:center}.wk .swt i{position:relative;display:block;width:52px;height:32px;border-radius:16px;background:var(--swo);box-shadow:inset 0 0 0 2px var(--swb)}
.wk .swt i::after{content:'';position:absolute;top:8px;left:8px;width:16px;height:16px;border-radius:50%;background:var(--swb)}
.wk .swt.on i{background:var(--swt);box-shadow:none}.wk .swt.on i::after{top:4px;left:24px;width:24px;height:24px;background:var(--swc)}
.wk .cab{display:flex;flex-wrap:wrap;gap:6px}.wk .cab .bt{min-height:28px;margin:6px 0;padding:0 10px!important;box-shadow:inset 0 0 0 1px currentColor}
.wk .hnt{display:flex;align-items:center;gap:8px;padding:12px;border-radius:14px}
.wk .sel1{position:relative;display:flex;align-items:center;min-height:56px;padding:0 12px;border-radius:12px;background:var(--hero);box-shadow:inset 0 0 0 1px var(--ln);font-size:calc(16px*var(--ts))}
.wk .sel1 b{position:absolute;top:-9px;left:8px;padding:0 4px;font-weight:400;font-size:calc(12px*var(--ts));line-height:18px;color:var(--soft);background:linear-gradient(var(--bg) 50%,var(--hero) 50%)}
.wk .cps{display:flex;flex-wrap:wrap;gap:6px}.wk .cps span{padding:3px 8px;border-radius:8px;font-size:calc(12.5px*var(--ts));line-height:var(--lh);background:var(--c12);color:var(--c1)}
.wk .ck{display:flex;align-items:flex-start;gap:6px;padding:2px 0}.wk .ck p,.wk .irw p{flex:1;min-width:0}.wk .ck small{line-height:1;font-size:calc(12.5px*var(--ts));color:var(--soft)}
.wk .irw{display:flex;align-items:flex-start;gap:10px;padding:5px 0}.wk .irw span{color:var(--soft)}
.wk .b50{min-height:calc(50px + 4px*var(--dn));width:100%}
.wk.jnt .in{padding:8px 0}.wk.jnt .nt.new{background:none}.wk.jnt .nic{background:var(--bl14);color:var(--bl)}
.wk .av{flex:none}
''';

Map<String, String> _vars(BuildContext context) {
  final cs = Theme.of(context).colorScheme;
  return {
    '--bl12': cssColor(AppColors.blue, 0.12),
    '--bl14': cssColor(AppColors.blue, 0.14),
    '--bltab': cssColor(AppColors.blue, AppColors.isDay ? 0.10 : 0.22),
    '--hero': cssColor(AppColors.hero),
    '--bdfg': cssColor(Theme.of(context).badgeTheme.textColor ?? cs.onError),
    '--swo': cssColor(cs.surfaceContainerHighest),
    '--swb': cssColor(cs.outline),
    '--tile': '${((MediaQuery.sizeOf(context).width - 42) / 2 * 0.85).toStringAsFixed(1)}px',
  };
}

String _avatar(String? url, String initials, double radius) {
  final f = ImageFraming.of(url);
  return avatarHtml(
    url: url,
    lightUrl: url == null ? null : avatarLightUrl(url, (radius * 6 * f.z).round().clamp(1, 1600)),
    initials: initials,
    radius: radius,
    ax: f.ax,
    ay: f.ay,
    z: f.z,
  );
}

String _match(int? p, AppStrings s) {
  final c = jobMatchColor(p);
  return '<span class="mbd" style="background:${cssColor(c, 0.14)}">${tx(p == null ? '—' : s.t('job_match_pct', {'n': '$p'}), s: 12.5, c: cssColor(c), tag: 'span')}</span>';
}

String _check(MatchCheck check, String label, AppStrings s) {
  final (icon, color, extra) = jobCheckLook(check, s);
  return '<div class="ck">${iconHtml(icon.codePoint, 17, color: cssColor(color))}<p>${esc(label)}${extra.isEmpty ? '' : '<small>&nbsp; ${esc(extra)}</small>'}</p></div>';
}

/// Profilə bax · Mesaj yaz · Zəng · WhatsApp of the card [id].
String _contact(AppStrings s, String id, String? phone, bool whatsapp, Color color, bool busy) {
  final has = jobPhoneDigits(phone).isNotEmpty;
  final style = 'color:${cssColor(color)};box-shadow:inset 0 0 0 1px ${cssColor(color, 0.6)}';
  String b(String action, String label, IconData icon, {bool on = true}) =>
      workButton('ob', action, label, value: id, icon: icon.codePoint, size: 17, on: on, style: style);
  return '<div class="cab">${[
    b('user', s.t('job_view_profile'), Icons.person_outline),
    b('msg', s.t('job_message'), Icons.chat_bubble_outline, on: !busy),
    if (has) b('call', s.t('job_call'), Icons.call_outlined),
    if (has && whatsapp) b('wa', s.t('job_whatsapp'), Icons.chat_outlined),
  ].join()}</div>';
}

String _head(String title, String action, String link) => rowOf([
      grow(tx(title, s: 22, b: true)),
      workButton('tb', action, link, icon: Icons.chevron_right.codePoint, size: 20, cls: 'lnk'),
    ]);

String _circle() => '<span class="crc">${iconHtml(Icons.chevron_right.codePoint, 24)}</span>';

String _count(int n) => '<span class="cnt0">$n</span>';

/// The home page of İş Mərkəzi (owner, 28.12.2026 — the admins' trial). The
/// top line, the filter and every form stay the classic ones.
class BrowserJobHome extends ConsumerStatefulWidget {
  final JobHomeData data;
  const BrowserJobHome({super.key, required this.data});

  @override
  ConsumerState<BrowserJobHome> createState() => _BrowserJobHomeState();
}

class _BrowserJobHomeState extends ConsumerState<BrowserJobHome> {
  bool _allSuggested = false;

  AppStrings get s => widget.data.s;

  String _role(bool wide, Color color, IconData icon, String title, String sub, String route) {
    final light = Color.lerp(color, Colors.white, 0.18)!;
    final box = '<span class="wh" style="width:${wide ? 36 : 46}px;height:${wide ? 36 : 46}px">${iconHtml(icon.codePoint, wide ? 22 : 28)}</span>';
    final arrow = '<span class="wh arr" style="width:${wide ? 26 : 34}px;height:${wide ? 26 : 34}px">${iconHtml(Icons.chevron_right.codePoint, wide ? 20 : 24)}</span>';
    final head = fitted(tx(title, s: wide ? 17 : 18, b: true, tag: 'span'));
    final text = tx(sub, s: wide ? 12.5 : 13.5, c: 'rgba(255,255,255,.92)', cls: 'cl2');
    return '<div class="tap ${wide ? 'wd' : 'nw'}" ${tapAttr('go', route)} style="background:linear-gradient(to bottom right,${cssColor(light)},${cssColor(color)});box-shadow:0 4px 17px ${cssColor(color, 0.3)}">'
        '${wide ? '$box<s style="width:8px"></s>${grow('$head${gap(2)}$text')}<s style="width:4px"></s>$arrow' : '$box${gap(8)}$head${gap(2)}${rowOf([grow(text), '<s style="width:6px"></s>', arrow], style: 'align-self:stretch')}'}</div>';
  }

  String _fact(IconData icon, String text, [String color = _soft]) =>
      '<span class="fc">${iconHtml(icon.codePoint, 18, color: color)}${tx(text, s: 14.5, n: 2)}</span>';

  String _card(JobFeedItem it, JobMatch? match, String lang, List<JobCatalogItem> specs, List<JobCatalogItem> skills) {
    final c = it.isVacancy ? AppColors.accent : AppColors.blue;
    final lic = topLicence(it.licences), where = jobFeedWhere(it, lang, s), salary = jobFeedSalary(it, s), exp = it.experience;
    return cardBox(
      rowOf([
        '<span class="sq" style="width:50px;height:50px;border-radius:14px;background:${cssColor(c, 0.18)};color:${cssColor(c)}">${iconHtml((it.isVacancy ? Icons.work : Icons.local_shipping).codePoint, 26)}</span>',
        '<s style="width:12px"></s>',
        grow([
          tx(jobFeedTitle(s, it, specs), s: 16.5, b: true, n: 2),
          if (match != null) '${gap(4)}<div class="rw">${_match(match.percent, s)}</div>',
          gap(6),
          '<div class="fcs">${[
            if (it.specialties.isNotEmpty) _fact(Icons.local_shipping_outlined, jobCodeLabel(s, 'job_spec_', it.specialties.first, specs)),
            if (lic != null) _fact(Icons.description_outlined, jobCodeLabel(s, 'job_lic_', lic, skills)),
            if (exp != null && exp > 0) _fact(Icons.bar_chart_rounded, s.t('job_exp_years', {'n': '$exp'}), _blue),
          ].join()}</div>',
          if (where != null) '${gap(4)}<div class="rw">${_fact(Icons.place, where, _accent)}</div>',
          if (salary != null) '${gap(4)}<div class="rw">${_fact(Icons.payments_outlined, salary, _accent)}</div>',
        ].join()),
        '<s style="width:6px"></s>',
        _circle(),
      ]),
      p: '13px 9px 13px 13px',
      action: 'go',
      value: it.route,
    );
  }

  String _tile(JobFeedItem it, bool warm, String lang, List<JobCatalogItem> specs) {
    final c = warm ? AppColors.accent : AppColors.blue;
    final exp = it.experience, where = jobFeedWhere(it, lang, s), salary = jobFeedSalary(it, s);
    final schedules = it.isVacancy ? it.vacancy!.allSchedules : it.seeker!.allSchedules;
    final chip = it.isVacancy
        ? (salary ?? (schedules.isEmpty ? null : s.t('job_sch_${schedules.first}')))
        : (schedules.isEmpty ? salary : s.t('job_sch_${schedules.first}'));
    String fact(IconData icon, String text) =>
        rowOf(cls: 'm6', style: 'gap:6px', [iconHtml(icon.codePoint, 17, color: _soft), grow(tx(text, n: 1))]);
    return cardBox(
      [
        rowOf(cls: 'top', [
          '<span class="sq" style="width:44px;height:44px;border-radius:12px;background:${cssColor(c, 0.16)};color:${cssColor(c)}">${iconHtml((it.isVacancy ? Icons.work : Icons.local_shipping).codePoint, 26)}</span>',
          '<s style="width:8px"></s>',
          grow('<p class="ln ttl">${esc(jobFeedTitle(s, it, specs))}</p>'),
        ]),
        gap(4),
        if (exp != null && exp > 0) fact(Icons.work_history_outlined, s.t('job_tile_exp', {'n': '$exp'})),
        if (where != null) fact(Icons.place_outlined, where),
        '<s style="flex:1 1 0"></s>',
        if (chip != null) '${gap(8)}<div class="chp">${tx(chip, s: 13, n: 2)}</div>',
      ].join(),
      cls: 'tle',
      p: '11px',
      action: 'go',
      value: it.route,
    );
  }

  String _tabs(List<JobVacancy> vs, List<JobSeeker> ps) {
    final d = widget.data;
    int n(JobFeedKind k) =>
        homeJobFeed(vs, ps, filter: JobFeedFilter(kind: k, specialty: d.filter.specialty, licence: d.filter.licence, country: d.filter.country)).length;
    String one(JobFeedKind k, IconData icon, String title, String sub) {
      final locked = !d.roles.allows(k), on = d.kind == k && !locked;
      return '<div class="tap${on ? ' sel' : ''}${locked ? ' lck' : ''}" ${tapAttr(locked ? 'locked' : 'tab', k.name)}>'
          '<div class="ft low" data-fit=""><span>${iconHtml((locked ? Icons.lock_outline : icon).codePoint, 22, color: on ? _blue : '')}${tx('$title (${n(k)})', s: 16, tag: 'span')}</span></div>'
          '${gap(2)}${tx(sub, s: 12.5, c: on ? _blue : _soft, cls: 'cl2')}</div>';
    }

    return '<div class="kts">${one(JobFeedKind.vacancies, Icons.local_shipping_outlined, s.t('job_tab_need'), s.t('job_tab_need_sub'))}'
        '${one(JobFeedKind.drivers, Icons.person_outline, s.t('job_tab_seek'), s.t('job_tab_seek_sub'))}</div>';
  }

  List<PageBlock> _feed(AsyncValue<List<JobVacancy>> vs, AsyncValue<List<JobSeeker>> ps, String lang, List<JobCatalogItem> specs) {
    final d = widget.data;
    String say(String text) => '<div style="padding:24px;text-align:center">${tx(text, c: _soft)}</div>';
    final err = vs.error ?? ps.error;
    if (err != null) return [PageBlock('err', say(err is JobsNotReady ? s.t('job_not_ready') : s.t('home_error_loading')))];
    if (vs.isLoading || ps.isLoading) return const [PageBlock('wait', '<div style="padding:24px">$listWaitHtml</div>')];
    final items = homeJobFeed(vs.value ?? const [], ps.value ?? const [], filter: d.feedFilter);
    if (items.isEmpty) {
      return [
        PageBlock(
            'none',
            '<div style="padding:24px;text-align:center">${tx(d.feedFilter.count > 0 ? s.t('job_feed_none') : s.t('job_feed_empty'), c: _soft)}'
                '${d.feedFilter.count > 0 ? workButton('tb', 'reset', s.t('job_filter_reset')) : ''}</div>')
      ];
    }
    final shown = items.take(d.limit).toList(), rest = items.length - d.limit;
    return [
      for (var i = 0; i < shown.length; i += 2)
        PageBlock(
            'f${shown[i].id}',
            '<div class="two">${_tile(shown[i], (i ~/ 2).isEven, lang, specs)}'
                '${i + 1 < shown.length ? _tile(shown[i + 1], (i ~/ 2).isOdd, lang, specs) : ''}</div>'),
      if (d.onMore != null && rest > 0)
        PageBlock(
            'more',
            '<div style="text-align:center">${workButton('tb', 'more', s.t('job_more', {'n': '${rest < kJobFeedStep ? rest : kJobFeedStep}'}), style: 'color:$_blue!important')}</div>'),
    ];
  }

  String? _myAds() {
    final profile = ref.watch(myJobProfileProvider), vacancies = ref.watch(myVacanciesProvider);
    if (profile.error is JobsNotReady || vacancies.error is JobsNotReady) {
      return '${gap(18)}${tx(s.t('job_not_ready'), c: _soft, st: 'text-align:center;')}';
    }
    final p = profile.valueOrNull;
    final vs = vacancies.valueOrNull ?? const <JobVacancy>[];
    final apps = ref.watch(myApplicationsProvider).valueOrNull ?? const <JobApplication>[];
    if (p == null && vs.isEmpty && apps.isEmpty) return null;
    final me = ref.watch(currentUserIdProvider) ?? '';
    final active = (p?.isActive == true ? 1 : 0) + vs.where((v) => v.isActive).length;
    final newApps = apps.where((a) => a.status == 'sent' && a.incomingFor(me)).length;
    return '${gap(12)}${_head(s.t('job_my_ads'), 'mine', s.t('catalog_see_all'))}${gap(8)}'
        '${cardBox(rowOf([
          '<span class="sq" style="width:50px;height:50px;border-radius:14px;background:${cssColor(AppColors.blue, 0.18)};color:$_blue">${iconHtml(Icons.article_outlined.codePoint, 26)}</span>',
          '<s style="width:12px"></s>',
          grow('${tx(s.t('job_my_active_n', {'n': '$active'}), s: 17, b: true)}${gap(2)}${tx(s.t('job_apps_title'), c: _soft)}'),
          if (newApps > 0) '${_count(newApps)}<s style="width:8px"></s>',
          _circle(),
        ]), p: '13px 9px 13px 13px', action: 'mine')}';
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final lang = ref.watch(currentLocaleProvider).languageCode;
    final specs = ref.watch(jobSpecialtiesProvider).valueOrNull ?? kJobSpecialties;
    final skills = ref.watch(jobSkillsProvider).valueOrNull ?? kJobSkills;
    final vs = ref.watch(jobVacanciesProvider), ps = ref.watch(jobSeekersProvider);
    final best = jobSuggestions(
      me: ref.watch(currentUserIdProvider),
      myProfile: ref.watch(myJobProfileProvider).valueOrNull,
      myVacancies: ref.watch(myVacanciesProvider).valueOrNull ?? const [],
      vacancies: vs.valueOrNull ?? const [],
      seekers: ps.valueOrNull ?? const [],
    );
    final wide = (MediaQuery.sizeOf(context).width - 44) / 2 >= 165;
    final mine = _myAds();
    return WorkPageView(
      key: const ValueKey('browser-jobs'),
      css: _css,
      vars: _vars(context),
      top: 12,
      side: 16,
      bottom: 32,
      onRefresh: () async => refreshJobCenter(ref),
      onTap: (action, v) {
        switch (action) {
          case 'go':
            context.pushOnce(v);
          case 'mine':
            context.pushOnce('/jobs/mine');
          case 'suggest-all':
            setState(() => _allSuggested = true);
          case 'all':
            d.onAll();
          case 'tab':
            d.onTab(JobFeedKind.values.byName(v));
          case 'locked':
            sayJobTabLocked(context, s, JobFeedKind.values.byName(v));
          case 'reset':
            d.onReset();
          case 'more':
            d.onMore?.call();
        }
      },
      blocks: [
        PageBlock(
            'roles',
            '<div class="rol">${_role(wide, jobEmployerColor, Icons.work, s.t('job_home_employer'), s.t('job_home_employer_sub'), '/jobs/vacancy/new')}'
                '${_role(wide, jobDriverColor, Icons.local_shipping, s.t('job_home_driver'), s.t('job_home_driver_sub'), '/jobs/profile')}</div>'),
        PageBlock(
            'suggest',
            cls: 'm14',
            cardBox(
              [
                rowOf([
                  iconHtml(Icons.auto_awesome.codePoint, 26, color: _blue),
                  '<s style="width:10px"></s>',
                  grow(tx(s.t('job_home_suggest'), s: 19, b: true)),
                  '<span class="pl" style="gap:5px;padding:6px 10px;border-radius:20px;background:var(--bl12);border-color:${cssColor(AppColors.blue, 0.35)};color:$_blue">'
                      '${iconHtml(Icons.track_changes.codePoint, 16)}${tx('SmartMatch', s: 13, tag: 'span', st: 'line-height:var(--lh);')}</span>',
                ]),
                gap(10),
                if (best.isEmpty) '<div style="padding:0 0 8px 4px">${tx(s.t('job_suggest_empty'), s: 15, c: _soft)}</div>',
                for (final m in _allSuggested ? best : best.take(1)) _card(m.item, m.match, lang, specs, skills) + gap(8),
                if (!_allSuggested && best.length > 1)
                  '<div class="rw" style="justify-content:flex-end">${workButton('tb', 'suggest-all', '${s.t('catalog_see_all')} (${best.length})', style: 'color:$_blue!important')}</div>',
              ].join(),
              r: 18,
              p: '14px 12px 6px',
            )),
        PageBlock('head', cls: 'm22', _head(s.t('job_home_ads'), 'all', s.t('catalog_see_all'))),
        PageBlock('tabs', cls: 'm10', _tabs(vs.valueOrNull ?? const [], ps.valueOrNull ?? const []) + gap(12)),
        ..._feed(vs, ps, lang, specs),
        if (mine != null) PageBlock('my', mine),
      ],
    );
  }
}

/// "Mənim elanlarım" with the on / off switches.
class BrowserJobMine extends ConsumerWidget {
  final AppStrings s;
  const BrowserJobMine({super.key, required this.s});

  String _row({
    required Color color,
    required IconData icon,
    required String title,
    required List<String> kinds,
    required String status,
    required bool active,
    required bool hidden,
    required String toggle,
    required String id,
    required List<String> actions,
  }) =>
      cardBox(
        '${rowOf([
          iconHtml(icon.codePoint, 22, color: cssColor(color)),
          '<s style="width:10px"></s>',
          grow([
            tx(title, n: 1),
            if (kinds.isNotEmpty) tx(kinds.join(' · '), s: 12.5, c: _soft, n: 1),
            tx(status, s: 12.5, c: active ? 'var(--on)' : _soft),
            if (hidden) tx(s.t('job_hidden_badge'), s: 12.5, c: _red),
          ].join()),
          '<button type="button" class="swt tap${active ? ' on' : ''}" aria-pressed="$active" style="--swc:${cssColor(color)};--swt:${cssColor(color, 0.5)}" ${tapAttr(toggle, id)}><i></i></button>',
        ])}<div class="wp" style="gap:0 2px">${actions.join()}</div>',
        r: 14,
        p: '10px 6px 4px 12px',
        style: 'border-color:${cssColor(color, 0.45)};margin-bottom:8px',
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(myJobProfileProvider), vacancies = ref.watch(myVacanciesProvider);
    final specs = ref.watch(jobSpecialtiesProvider).valueOrNull ?? kJobSpecialties;
    final p = profile.valueOrNull;
    final vs = vacancies.valueOrNull ?? const <JobVacancy>[];
    final apps = ref.watch(myApplicationsProvider).valueOrNull ?? const <JobApplication>[];
    final me = ref.watch(currentUserIdProvider) ?? '';
    final open = apps.where((a) => a.isOpen).length;
    final fresh = apps.where((a) => a.status == 'sent' && a.incomingFor(me)).length;
    String action(String name, Color c, IconData icon, String label, [String value = '']) =>
        workButton('tb', name, label, value: value, icon: icon.codePoint, cls: 'cmp', style: 'color:${cssColor(c)}!important');
    List<String> kinds(List<String> codes) => [for (final c in codes) jobCodeLabel(s, 'job_spec_', c, specs)];
    final List<PageBlock> blocks;
    if (profile.error is JobsNotReady || vacancies.error is JobsNotReady) {
      blocks = [PageBlock('off', cls: 'm14', tx(s.t('job_not_ready'), c: _soft, st: 'text-align:center;'))];
    } else if (p == null && vs.isEmpty && apps.isEmpty) {
      blocks = [PageBlock('none', '<div style="padding:24px;text-align:center">${tx(s.t('job_my_ads_empty'), c: _soft)}</div>')];
    } else {
      final dc = jobDriverColor, ec = jobEmployerColor;
      blocks = [
        PageBlock(
            'apps',
            cardBox(
              rowOf([
                iconHtml(Icons.assignment_ind_outlined.codePoint, 24, color: _blue),
                '<s style="width:calc(16px + 2px*var(--dn))"></s>',
                grow('${tx(s.t('job_apps_title'), s: 16, st: 'line-height:round(1.5em,1px);letter-spacing:.5px;')}${tx(s.t('job_apps_count', {'n': '$open'}), s: 12.5, c: _soft)}'),
                '<s style="width:calc(16px + 2px*var(--dn))"></s>',
                if (fresh > 0) _count(fresh),
                iconHtml(Icons.chevron_right.codePoint, 24, color: _soft),
              ]),
              r: 14,
              p: '7px 23px 7px 15px',
              style: 'display:grid;align-items:center;min-height:calc(72px + 4px*var(--dn));margin-bottom:8px',
              action: 'apps',
            )),
        if (p != null)
          PageBlock(
              'me',
              _row(
                color: dc,
                icon: Icons.local_shipping,
                title: p.fullName,
                kinds: kinds(p.specialties),
                status: p.isActive ? s.t('job_seeking_on') : s.t('job_seeking_off'),
                active: p.isActive,
                hidden: p.isHidden,
                toggle: 'seeking',
                id: '',
                actions: [
                  action('go', dc, Icons.edit_outlined, s.t('job_profile_edit'), '/jobs/profile'),
                  action('go', dc, Icons.work_outline, s.t('job_see_jobs'), '/jobs/work'),
                ],
              )),
        for (final v in vs)
          PageBlock(
              'v${v.id}',
              _row(
                color: ec,
                icon: Icons.work,
                title: v.companyName,
                kinds: kinds(v.specialties),
                status: v.isActive ? s.t('job_vacancy_active') : s.t('job_vacancy_closed'),
                active: v.isActive,
                hidden: v.isHidden,
                toggle: 'active',
                id: v.id,
                actions: [
                  action('go', ec, Icons.edit_outlined, s.t('job_vacancy_edit'), '/jobs/vacancy/${v.id}'),
                  action('go', ec, Icons.people_alt_outlined, s.t('job_see_drivers'), '/jobs/drivers?vacancy=${v.id}'),
                  action('delete', AppColors.danger, Icons.delete_outline, s.t('job_vacancy_delete'), v.id),
                ],
              )),
      ];
    }
    return WorkPageView(
      key: const ValueKey('browser-jobs-mine'),
      css: _css,
      vars: _vars(context),
      top: 12,
      side: 16,
      bottom: 32,
      onRefresh: () async => refreshMyJobAds(ref),
      onTap: (name, v) {
        final vacancy = vs.where((x) => x.id == v).firstOrNull;
        switch (name) {
          case 'go':
            context.pushOnce(v);
          case 'apps':
            context.pushOnce('/jobs/applications');
          case 'seeking':
            if (p != null) setJobSeeking(context, ref, s, !p.isActive);
          case 'active':
            if (vacancy != null) setJobVacancyActive(context, ref, s, vacancy, !vacancy.isActive);
          case 'delete':
            if (vacancy != null) deleteJobVacancy(context, ref, s, vacancy);
        }
      },
      blocks: blocks,
    );
  }
}

/// The contact buttons' work, the same for every page here.
mixin _Contacts<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  final busy = <String>{};

  Future<void> once(String key, Future<void> Function() work) async {
    if (!busy.add(key)) return;
    setState(() {});
    await work();
    if (mounted) setState(() => busy.remove(key));
  }

  bool contact(String action, String userId, AppStrings s, String? phone) {
    switch (action) {
      case 'user':
        context.pushOnce('/user/$userId');
      case 'msg':
        once('msg$userId', () => openJobChat(context, ref, s, userId));
      case 'call' || 'wa':
        final digits = jobPhoneDigits(phone);
        if (digits.isNotEmpty) action == 'call' ? callJobPhone(digits) : openJobWhatsApp(digits);
      default:
        return false;
    }
    return true;
  }
}

/// One tab of "Uyğun / Bütün sürücülər (işlər)".
class BrowserJobResults extends ConsumerStatefulWidget {
  final JobResultsData data;
  const BrowserJobResults({super.key, required this.data});

  @override
  ConsumerState<BrowserJobResults> createState() => _BrowserJobResultsState();
}

class _BrowserJobResultsState extends ConsumerState<BrowserJobResults> with _Contacts {
  final _open = <String>{};

  String _card(JobResult r, AppStrings s, bool admin) {
    final checks = r.match?.checks ?? const <MatchCheck>[];
    final open = _open.contains(r.cardKey);
    return cardBox(
      [
        rowOf(cls: 'top', [
          _avatar(r.avatarUrl, jobInitials(r.title), 22),
          '<s style="width:10px"></s>',
          grow('${tx(r.title, s: 16, b: true, n: 1)}${r.subtitle.isEmpty ? '' : tx(r.subtitle, c: _soft, n: 1)}'),
          if (r.match != null) _match(r.match!.percent, s),
        ]),
        if (r.hidden) gap(6) + tx(s.t('job_hidden_badge'), s: 12.5, c: _red),
        if (r.chips.isNotEmpty)
          '<div class="cps m8" style="--c1:${cssColor(r.color)};--c12:${cssColor(r.color, 0.12)}">${[for (final c in r.chips) '<span>${esc(c)}</span>'].join()}</div>',
        if (r.facts.isNotEmpty) gap(6) + tx(r.facts.join(' · '), s: 13.5),
        if (r.has case final has?) gap(6) + tx(has.$1, s: 13, c: cssColor(has.$2)),
        if (r.note != null) gap(6) + tx(r.note, s: 13, c: _soft, n: 3),
        if (checks.isNotEmpty) ...[
          gap(8),
          for (final c in open ? checks : checks.take(4)) _check(c, r.label(c), s),
          if (checks.length > 4)
            '<div class="rw">${workButton('tb', 'open', open ? s.t('job_less') : s.t('job_more', {'n': '${checks.length - 4}'}), value: r.cardKey)}</div>',
          tx(s.t('job_declared'), s: 11.5, c: _soft),
        ],
        gap(8),
        _contact(s, r.cardKey, r.phone, r.whatsapp, r.color, busy.contains('msg${r.userId}')),
        if (admin)
          '<div class="rw" style="justify-content:flex-end">${workButton('tb', 'hide', r.hidden ? s.t('job_show') : s.t('job_hide'), value: r.cardKey, icon: (r.hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined).codePoint)}</div>',
      ].join(),
      p: '12px',
      style: r.hidden ? 'border-color:$_red' : '',
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data, s = d.s;
    final admin = ref.watch(currentUserProvider)?.role == 'admin';
    JobResult? of(String key) => d.results.where((r) => r.cardKey == key).firstOrNull;
    return WorkPageView(
      css: _css,
      vars: _vars(context),
      top: 12,
      side: 12,
      bottom: 32,
      onTap: (action, v) async {
        if (of(v) case final r? when contact(action, r.userId, s, r.phone)) return;
        switch (action) {
          case 'go':
            context.pushOnce(v);
          case 'open':
            setState(() => _open.contains(v) ? _open.remove(v) : _open.add(v));
          case 'hide':
            if (of(v) case final r?) setJobAdHidden(context, ref, s, r.adminKind, r.adminId, !r.hidden);
          case 'pick':
            final id = await workMenu<String>(
              context,
              [for (final x in d.pick) PopupMenuItem(value: x.id, child: Text(x.companyName, overflow: TextOverflow.ellipsis))],
              initialValue: d.picked?.id,
            );
            if (id != null) d.onPick(id);
        }
      },
      blocks: [
        if (d.hint case final h?)
          PageBlock(
              'hint',
              '<div class="hnt" style="background:${cssColor(h.color, 0.10)}">${grow(tx(h.text))}'
                  '${workButton('fb', 'go', h.button, value: h.route, style: 'background:${cssColor(h.color)}')}</div>${gap(12)}'),
        if (d.pick.isNotEmpty)
          PageBlock(
              'pick',
              '<div class="sel1 tap" ${tapAttr('pick')}><b>${esc(s.t('job_for_vacancy'))}</b>'
                  '${grow('<p class="l1">${esc(d.picked?.companyName ?? '')}</p>')}${iconHtml(Icons.arrow_drop_down.codePoint, 24, color: 'var(--iv)')}</div>${gap(10)}'),
        if (d.results.isEmpty) PageBlock('none', '<div style="padding:24px;text-align:center">${tx(s.t('job_empty'), c: _soft)}</div>'),
        for (final r in d.results) PageBlock(r.cardKey, _card(r, s, admin) + gap(10)),
      ],
    );
  }
}

/// One ad's page.
class BrowserJobItem extends ConsumerStatefulWidget {
  final JobFeedItem item;
  final AppStrings s;
  const BrowserJobItem({super.key, required this.item, required this.s});

  @override
  ConsumerState<BrowserJobItem> createState() => _BrowserJobItemState();
}

class _BrowserJobItemState extends ConsumerState<BrowserJobItem> with _Contacts {
  @override
  Widget build(BuildContext context) {
    final item = widget.item, s = widget.s;
    final lang = ref.watch(currentLocaleProvider).languageCode;
    final specs = ref.watch(jobSpecialtiesProvider).valueOrNull ?? kJobSpecialties;
    final skills = ref.watch(jobSkillsProvider).valueOrNull ?? kJobSkills;
    final me = ref.watch(currentUserIdProvider);
    final admin = ref.watch(currentUserProvider)?.role == 'admin';
    final own = item.ownerId == me;
    final c = item.isVacancy ? AppColors.accent : AppColors.blue;
    final v = item.vacancy, p = item.seeker;
    final hidden = v?.isHidden ?? p!.isHidden;
    final profile = own || v == null ? null : ref.watch(myJobProfileProvider).valueOrNull;
    final mine = own || v != null ? const <JobVacancy>[] : ref.watch(myVacanciesProvider).valueOrNull ?? const <JobVacancy>[];
    final (match, against) = own ? (null, null) : jobItemMatch(item, myProfile: profile, myVacancies: mine);
    final apply = own ? null : jobApplyState(item, me ?? '', ref.watch(myApplicationsProvider).valueOrNull ?? const [], mine);
    final name = v?.companyName ?? p!.fullName;
    final phone = v?.phone ?? p?.phone;
    String section(String title, String body) => cardBox('${tx(title, s: 16, b: true)}${gap(8)}$body') + gap(12);
    return WorkPageView(
      key: const ValueKey('browser-job-item'),
      css: _css,
      vars: _vars(context),
      top: 14,
      side: 16,
      bottom: 32,
      onTap: (action, value) {
        if (contact(action, item.ownerId, s, phone)) return;
        switch (action) {
          case 'go':
            context.pushOnce(value);
          case 'apply':
            once('apply', () => apply?.offer == null
                ? applyToJob(context, ref, s, item.id, hasProfile: profile != null)
                : offerJob(context, ref, s, item.id, apply!.offer!));
          case 'report':
            reportJobItem(context, s, item, specs);
          case 'hide':
            setJobAdHidden(context, ref, s, item.isVacancy ? 'vacancy' : 'seeker', item.id, !hidden);
        }
      },
      blocks: [
        PageBlock(
            'top',
            [
              rowOf([
                '<span class="sq" style="width:54px;height:54px;border-radius:15px;background:${cssColor(c, 0.18)};color:${cssColor(c)}">${iconHtml((item.isVacancy ? Icons.work : Icons.local_shipping).codePoint, 28)}</span>',
                '<s style="width:12px"></s>',
                grow(tx(jobFeedTitle(s, item, specs), s: 20, b: true)),
                if (match != null) _match(match.percent, s),
              ]),
              gap(12),
              rowOf([
                _avatar(v?.avatarUrl ?? p?.avatarUrl, name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase(), 20),
                '<s style="width:10px"></s>',
                grow(tx(name, s: 16, n: 2)),
              ]),
              if (hidden) gap(6) + tx(s.t('job_hidden_badge'), c: _red),
              gap(14),
            ].join()),
        PageBlock(
            'info',
            section(
                s.t('job_detail_info'),
                [
                  for (final r in jobItemRows(item, s, lang, specs, skills))
                    if (r.$3 != null) '<div class="irw">${iconHtml(r.$1.codePoint, 19, color: _soft)}<p><span>${esc(r.$2)}: </span>${esc(r.$3)}</p></div>'
                ].join())),
        if (own)
          PageBlock(
              'own',
              section(
                  s.t('job_detail_own'),
                  '<div class="rw">${workButton('fb', 'go', item.isVacancy ? s.t('job_vacancy_edit') : s.t('job_profile_edit'), value: item.isVacancy ? '/jobs/vacancy/${item.id}' : '/jobs/profile', icon: Icons.edit_outlined.codePoint, style: 'background:${cssColor(c)}')}</div>'))
        else ...[
          if (apply!.open != null || apply.button)
            PageBlock(
                'apply',
                [
                  if (apply.open case final a?)
                    '<div class="rw tap" ${tapAttr('go', '/jobs/applications')} style="padding:12px;margin-bottom:8px;border-radius:14px;background:${cssColor(AppColors.blue, 0.10)}">'
                        '${iconHtml(Icons.assignment_turned_in_outlined.codePoint, 24, color: _blue)}<s style="width:10px"></s>'
                        '${grow(tx('${s.t('job_app_status')}: ${s.t('job_app_st_${a.status}')}'))}${iconHtml(Icons.chevron_right.codePoint, 24, color: _soft)}</div>',
                  if (apply.button)
                    workButton('fb', 'apply', s.t(apply.offer == null ? 'job_apply_btn' : 'job_offer_btn'),
                        icon: (apply.offer == null ? Icons.send_rounded : Icons.handshake_outlined).codePoint,
                        on: !busy.contains('apply'),
                        cls: 'b50',
                        style: busy.contains('apply') ? '' : 'background:${apply.offer == null ? _accent : _blue}'),
                  gap(12),
                ].join()),
          PageBlock(
              'contact',
              section(
                  s.t('job_detail_contact'),
                  '${_contact(s, item.ownerId, phone, v?.whatsapp ?? p!.whatsapp, c, busy.contains('msg${item.ownerId}'))}'
                      '${gap(6)}${tx(s.t('job_detail_contact_hint'), s: 12, c: _soft)}')),
        ],
        if (match != null && match.checks.isNotEmpty && against != null)
          PageBlock(
              'match',
              section('SmartMatch',
                  '${[for (final ch in match.checks) _check(ch, checkLabel(s, ch, specs, skills, against, lang), s)].join()}${gap(4)}${tx(s.t('job_declared'), s: 11.5, c: _soft)}')),
        if (!own)
          PageBlock('report',
              '<div class="rw">${workButton('tb', 'report', s.t('report_button'), icon: Icons.flag_outlined.codePoint, style: 'color:$_soft!important')}</div>'),
        if (admin)
          PageBlock('admin',
              '<div class="rw" style="justify-content:flex-end">${workButton('tb', 'hide', hidden ? s.t('job_show') : s.t('job_hide'), icon: (hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined).codePoint)}</div>'),
      ],
    );
  }
}

/// "Müraciətlər və təkliflər".
class BrowserJobApplications extends ConsumerStatefulWidget {
  final List<JobApplication> apps;
  final String uid, peopleKey;
  final AppStrings s;
  const BrowserJobApplications({super.key, required this.apps, required this.uid, required this.s, required this.peopleKey});

  @override
  ConsumerState<BrowserJobApplications> createState() => _BrowserJobApplicationsState();
}

class _BrowserJobApplicationsState extends ConsumerState<BrowserJobApplications> with _Contacts {
  @override
  Widget build(BuildContext context) {
    final s = widget.s, uid = widget.uid;
    final specs = ref.watch(jobSpecialtiesProvider).valueOrNull ?? kJobSpecialties;
    final people = ref.watch(jobPeopleProvider(widget.peopleKey)).valueOrNull ?? const {};
    final vacancies = [
      ...ref.watch(myVacanciesProvider).valueOrNull ?? const <JobVacancy>[],
      ...ref.watch(jobVacanciesProvider).valueOrNull ?? const <JobVacancy>[],
    ];
    final seekers = ref.watch(jobSeekersProvider).valueOrNull ?? const <JobSeeker>[];
    final facts = {for (final a in widget.apps) a.id: jobAppFacts(a, uid, s, specs, vacancies: vacancies, seekers: seekers)};

    String card(JobApplication a) {
      final x = facts[a.id]!, other = a.otherOf(uid), who = people[other];
      final name = (who?.name ?? '').trim(), note = a.waitingNoteFor(uid), color = jobAppColor(a.status), actions = a.actionsFor(uid);
      final off = busy.contains('app${a.id}');
      return cardBox(
        [
          rowOf(cls: 'top', [
            grow('<div class="tap" ${tapAttr('go', x.route)}>${tx(s.t(x.dir), s: 12.5, c: _soft)}${gap(2)}${tx(x.title, s: 16, b: true)}'
                '${x.company == null ? '' : tx(x.company, s: 13.5, c: _soft)}</div>'),
            '<s style="width:8px"></s>',
            '<span class="mbd" style="padding:4px 10px;background:${cssColor(color, 0.14)}">${tx(s.t('job_app_st_${a.status}'), s: 12.5, c: cssColor(color), tag: 'span')}</span>',
          ]),
          gap(10),
          rowOf([
            _avatar(who?.avatar, name.isEmpty ? '?' : name.characters.first.toUpperCase(), 16),
            '<s style="width:8px"></s>',
            grow(tx(name.isEmpty ? '—' : name, n: 1)),
          ]),
          if (a.message != null) gap(8) + tx('“${a.message}”', s: 13.5, c: _soft),
          if (note != null) gap(8) + tx(s.t(note), s: 13, c: _blue),
          if (a.isOpen) gap(10) + _contact(s, a.id, x.phone, x.whatsapp, AppColors.blue, busy.contains('msg$other')),
          if (actions.isNotEmpty)
            '<div class="wp m8">${[
              for (final act in actions)
                act == JobAppAction.accept || act == JobAppAction.talk
                    ? workButton('fb', 'act-${act.name}', s.t('job_app_act_${act.name}'),
                        value: a.id, on: !off, style: off ? '' : 'background:${act == JobAppAction.accept ? 'var(--on)' : _blue}')
                    : workButton('ob', 'act-${act.name}', s.t('job_app_act_${act.name}'), value: a.id, on: !off, style: 'color:$_red'),
            ].join()}</div>',
        ].join(),
        style: a.isFinal ? '' : 'border-color:${cssColor(color, 0.5)}',
      );
    }

    return WorkPageView(
      key: const ValueKey('browser-job-apps'),
      css: _css,
      vars: _vars(context),
      top: 12,
      side: 16,
      bottom: 32,
      onRefresh: () async => ref.invalidate(myApplicationsProvider),
      onTap: (action, v) {
        final a = widget.apps.where((x) => x.id == v).firstOrNull;
        if (a != null && contact(action, a.otherOf(uid), s, facts[a.id]!.phone)) return;
        if (action == 'go') context.pushOnce(v);
        if (action.startsWith('act-')) {
          if (a != null) once('app$v', () => actOnJobApplication(context, ref, s, a, JobAppAction.values.byName(action.substring(4))));
        }
      },
      blocks: [
        if (widget.apps.isEmpty) PageBlock('none', '<div style="padding:24px;text-align:center">${tx(s.t('job_apps_empty'), c: _soft)}</div>'),
        for (final a in widget.apps) PageBlock(a.id, card(a) + gap(10)),
      ],
    );
  }
}

/// The notices of İş Mərkəzi.
class BrowserJobNotices extends StatelessWidget {
  final List<JobNotice> notices;
  final AppStrings s;
  final String lang;
  const BrowserJobNotices({super.key, required this.notices, required this.s, required this.lang});

  @override
  Widget build(BuildContext context) => WorkPageView(
        key: const ValueKey('browser-job-notices'),
        css: _css,
        cls: 'jnt',
        vars: _vars(context),
        top: 8,
        side: 0,
        bottom: 8,
        onTap: (_, id) {
          final n = notices.where((n) => n.id == id).firstOrNull;
          if (n != null) context.pushOnce(n.route);
        },
        blocks: [
          for (final (i, n) in notices.indexed)
            PageBlock(
              n.id,
              cls: i == 0 ? '' : 'sep',
              noticeHtml(
                id: n.id,
                icon: jobNoticeIcon(n.type).codePoint,
                title: s.t(n.textKey),
                lines: [if (n.createdAt != null) jobNoticeTime(n.createdAt!.toLocal(), lang)],
                isNew: !n.isRead,
                dot: Icons.circle.codePoint,
              ),
            ),
        ],
      );
}
