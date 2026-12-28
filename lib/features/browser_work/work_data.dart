import 'package:flutter/foundation.dart';

import '../../core/localization/app_strings.dart';
import '../fleet/domain/fleet.dart';
import '../fleet/presentation/fleet_providers.dart' show FleetData;
import '../fleet/presentation/fleet_screen.dart' show FleetFilter;

/// What "Maşınlarım" shows and does, as FleetScreen worked it out.
class FleetPageData {
  final AppStrings s;
  final String lang;
  final DateTime now;
  final FleetData data;
  final List<FleetTruck> owned, shown, driven;
  final int busy;
  final List<FleetJob> ownJobs, upcoming;
  final List<FleetExpense> ownExpenses;
  final bool plan;
  final FleetFilter filter;
  final ValueChanged<bool> onPlan;
  final ValueChanged<FleetFilter> onFilter;
  final VoidCallback onAdd, onJoin;
  final Future<void> Function() onRefresh;
  const FleetPageData({
    required this.s,
    required this.lang,
    required this.now,
    required this.data,
    required this.owned,
    required this.shown,
    required this.driven,
    required this.busy,
    required this.ownJobs,
    required this.ownExpenses,
    required this.upcoming,
    required this.plan,
    required this.filter,
    required this.onPlan,
    required this.onFilter,
    required this.onAdd,
    required this.onJoin,
    required this.onRefresh,
  });
}
