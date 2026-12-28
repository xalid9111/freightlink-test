import 'package:flutter/material.dart';

import '../../core/localization/app_strings.dart';
import '../jobs/domain/job_feed.dart';
import '../jobs/domain/job_models.dart';
import '../jobs/presentation/job_results_screen.dart' show JobResult;

/// What the classic İş Mərkəzi home gives its browser-scrolled twin.
class JobHomeData {
  final AppStrings s;
  final JobFeedKind kind;
  final JobFeedRoles roles;
  final JobFeedFilter filter, feedFilter;
  final int limit;
  final ValueChanged<JobFeedKind> onTab;
  final VoidCallback onAll, onReset;
  final VoidCallback? onMore;
  const JobHomeData({
    required this.s,
    required this.kind,
    required this.roles,
    required this.filter,
    required this.feedFilter,
    required this.limit,
    required this.onTab,
    required this.onAll,
    required this.onReset,
    required this.onMore,
  });
}

/// One tab of "Uyğun / Bütün sürücülər (işlər)".
class JobResultsData {
  final AppStrings s;
  final ({String text, String button, String route, Color color})? hint;
  final List<JobVacancy> pick;
  final JobVacancy? picked;
  final ValueChanged<String> onPick;
  final List<JobResult> results;
  const JobResultsData({
    required this.s,
    required this.hint,
    required this.pick,
    required this.picked,
    required this.onPick,
    required this.results,
  });
}
