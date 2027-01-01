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
import '../../reports/report_user.dart';
import '../../browser_pages/pages_part.dart' show browserPagesOn;
import '../../browser_work/jobs_part.dart';
import '../data/jobs_repository.dart';
import '../domain/job_applications.dart';
import '../domain/job_feed.dart';
import '../domain/job_match.dart';
import '../domain/job_models.dart';
import 'job_feed_widgets.dart';
import 'job_results_screen.dart' show checkLabel, setJobAdHidden;
import 'job_widgets.dart';
import 'jobs_providers.dart';

/// The page of one ad from "Aktiv elanlar" (owner, 28.10.2026): everything
/// the ad says, the contacts its owner allowed (the phone only when shown —
/// the server decides) and the SmartMatch lines against my own profile /
/// vacancy. /jobs/v/:id (vacancy) · /jobs/d/:id (driver).
class JobItemScreen extends ConsumerWidget {
  final bool vacancy;
  final String id;
  const JobItemScreen({super.key, required this.vacancy, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final list = vacancy ? ref.watch(jobVacanciesProvider) : ref.watch(jobSeekersProvider);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('job_detail_title'))),
      body: list.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(e is JobsNotReady ? s.t('job_not_ready') : s.t('home_error_loading'), textAlign: TextAlign.center),
          ),
        ),
        data: (rows) {
          final JobFeedItem? item = vacancy
              ? (rows as List<JobVacancy>).where((v) => v.id == id).map(JobFeedItem.vacancy).firstOrNull
              : (rows as List<JobSeeker>).where((p) => p.userId == id).map(JobFeedItem.seeker).firstOrNull;
          if (item == null) return Center(child: Text(s.t('job_empty')));
          return browserPagesOn(context, ref) ? browserJobItem(item, s) : _Body(item: item, s: s);
        },
      ),
    );
  }
}

/// "Şikayət et" on this ad (owner, 31.12.2026).
Future<void> reportJobItem(BuildContext context, AppStrings s, JobFeedItem item, List<JobCatalogItem> specs) => reportAd(context, s,
    ownerId: item.ownerId,
    name: '${jobFeedTitle(s, item, specs)} · ${item.vacancy?.companyName ?? item.seeker!.fullName}',
    path: '/jobs/${item.isVacancy ? 'v' : 'd'}/${item.id}');

/// What the ad says: sign, name, value (null = not given, not shown).
List<(IconData, String, String?)> jobItemRows(
    JobFeedItem item, AppStrings s, String lang, List<JobCatalogItem> specs, List<JobCatalogItem> skills) {
  final kind = {for (final k in skills) k.code: k.kind};
  String names(Iterable<String> codes, String prefix, List<JobCatalogItem> cat) =>
      [for (final x in codes) jobCodeLabel(s, prefix, x, cat)].join(', ');

  // What the ad says.
  final v = item.vacancy, p = item.seeker;
  final skillCodes = v != null
      ? v.requirements.keys.toList()
      : [for (final e in p!.skills.entries) if (e.value == SkillState.yes) e.key];
  final docs = [for (final x in skillCodes) if (kind[x] == 'document') x];
  final soft = [for (final x in skillCodes) if (kind[x] == 'skill') x];
  final place = [
    if ((v?.city ?? p?.city) != null) Cities.label((v?.city ?? p?.city)!, lang),
    if ((v?.country ?? p?.country) != null) Countries.label((v?.country ?? p?.country)!, lang),
  ].join(', ');
  final schedules = v?.allSchedules ?? p!.allSchedules;
  final note = v?.conditions ?? p?.note;
  return [
    (Icons.local_shipping_outlined, s.t('job_detail_transport'),
        item.specialties.isEmpty ? null : names(item.specialties, 'job_spec_', specs)),
    (Icons.badge_outlined, s.t('job_detail_licence'), item.licences.isEmpty ? null : names(item.licences, 'job_lic_', skills)),
    (Icons.description_outlined, s.t('job_detail_docs'), docs.isEmpty ? null : names(docs, 'job_skill_', skills)),
    (Icons.star_outline, s.t('job_detail_skills'), soft.isEmpty ? null : names(soft, 'job_skill_', skills)),
    (Icons.bar_chart_rounded, s.t('job_chk_experience'),
        (item.experience ?? 0) > 0 ? s.t('job_exp_years', {'n': '${item.experience}'}) : null),
    (Icons.cake_outlined, s.t('job_detail_age'), p?.age == null ? null : s.t('job_age', {'n': '${p!.age}'})),
    (Icons.public, s.t('job_detail_countries'),
        item.countries.isEmpty ? null : [for (final x in item.countries) jobCountryLabel(s, x, lang)].join(', ')),
    (Icons.alt_route, s.t('job_detail_route'), v?.routes ?? p?.routes),
    (Icons.place_outlined, s.t('job_detail_place'), place.isEmpty ? null : place),
    (Icons.payments_outlined, s.t('job_detail_salary'), jobFeedSalary(item, s)),
    (Icons.groups_outlined, s.t('job_age_range'),
        v == null || (v.ageMin == null && v.ageMax == null) ? null : '${v.ageMin ?? ''}–${v.ageMax ?? ''}'),
    (Icons.schedule, s.t('job_detail_schedule'),
        schedules.isEmpty ? null : [for (final k in schedules) s.t('job_sch_$k')].join(', ')),
    (Icons.notes, s.t('job_detail_extra'), note),
  ];
}

/// SmartMatch against my driver profile (a vacancy) / the best of my active
/// vacancies (a driver), and the vacancy it was compared with.
(JobMatch?, JobVacancy?) jobItemMatch(JobFeedItem item, {required JobSeeker? myProfile, required List<JobVacancy> myVacancies}) {
  final v = item.vacancy;
  if (v != null) return myProfile == null ? (null, null) : (matchJob(myProfile, v), v);
  JobMatch? match;
  JobVacancy? against;
  for (final mv in myVacancies.where((x) => x.isActive)) {
    final m = matchJob(item.seeker!, mv);
    if (match == null || (m.percent ?? -1) > (match.percent ?? -1)) {
      match = m;
      against = mv;
    }
  }
  return (match, against);
}

Future<String?> _askMessage(BuildContext context, AppStrings s, String title) {
  final c = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        key: const ValueKey('job-apply-message'),
        controller: c,
        maxLength: 1000,
        minLines: 2,
        maxLines: 5,
        decoration: InputDecoration(hintText: s.t('job_apply_message_hint')),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(s.t('common_cancel'))),
        FilledButton(
          key: const ValueKey('job-apply-send'),
          onPressed: () => Navigator.of(ctx).pop(c.text.trim()),
          child: Text(s.t('job_apply_send')),
        ),
      ],
    ),
  );
}

/// "Müraciət et" / "İş təklif et": the message is asked first, then sent.
Future<void> sendJobApplication(BuildContext context, WidgetRef ref, AppStrings s,
    {required String vacancyId, String? seekerId, required String title}) async {
  final msg = await _askMessage(context, s, title);
  if (msg == null || !context.mounted) return;
  try {
    await ref.read(jobsRepositoryProvider).sendApplication(vacancyId, seekerId: seekerId, message: msg.isEmpty ? null : msg);
    ref.invalidate(myApplicationsProvider);
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('job_apply_sent'))));
  } catch (e) {
    final t = '$e';
    final key = t.contains('vacancy_closed')
        ? 'job_apply_err_closed'
        : t.contains('seeker_not_found')
            ? 'job_apply_err_seeker'
            : (e is JobsNotReady ? 'job_not_ready' : 'job_save_failed');
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t(key))));
  }
}

/// "İş təklif et" to a driver: with several vacancies one is picked first.
Future<void> offerJob(BuildContext context, WidgetRef ref, AppStrings s, String seekerId, List<JobVacancy> mine) async {
  final specs = ref.read(jobSpecialtiesProvider).valueOrNull ?? kJobSpecialties;
  JobVacancy? v = mine.length == 1 ? mine.first : null;
  v ??= await showModalBottomSheet<JobVacancy>(
    context: context,
    useSafeArea: true,
    builder: (ctx) => SafeArea(
      child: ListView(shrinkWrap: true, children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(s.t('job_offer_pick'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.text)),
        ),
        for (final x in mine)
          ListTile(
            key: ValueKey('job-offer-pick-${x.id}'),
            leading: Icon(Icons.work_outline, color: AppColors.accent),
            title: Text(jobFeedTitle(s, JobFeedItem.vacancy(x), specs)),
            subtitle: Text(x.companyName),
            onTap: () => Navigator.of(ctx).pop(x),
          ),
      ]),
    ),
  );
  if (v == null || !context.mounted) return;
  await sendJobApplication(context, ref, s, vacancyId: v.id, seekerId: seekerId, title: s.t('job_offer_btn'));
}

/// "Müraciət et": without a driver profile the form opens first.
Future<void> applyToJob(BuildContext context, WidgetRef ref, AppStrings s, String vacancyId, {required bool hasProfile}) async {
  if (!hasProfile) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('job_need_profile'))));
    context.pushOnce('/jobs/profile');
    return;
  }
  await sendJobApplication(context, ref, s, vacancyId: vacancyId, title: s.t('job_apply_btn'));
}

/// What stands on an ad's page: the open application / offer (its status),
/// and the button — apply ([offer] null) or offer with one of [offer].
({JobApplication? open, bool button, List<JobVacancy>? offer}) jobApplyState(
    JobFeedItem it, String me, List<JobApplication> apps, List<JobVacancy> myVacancies) {
  if (it.isVacancy) {
    final existing = jobApplicationFor(apps, vacancyId: it.id, seekerId: me);
    return (open: existing != null && existing.isOpen ? existing : null, button: existing == null || existing.isFinal, offer: null);
  }
  final open = [for (final a in apps) if (a.seekerId == it.id && a.employerId == me && a.isOpen) a];
  final free = [for (final v in myVacancies) if (v.isActive && !open.any((a) => a.vacancyId == v.id)) v];
  return (open: open.firstOrNull, button: free.isNotEmpty, offer: free);
}

class _Body extends ConsumerWidget {
  final JobFeedItem item;
  final AppStrings s;
  const _Body({required this.item, required this.s});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(currentLocaleProvider).languageCode;
    final specs = ref.watch(jobSpecialtiesProvider).valueOrNull ?? kJobSpecialties;
    final skills = ref.watch(jobSkillsProvider).valueOrNull ?? kJobSkills;
    final me = ref.watch(currentUserIdProvider);
    final isAdmin = ref.watch(currentUserProvider)?.role == 'admin';
    final own = item.ownerId == me;
    final c = item.isVacancy ? AppColors.accent : AppColors.blue;
    final v = item.vacancy, p = item.seeker;
    final rows = jobItemRows(item, s, lang, specs, skills);

    // SmartMatch against my side.
    final (match, against) = own
        ? (null, null)
        : jobItemMatch(item,
            myProfile: v == null ? null : ref.watch(myJobProfileProvider).valueOrNull,
            myVacancies: v != null ? const [] : ref.watch(myVacanciesProvider).valueOrNull ?? const []);

    final name = v?.companyName ?? p!.fullName;
    final avatar = v?.avatarUrl ?? p?.avatarUrl;
    final initials = name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase();
    Widget section(String title, List<Widget> children, {Key? key}) => Container(
          key: key,
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.line),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.text)),
            const SizedBox(height: 8),
            ...children,
          ]),
        );

    return LayoutBuilder(builder: (context, box) {
      final side = box.maxWidth > 820 ? (box.maxWidth - 780) / 2 : 16.0;
      return ListView(padding: EdgeInsets.fromLTRB(side, 14, side, 32), children: [
        Row(children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(color: c.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(15)),
            child: Icon(item.isVacancy ? Icons.work : Icons.local_shipping, color: c, size: 28),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(jobFeedTitle(s, item, specs),
                key: const ValueKey('job-item-title'),
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: AppColors.text)),
          ),
          if (match != null) MatchBadge(percent: match.percent, s: s),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          UserAvatar(imageUrl: avatar, initials: initials, radius: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(name,
                maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, color: AppColors.text)),
          ),
        ]),
        if ((v?.isHidden ?? p!.isHidden))
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(s.t('job_hidden_badge'), style: TextStyle(color: AppColors.danger)),
          ),
        const SizedBox(height: 14),
        section(s.t('job_detail_info'), key: const ValueKey('job-item-info'), [
          for (final r in rows)
            if (r.$3 != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(r.$1, size: 19, color: AppColors.textSoft),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text.rich(TextSpan(children: [
                      TextSpan(text: '${r.$2}: ', style: TextStyle(color: AppColors.textSoft)),
                      TextSpan(text: r.$3, style: TextStyle(color: AppColors.text)),
                    ])),
                  ),
                ]),
              ),
        ]),
        if (own)
          section(s.t('job_detail_own'), [
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                key: const ValueKey('job-item-edit'),
                style: FilledButton.styleFrom(backgroundColor: c),
                onPressed: () => context.pushOnce(item.isVacancy ? '/jobs/vacancy/${item.id}' : '/jobs/profile'),
                icon: const Icon(Icons.edit_outlined),
                label: Text(item.isVacancy ? s.t('job_vacancy_edit') : s.t('job_profile_edit')),
              ),
            ),
          ])
        else ...[
          JobApplyBlock(item: item, s: s),
          section(s.t('job_detail_contact'), key: const ValueKey('job-item-contact'), [
            JobContactActions(
                userId: item.ownerId, phone: v?.phone ?? p?.phone, whatsapp: v?.whatsapp ?? p!.whatsapp, s: s, color: c),
            const SizedBox(height: 6),
            Text(s.t('job_detail_contact_hint'), style: TextStyle(fontSize: 12, color: AppColors.textSoft)),
          ]),
        ],
        if (match != null && match.checks.isNotEmpty && against != null)
          section('SmartMatch', key: const ValueKey('job-item-match'), [
            for (final ch in match.checks) CheckLine(check: ch, s: s, label: checkLabel(s, ch, specs, skills, against, lang)),
            const SizedBox(height: 4),
            Text(s.t('job_declared'), style: TextStyle(fontSize: 11.5, color: AppColors.textSoft)),
          ]),
        if (!own) ReportButton(key: const ValueKey('job-item-report'), s: s, onPressed: () => reportJobItem(context, s, item, specs)),
        if (isAdmin)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              key: const ValueKey('job-item-admin'),
              onPressed: () =>
                  setJobAdHidden(context, ref, s, item.isVacancy ? 'vacancy' : 'seeker', item.id, !(v?.isHidden ?? p!.isHidden)),
              icon: Icon((v?.isHidden ?? p!.isHidden) ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 18),
              label: Text((v?.isHidden ?? p!.isHidden) ? s.t('job_show') : s.t('job_hide')),
            ),
          ),
      ]);
    });
  }
}

/// PR 2 (owner, 28.10.2026): "Müraciət et" on a vacancy (a driver with a
/// work profile) and "İş təklif et" on a driver (an employer with an active
/// vacancy). When there already is one, its status and a way to the list.
class JobApplyBlock extends ConsumerStatefulWidget {
  final JobFeedItem item;
  final AppStrings s;
  const JobApplyBlock({super.key, required this.item, required this.s});

  @override
  ConsumerState<JobApplyBlock> createState() => _JobApplyBlockState();
}

class _JobApplyBlockState extends ConsumerState<JobApplyBlock> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() work) async {
    setState(() => _busy = true);
    await work();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s, it = widget.item;
    final me = ref.watch(currentUserIdProvider) ?? '';
    final apps = ref.watch(myApplicationsProvider).valueOrNull ?? const <JobApplication>[];
    final profile = it.isVacancy ? ref.watch(myJobProfileProvider).valueOrNull : null;
    final st = jobApplyState(it, me, apps, it.isVacancy ? const [] : ref.watch(myVacanciesProvider).valueOrNull ?? const []);
    final existing = st.open;
    final offer = st.offer;
    final button = !st.button
        ? null
        : FilledButton.icon(
            key: ValueKey(offer == null ? 'job-apply' : 'job-offer'),
            style: FilledButton.styleFrom(
                backgroundColor: offer == null ? AppColors.accent : AppColors.blue, minimumSize: const Size.fromHeight(50)),
            onPressed: _busy
                ? null
                : () => _run(() => offer == null
                    ? applyToJob(context, ref, s, it.id, hasProfile: profile != null)
                    : offerJob(context, ref, s, it.id, offer)),
            icon: Icon(offer == null ? Icons.send_rounded : Icons.handshake_outlined),
            label: Text(s.t(offer == null ? 'job_apply_btn' : 'job_offer_btn')),
          );
    if (button == null && existing == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (existing != null)
          InkWell(
            key: const ValueKey('job-apply-status'),
            onTap: () => context.pushOnce('/jobs/applications'),
            child: Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: AppColors.blue.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(children: [
                Icon(Icons.assignment_turned_in_outlined, color: AppColors.blue),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('${s.t('job_app_status')}: ${s.t('job_app_st_${existing.status}')}',
                      style: TextStyle(color: AppColors.text)),
                ),
                Icon(Icons.chevron_right, color: AppColors.textSoft),
              ]),
            ),
          ),
        if (button != null) button,
      ]),
    );
  }
}
