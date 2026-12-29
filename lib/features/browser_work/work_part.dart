import 'package:flutter/widgets.dart';

import '../../core/localization/app_strings.dart';
import '../cargo/presentation/browser_loads/browser_part.dart';
import '../fleet/domain/fleet.dart';
import 'fleet_page.dart' deferred as fleet;
import 'work_data.dart';

// Maşınlarım scrolled by the phone's own browser (owner,
// 28.12.2026). Only this file imports the part — a deferred part counts as
// loaded only for the file that loaded it.

void warmBrowserFleet() => BrowserPart.warm('fleet', fleet.loadLibrary);

Widget _fleet(WidgetBuilder builder) => BrowserPart(name: 'fleet', load: fleet.loadLibrary, builder: builder);

Widget browserFleet(FleetPageData data) => _fleet((_) => fleet.BrowserFleet(data: data));

Widget browserFleetTruck({
  required AppStrings s,
  required String lang,
  required FleetTruck truck,
  required List<FleetJob> jobs,
  required List<FleetExpense> expenses,
  required bool owner,
  required String? me,
}) =>
    _fleet((_) => fleet.BrowserFleetTruck(s: s, lang: lang, truck: truck, jobs: jobs, expenses: expenses, owner: owner, me: me));
