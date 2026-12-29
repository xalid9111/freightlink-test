import 'package:flutter/widgets.dart';

import '../../core/localization/app_strings.dart';
import '../cargo/presentation/browser_loads/browser_part.dart';
import '../jobs/domain/job_applications.dart';
import '../jobs/domain/job_feed.dart';
import 'jobs_data.dart';
import 'jobs_page.dart' deferred as jobs;

// İş Mərkəzi scrolled by the phone's own browser (owner, 28.12.2026). Only
// this file imports the part — a deferred part counts as loaded only for the
// file that loaded it.

void warmBrowserJobs() => BrowserPart.warm('jobs', jobs.loadLibrary);

Widget _part(WidgetBuilder builder) => BrowserPart(name: 'jobs', load: jobs.loadLibrary, builder: builder);

Widget browserJobHome(JobHomeData data) => _part((_) => jobs.BrowserJobHome(data: data));

Widget browserJobMine(AppStrings s) => _part((_) => jobs.BrowserJobMine(s: s));

Widget browserJobResults(JobResultsData data) => _part((_) => jobs.BrowserJobResults(data: data));

Widget browserJobItem(JobFeedItem item, AppStrings s) => _part((_) => jobs.BrowserJobItem(item: item, s: s));

Widget browserJobApplications({required List<JobApplication> apps, required String uid, required AppStrings s, required String peopleKey}) =>
    _part((_) => jobs.BrowserJobApplications(apps: apps, uid: uid, s: s, peopleKey: peopleKey));

Widget browserJobNotices({required List<JobNotice> notices, required AppStrings s, required String lang}) =>
    _part((_) => jobs.BrowserJobNotices(notices: notices, s: s, lang: lang));
