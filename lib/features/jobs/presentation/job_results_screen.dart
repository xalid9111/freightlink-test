import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/cities.dart';
import '../../../core/constants/countries.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/localization/locale_controller.dart';
import '../../../core/router/safe_navigation.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../auth/presentation/providers/auth_providers.dart';
import '../../browser_pages/pages_part.dart' show browserPagesOn;
import '../../browser_work/jobs_data.dart';
import '../../browser_work/jobs_part.dart';
import '../data/jobs_repository.dart';
import '../domain/job_match.dart';
import '../domain/job_models.dart';
import 'job_widgets.dart';
import 'jobs_providers.dart';

/// SmartMatch results (owner, 26.10.2026). The driver sees vacancies
/// ("Mənə uyğun işlər" / "Bütün işlər"); the employer sees drivers for one
/// of his vacancies ("Uyğun sürücülər" / "Bütün sürücülər"). The
/// percentage only informs — "Bütün …" always lists everybody.
class JobResultsScreen extends ConsumerStatefulWidget {
  /// true = the employer looks for drivers, false = the driver looks for work.
  final bool employer;
  final String? vacancyId;
  const JobResultsScreen({super.key, required this.employer, this.vacancyId});

  @override
  ConsumerState<JobResultsScreen> createState() => _JobResultsScreenState();
}

class _JobResultsScreenState extends ConsumerState<JobResultsScreen> {
  String? _vacancyId;

  @override
  void initState() {
    super.initState();
    _vacancyId = widget.vacancyId;
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final c = widget.employer ? jobEmployerColor : jobDriverColor;
    final tabs = widget.employer
        ? [s.t('job_tab_match_drivers'), s.t('job_tab_all_drivers')]
        : [s.t('job_tab_match_jobs'), s.t('job_tab_all_jobs')];
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.employer ? s.t('job_see_drivers') : s.t('job_see_jobs')),
          bottom: TabBar(
            labelColor: c,
            indicatorColor: c,
            tabs: [for (final (i, t) in tabs.indexed) Tab(key: ValueKey('job-tab-$i'), text: t)],
          ),
        ),
        body: widget.employer ? _employerBody(s) : _driverBody(s),
      ),
    );
  }

  Widget _error(AppStrings s, Object e) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(e is JobsNotReady ? s.t('job_not_ready') : s.t('home_error_loading'), textAlign: TextAlign.center),
        ),
      );

  Widget _driverBody(AppStrings s) {
    final (lang, specs, skills) = _words();
    final phone = browserPagesOn(context, ref);
    final me = ref.watch(myJobProfileProvider);
    final all = ref.watch(jobVacanciesProvider);
    final uid = ref.watch(currentUserIdProvider);
    return all.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => _error(s, e),
      data: (list) {
        final vs = list.where((v) => v.ownerId != uid).toList();
        final profile = me.valueOrNull;
        Widget tab(bool only) {
          if (profile == null) {
            return _list(
              phone,
              s,
              hint: _Hint(text: s.t('job_need_profile'), button: s.t('job_profile_fill'), route: '/jobs/profile', color: jobDriverColor),
              results: only ? const [] : [for (final v in vs) jobVacancyResult(v, null, s, lang, specs, skills)],
            );
          }
          final ranked = rankMatches(vs, (v) => matchJob(profile, v), only: only, updated: (v) => v.updatedAt);
          return _list(phone, s, results: [for (final v in ranked) jobVacancyResult(v, matchJob(profile, v), s, lang, specs, skills)]);
        }

        return TabBarView(children: [tab(true), tab(false)]);
      },
    );
  }

  (String, List<JobCatalogItem>, List<JobCatalogItem>) _words() => (
        ref.watch(currentLocaleProvider).languageCode,
        ref.watch(jobSpecialtiesProvider).valueOrNull ?? kJobSpecialties,
        ref.watch(jobSkillsProvider).valueOrNull ?? kJobSkills,
      );

  /// The list; on the admins' trial the phone's browser scrolls it.
  Widget _list(bool phone, AppStrings s, {_Hint? hint, List<JobVacancy> pick = const [], JobVacancy? picked, required List<JobResult> results}) {
    if (phone) {
      return browserJobResults(JobResultsData(
        s: s,
        hint: hint == null ? null : (text: hint.text, button: hint.button, route: hint.route, color: hint.color),
        pick: pick,
        picked: picked,
        onPick: (id) => setState(() => _vacancyId = id),
        results: results,
      ));
    }
    return _List(
      header: hint ??
          (pick.isEmpty
              ? null
              : Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: DropdownButtonFormField<String>(
                    key: const ValueKey('job-vacancy-pick'),
                    initialValue: picked?.id,
                    decoration: InputDecoration(labelText: s.t('job_for_vacancy')),
                    items: [for (final v in pick) DropdownMenuItem(value: v.id, child: Text(v.companyName, overflow: TextOverflow.ellipsis))],
                    onChanged: (id) => setState(() => _vacancyId = id),
                  ),
                )),
      empty: s.t('job_empty'),
      children: [for (final r in results) _ResultCard(r: r, s: s)],
    );
  }

  Widget _employerBody(AppStrings s) {
    final (lang, specs, skills) = _words();
    final phone = browserPagesOn(context, ref);
    final mine = ref.watch(myVacanciesProvider);
    final all = ref.watch(jobSeekersProvider);
    final uid = ref.watch(currentUserIdProvider);
    return all.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => _error(s, e),
      data: (list) {
        final people = list.where((p) => p.userId != uid).toList();
        final vacancies = (mine.valueOrNull ?? const <JobVacancy>[]).where((v) => v.isActive).toList();
        final vacancy = vacancies.where((v) => v.id == _vacancyId).firstOrNull ?? vacancies.firstOrNull;
        Widget tab(bool only) {
          if (vacancy == null) {
            return _list(
              phone,
              s,
              hint: _Hint(text: s.t('job_need_vacancy'), button: s.t('job_vacancy_new'), route: '/jobs/vacancy/new', color: jobEmployerColor),
              results: only ? const [] : [for (final p in people) jobSeekerResult(p, null, null, s, lang, specs, skills)],
            );
          }
          final ranked = rankMatches(people, (p) => matchJob(p, vacancy), only: only, updated: (p) => p.updatedAt);
          return _list(
            phone,
            s,
            pick: vacancies.length < 2 ? const [] : vacancies,
            picked: vacancy,
            results: [for (final p in ranked) jobSeekerResult(p, matchJob(p, vacancy), vacancy, s, lang, specs, skills)],
          );
        }

        return TabBarView(children: [tab(true), tab(false)]);
      },
    );
  }
}

class _List extends StatelessWidget {
  final Widget? header;
  final List<Widget> children;
  final String empty;
  const _List({this.header, required this.children, required this.empty});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final side = c.maxWidth > 820 ? (c.maxWidth - 780) / 2 : 12.0;
      return ListView(
        padding: EdgeInsets.fromLTRB(side, 12, side, 32),
        children: [
          if (header != null) header!,
          if (children.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(empty, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSoft)),
            ),
          for (final w in children) Padding(padding: const EdgeInsets.only(bottom: 10), child: w),
        ],
      );
    });
  }
}

class _Hint extends StatelessWidget {
  final String text, button, route;
  final Color color;
  const _Hint({required this.text, required this.button, required this.route, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Expanded(child: Text(text, style: TextStyle(color: AppColors.text))),
          const SizedBox(width: 8),
          FilledButton(
            key: ValueKey('job-hint-$route'),
            style: FilledButton.styleFrom(backgroundColor: color),
            onPressed: () => context.pushOnce(route),
            child: Text(button),
          ),
        ]),
      );
}

String jobInitials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2);
  return parts.isEmpty ? '?' : parts.map((p) => p.characters.first.toUpperCase()).join();
}

String _place(String? city, String? country, String lang) => [
      if (city != null) Cities.label(city, lang),
      if (country != null) Countries.label(country, lang),
    ].join(', ');

String _money(double v) {
  final t = v.round().toString();
  return t.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ' ');
}

/// A comparison line's text.
String checkLabel(AppStrings s, MatchCheck c, List<JobCatalogItem> specs, List<JobCatalogItem> skills, JobVacancy v, String lang) {
  return switch (c.kind) {
    CheckKind.specialty => '${s.t('job_chk_specialty')}: ${jobCodeLabel(s, 'job_spec_', c.code ?? '', specs)}',
    CheckKind.skill => jobCodeLabel(s, 'job_skill_', c.code ?? '', skills),
    CheckKind.experience => '${s.t('job_chk_experience')}: ${s.t('job_years', {'n': '${v.minExperience}+'})}',
    CheckKind.age => '${s.t('job_detail_age')}: ${v.ageMin ?? ''}–${v.ageMax ?? ''}',
    CheckKind.place => '${s.t('job_chk_place')}: ${Countries.label(v.country ?? '', lang)}',
    CheckKind.city => '${s.t('job_chk_city')}: ${Cities.label(v.city ?? '', lang)}',
    CheckKind.countries => s.t('job_chk_countries'),
    CheckKind.salary => s.t('job_chk_salary'),
    CheckKind.schedule => '${s.t('job_chk_schedule')}: ${[for (final k in v.allSchedules) s.t('job_sch_$k')].join(', ')}',
  };
}

/// Everything a result card says (a driver or a vacancy).
class JobResult {
  final String cardKey, userId, title, subtitle, adminKind, adminId;
  final String? avatarUrl, phone;
  final bool whatsapp, hidden;
  final List<String> chips, facts;

  /// Under the facts: what he has / needs, then his own words (≤ 3 lines).
  final (String, Color)? has;
  final String? note;
  final JobMatch? match;
  final String Function(MatchCheck) label;
  final Color color;
  const JobResult({
    required this.cardKey,
    required this.userId,
    required this.title,
    required this.subtitle,
    required this.avatarUrl,
    required this.phone,
    required this.whatsapp,
    required this.hidden,
    required this.chips,
    required this.facts,
    required this.has,
    required this.note,
    required this.match,
    required this.label,
    required this.color,
    required this.adminKind,
    required this.adminId,
  });
}

/// An admin hides / shows a driver's profile or a vacancy.
Future<void> setJobAdHidden(BuildContext context, WidgetRef ref, AppStrings s, String kind, String id, bool hidden) async {
  try {
    await ref.read(jobsRepositoryProvider).adminSetHidden(kind, id, hidden);
    ref.invalidate(jobSeekersProvider);
    ref.invalidate(jobVacanciesProvider);
  } catch (_) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('job_save_failed'))));
  }
}

/// Shared frame of a result card: head, facts, the ✓ / ✗ lines (first
/// few, "Ətraflı" for the rest), contacts and the admin's hide / show.
class _ResultCard extends ConsumerStatefulWidget {
  final JobResult r;
  final AppStrings s;
  const _ResultCard({required this.r, required this.s});

  @override
  ConsumerState<_ResultCard> createState() => _ResultCardState();
}

class _ResultCardState extends ConsumerState<_ResultCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.s, r = widget.r;
    final checks = r.match?.checks ?? const <MatchCheck>[];
    final shown = _open ? checks : checks.take(4).toList();
    final isAdmin = ref.watch(currentUserProvider)?.role == 'admin';
    return Container(
      key: ValueKey(r.cardKey),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: r.hidden ? AppColors.danger : AppColors.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          UserAvatar(imageUrl: r.avatarUrl, initials: jobInitials(r.title), radius: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.title,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.text)),
              if (r.subtitle.isNotEmpty)
                Text(r.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: AppColors.textSoft)),
            ]),
          ),
          if (r.match != null) MatchBadge(percent: r.match!.percent, s: s),
        ]),
        if (r.hidden)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(s.t('job_hidden_badge'), style: TextStyle(color: AppColors.danger, fontSize: 12.5)),
          ),
        if (r.chips.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final c in r.chips)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: r.color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                child: Text(c, style: TextStyle(fontSize: 12.5, color: r.color)),
              ),
          ]),
        ],
        if (r.facts.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(r.facts.join(' · '), style: TextStyle(fontSize: 13.5, color: AppColors.text)),
        ],
        if (r.has case final has?)
          Padding(padding: const EdgeInsets.only(top: 6), child: Text(has.$1, style: TextStyle(fontSize: 13, color: has.$2))),
        if (r.note != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(r.note!, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: AppColors.textSoft)),
          ),
        if (checks.isNotEmpty) ...[
          const SizedBox(height: 8),
          for (final c in shown) CheckLine(check: c, s: s, label: r.label(c)),
          if (checks.length > 4)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: ValueKey('${r.cardKey}-more'),
                onPressed: () => setState(() => _open = !_open),
                child: Text(_open ? s.t('job_less') : s.t('job_more', {'n': '${checks.length - 4}'})),
              ),
            ),
          Text(s.t('job_declared'), style: TextStyle(fontSize: 11.5, color: AppColors.textSoft)),
        ],
        const SizedBox(height: 8),
        JobContactActions(userId: r.userId, phone: r.phone, whatsapp: r.whatsapp, s: s, color: r.color),
        if (isAdmin)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              key: ValueKey('${r.cardKey}-admin'),
              onPressed: () => setJobAdHidden(context, ref, s, r.adminKind, r.adminId, !r.hidden),
              icon: Icon(r.hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 18),
              label: Text(r.hidden ? s.t('job_show') : s.t('job_hide')),
            ),
          ),
      ]),
    );
  }
}

/// A driver, seen by an employer.
JobResult jobSeekerResult(JobSeeker p, JobMatch? match, JobVacancy? vacancy, AppStrings s, String lang, List<JobCatalogItem> specs,
    List<JobCatalogItem> skills) {
  final has = [for (final k in skills) if (p.skills[k.code] == SkillState.yes) jobLabel(s, 'job_skill_', k)];
  return JobResult(
    cardKey: 'job-seeker-${p.userId}',
    userId: p.userId,
    title: p.fullName,
    subtitle: [if (p.age != null) s.t('job_age', {'n': '${p.age}'}), _place(p.city, p.country, lang)].where((x) => x.isNotEmpty).join(' · '),
    avatarUrl: p.avatarUrl,
    phone: p.phone,
    whatsapp: p.whatsapp,
    hidden: p.isHidden,
    chips: [for (final c in p.specialties) jobCodeLabel(s, 'job_spec_', c, specs)],
    facts: [
      if (p.experienceYears != null) '${s.t('job_chk_experience')}: ${s.t('job_years', {'n': '${p.experienceYears}'})}',
      if (p.salaryMin != null) '${s.t('job_chk_salary')}: ${_money(p.salaryMin!)} ${p.currency ?? 'AZN'}',
      if (p.allSchedules.isNotEmpty) [for (final k in p.allSchedules) s.t('job_sch_$k')].join(', '),
    ],
    has: match == null && has.isNotEmpty ? ('✓ ${has.join(' · ')}', AppColors.online) : null,
    note: p.note,
    match: match,
    label: (c) => vacancy == null ? '' : checkLabel(s, c, specs, skills, vacancy, lang),
    color: jobEmployerColor,
    adminKind: 'seeker',
    adminId: p.userId,
  );
}

/// A vacancy, seen by a driver.
JobResult jobVacancyResult(JobVacancy v, JobMatch? match, AppStrings s, String lang, List<JobCatalogItem> specs, List<JobCatalogItem> skills) {
  final cur = v.currency ?? 'AZN';
  final salary = v.salaryMin != null && v.salaryMax != null
      ? '${_money(v.salaryMin!)}–${_money(v.salaryMax!)} $cur'
      : (v.salaryMax ?? v.salaryMin) != null
          ? '${_money((v.salaryMax ?? v.salaryMin)!)} $cur'
          : null;
  final musts = [for (final e in v.requirements.entries) if (e.value == ReqLevel.must) jobCodeLabel(s, 'job_skill_', e.key, skills)];
  return JobResult(
    cardKey: 'job-vacancy-${v.id}',
    userId: v.ownerId,
    title: v.companyName,
    subtitle: _place(v.city, v.country, lang),
    avatarUrl: v.avatarUrl,
    phone: v.phone,
    whatsapp: v.whatsapp,
    hidden: v.isHidden,
    chips: [for (final c in v.specialties) jobCodeLabel(s, 'job_spec_', c, specs)],
    facts: [
      if (salary != null) '${s.t('job_chk_salary')}: $salary',
      if (v.allSchedules.isNotEmpty) [for (final k in v.allSchedules) s.t('job_sch_$k')].join(', '),
      if (v.minExperience != null && v.minExperience! > 0) '${s.t('job_chk_experience')}: ${s.t('job_years', {'n': '${v.minExperience}+'})}',
    ],
    has: match == null && musts.isNotEmpty ? ('${s.t('job_req_must')}: ${musts.join(' · ')}', AppColors.textSoft) : null,
    note: v.conditions,
    match: match,
    label: (c) => checkLabel(s, c, specs, skills, v, lang),
    color: jobDriverColor,
    adminKind: 'vacancy',
    adminId: v.id,
  );
}
