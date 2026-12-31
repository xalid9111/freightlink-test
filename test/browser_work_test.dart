// Maşınlarım and İş Mərkəzi on pages the phone's own browser scrolls (owner,
// 28.12.2026): an admin's trial behind the same switch as Yüklər.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/features/auth/presentation/providers/auth_providers.dart';
import 'package:freightlink/features/browser_work/fleet_page.dart';
import 'package:freightlink/features/browser_work/jobs_data.dart';
import 'package:freightlink/features/browser_work/jobs_page.dart';
import 'package:freightlink/features/cargo/presentation/browser_loads/browser_view_stub.dart';
import 'package:freightlink/features/fleet/domain/fleet.dart';
import 'package:freightlink/features/jobs/domain/job_applications.dart';
import 'package:freightlink/features/jobs/domain/job_feed.dart';
import 'package:freightlink/features/jobs/domain/job_models.dart';
import 'package:freightlink/features/jobs/presentation/job_item_screen.dart';
import 'package:freightlink/features/jobs/presentation/job_results_screen.dart';
import 'package:freightlink/features/jobs/presentation/jobs_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

String src(String p) => File(p).readAsStringSync();
final az = AppStrings(Map<String, String>.from(jsonDecode(src('assets/i18n/az.json')) as Map));
const bad = '<img src=x onerror=alert(1)>"\'';

final truck = FleetTruck.fromJson(const {'id': 't1', 'owner_id': 'me', 'name': 'Volvo $bad', 'plate': '99-ZB-911', 'driver_name': 'Əli $bad'});
final job = FleetJob.fromJson(const {
  'id': 'j1',
  'truck_id': 't1',
  'start_at': '2026-12-28T10:00:00Z',
  'from_place': 'Bakı $bad',
  'to_place': 'Gəncə',
  'price': 1234,
  'currency': 'AZN',
  'status': 'planned',
});
FleetExpense expense(String id, String status, {String by = 'drv'}) => FleetExpense.fromJson(
    {'id': id, 'truck_id': 't1', 'name': 'Yanacaq $bad', 'amount': 50, 'currency': 'AZN', 'status': status, 'created_by': by, 'created_at': '2026-12-28T10:00:00Z'});

JobVacancy vacancy(String id, String owner, {String? phone, bool active = true}) => JobVacancy(
      id: id,
      ownerId: owner,
      companyName: 'Şirkət $bad',
      specialties: const ['tent'],
      requirements: const {'cat_ce': ReqLevel.must},
      phone: phone,
      whatsapp: true,
      conditions: bad,
      status: active ? 'active' : 'closed',
      updatedAt: DateTime.utc(2026, 12, 28),
    );
JobSeeker seeker(String id, {String? phone}) => JobSeeker(
      userId: id,
      fullName: 'Sürücü $bad',
      specialties: const ['tent'],
      skills: const {'cat_ce': SkillState.yes},
      phone: phone,
      updatedAt: DateTime.utc(2026, 12, 28),
    );
JobApplication application(String id, {required String seeker, required String employer, String status = 'sent', String by = 'seeker'}) =>
    JobApplication.fromJson({
      'id': id,
      'vacancy_id': 'v1',
      'seeker_id': seeker,
      'employer_id': employer,
      'initiated_by': by,
      'status': status,
      'message': bad,
    });

Future<BrowserPageView> show(WidgetTester t, Widget page, {List<JobVacancy> all = const [], List<JobVacancy> mine = const [], JobSeeker? me, List<JobApplication> apps = const []}) async {
  await t.pumpWidget(ProviderScope(
    overrides: [
      currentUserIdProvider.overrideWithValue('me'),
      currentUserProvider.overrideWithValue(null),
      jobVacanciesProvider.overrideWith((ref) async => all),
      jobSeekersProvider.overrideWith((ref) async => [seeker('d1')]),
      myVacanciesProvider.overrideWith((ref) async => mine),
      myJobProfileProvider.overrideWith((ref) async => me),
      myApplicationsProvider.overrideWith((ref) async => apps),
      jobSpecialtiesProvider.overrideWith((ref) async => kJobSpecialties),
      jobSkillsProvider.overrideWith((ref) async => kJobSkills),
      jobPeopleProvider.overrideWith((ref, _) async => const {}),
    ],
    child: MaterialApp(home: Scaffold(body: page)),
  ));
  await t.pump();
  await t.pump();
  return t.widget<BrowserPageView>(find.byType(BrowserPageView));
}

String html(BrowserPageView v) => v.blocks.map((b) => b.html).join('\n');

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Widget truckPage({required bool owner, List<FleetExpense> expenses = const []}) =>
      BrowserFleetTruck(s: az, lang: 'az', truck: truck, jobs: [job], expenses: expenses, owner: owner, me: 'me');

  testWidgets('the owner sees money, menus and yes / no; typed words never become HTML', (t) async {
    final h = html(await show(t, truckPage(owner: true, expenses: [expense('e1', 'pending'), expense('e2', 'approved')])));
    expect(h, isNot(contains('<img src=x')));
    expect(h, contains('&lt;img src=x'));
    expect(h, contains('1 234 AZN'));
    expect(h, contains('data-a="job-menu"'));
    expect('data-a="exp-yes"'.allMatches(h).length, 1); // only the waiting one
    expect('data-a="exp-no"'.allMatches(h).length, 1);
  });

  testWidgets('a driver sees no price, no menu, and opens only his own waiting expense', (t) async {
    final h = html(await show(t, truckPage(owner: false, expenses: [expense('e1', 'pending', by: 'me'), expense('e2', 'approved', by: 'me'), expense('e3', 'pending')])));
    expect(h, isNot(contains('1 234')));
    for (final a in ['job-menu', 'job-add', 'exp-yes', 'exp-no', 'link', 'unlink']) {
      expect(h, isNot(contains('data-a="$a"')), reason: a);
    }
    expect(RegExp('data-a="exp" data-v="([^"]+)"').allMatches(h).map((m) => m[1]), ['e1']);
    expect(h, contains('data-a="exp-add"'));
  });

  testWidgets('an ad: apply, contacts only when a number was given, escaped', (t) async {
    final page = BrowserJobItem(item: JobFeedItem.vacancy(vacancy('v1', 'boss')), s: az);
    var h = html(await show(t, page, me: seeker('me')));
    expect(h, isNot(contains('<img src=x')));
    expect(h, contains('data-a="apply"'));
    expect(h, contains('data-a="msg"'));
    expect(h, contains('data-a="report"'));
    expect(h, isNot(contains('data-a="call"')));
    expect(h, isNot(contains('data-a="wa"')));
    expect(h, contains('SmartMatch'));
    await t.pumpWidget(const SizedBox());
    h = html(await show(t, BrowserJobItem(item: JobFeedItem.vacancy(vacancy('v1', 'boss', phone: '+994501112233')), s: az)));
    expect(h, contains('data-a="call"'));
    expect(h, contains('data-a="wa"'));
    expect(h, isNot(contains('994501112233')));
    await t.pumpWidget(const SizedBox());
    // One's own ad: only the edit button.
    h = html(await show(t, BrowserJobItem(item: JobFeedItem.vacancy(vacancy('v1', 'me')), s: az)));
    expect(h, contains('data-v="/jobs/vacancy/v1"'));
    for (final a in ['apply', 'msg', 'hide', 'report']) {
      expect(h, isNot(contains('data-a="$a"')), reason: a);
    }
  });

  test('apply / offer: once per vacancy, again only after the end', () {
    final v = JobFeedItem.vacancy(vacancy('v1', 'boss')), d = JobFeedItem.seeker(seeker('d1'));
    expect(jobApplyState(v, 'me', const [], const []).button, isTrue);
    final open = jobApplyState(v, 'me', [application('a', seeker: 'me', employer: 'boss')], const []);
    expect(open.button, isFalse);
    expect(open.open?.id, 'a');
    final ended = jobApplyState(v, 'me', [application('a', seeker: 'me', employer: 'boss', status: 'rejected')], const []);
    expect((ended.button, ended.open), (true, null));
    // A driver: an active vacancy of mine without an open offer.
    expect(jobApplyState(d, 'me', const [], const []).button, isFalse);
    expect(jobApplyState(d, 'me', const [], [vacancy('v1', 'me', active: false)]).button, isFalse);
    final two = jobApplyState(d, 'me', [application('a', seeker: 'd1', employer: 'me', by: 'employer')], [vacancy('v1', 'me'), vacancy('v2', 'me')]);
    expect(two.offer!.map((x) => x.id), ['v2']);
    expect(two.open?.id, 'a');
  });

  testWidgets('results: two ads of one employer call each its own number', (t) async {
    final r = [
      jobVacancyResult(vacancy('a', 'boss', phone: '+994501112233'), null, az, 'az', kJobSpecialties, kJobSkills),
      jobVacancyResult(vacancy('b', 'boss'), null, az, 'az', kJobSpecialties, kJobSkills),
    ];
    final h = html(await show(t, BrowserJobResults(data: JobResultsData(s: az, hint: null, pick: const [], picked: null, onPick: (_) {}, results: r))));
    expect(RegExp('data-a="call" data-v="([^"]+)"').allMatches(h).map((m) => m[1]), ['job-vacancy-a']);
    expect(h, isNot(contains('<img src=x')));
    expect(h, isNot(contains('data-a="hide"'))); // admins only
  });

  testWidgets('my ads: switches show the state, closing ones ask through the shared code', (t) async {
    final h = html(await show(t, BrowserJobMine(s: az), mine: [vacancy('v1', 'me'), vacancy('v2', 'me', active: false)], me: seeker('me')));
    expect(RegExp('aria-pressed="(true|false)"').allMatches(h).map((m) => m[1]), ['true', 'true', 'false']);
    expect('data-a="delete"'.allMatches(h).length, 2);
    expect(h, isNot(contains('<img src=x')));
  });

  testWidgets('applications: only the steps the rules allow', (t) async {
    final apps = [application('a1', seeker: 'x', employer: 'me'), application('a2', seeker: 'me', employer: 'boss', status: 'closed')];
    final v = await show(t, BrowserJobApplications(apps: apps, uid: 'me', s: az, peopleKey: 'boss,x'));
    for (final (i, a) in apps.indexed) {
      final h = v.blocks[i].html;
      expect({for (final m in RegExp('data-a="act-([a-z]+)"').allMatches(h)) m[1]}, {for (final x in a.actionsFor('me')) x.name});
      expect(h.contains('data-a="msg"'), a.isOpen);
      expect(h, isNot(contains('<img src=x')));
    }
  });

  test('only behind the switch, one importer per part, the classic pages stay', () {
    final lib = [for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) if (f.path.endsWith('.dart')) f];
    for (final (page, part) in [('fleet_page.dart', 'work_part.dart'), ('jobs_page.dart', 'jobs_part.dart')]) {
      final users = [for (final f in lib) if (f.readAsStringSync().contains(RegExp("import '[^']*$page'"))) f.path];
      expect(users, ['lib/features/browser_work/$part']);
      expect(src(users.single), contains("import '$page' deferred as"));
    }
    for (final (file, calls) in [
      ('lib/features/fleet/presentation/fleet_screen.dart', 1),
      ('lib/features/fleet/presentation/fleet_truck_screen.dart', 1),
      ('lib/features/jobs/presentation/job_center_screen.dart', 2),
      ('lib/features/jobs/presentation/job_results_screen.dart', 2),
      ('lib/features/jobs/presentation/job_item_screen.dart', 1),
      ('lib/features/jobs/presentation/job_applications_screen.dart', 2),
    ]) {
      expect('browserPagesOn(context, ref)'.allMatches(src(file)).length, calls, reason: file);
      expect(src(file), contains('ListView'), reason: file);
    }
  });
}
