import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../browser_pages/pages_part.dart' show browserPagesOn;
import '../cargo/presentation/browser_loads/browser_part.dart';
import 'adbiz_data.dart';
import 'adbiz_page.dart' deferred as page;

// UTEP Reklam scrolled by the phone's own browser (owner, 28.12.2026). Only
// this file imports the part — a deferred part counts as loaded only for the
// file that loaded it.

bool _warmed = false;

/// Read ahead from Profil by those who have a UTEP row there; once.
void warmBrowserAdbiz() {
  if (_warmed) return;
  _warmed = true;
  BrowserPart.warm('adbiz', page.loadLibrary);
}

Widget _part(WidgetBuilder builder) => BrowserPart(name: 'adbiz', load: page.loadLibrary, builder: builder);

/// Two columns side by side (a wide screen) stay the classic page.
bool browserAdbizOn(BuildContext context, WidgetRef ref) => browserPagesOn(context, ref) && MediaQuery.sizeOf(context).width < 900;

Widget browserAdbizKassa(AdbKassaData data) => _part((_) => page.BrowserAdbizKassa(data: data));

Widget browserAdbizAccount(AdbMyAccountData data) => _part((_) => page.BrowserAdbizAccount(data: data));

Widget browserAdbizAdmin(AdbAdminData data) => _part((_) => page.BrowserAdbizAdmin(data: data));

Widget browserAdbizCompany(AdbCompanyData data, AdbDebtsView debts) => _part((_) => page.BrowserAdbizCompany(data: data, debts: debts));

/// [view]: the same page (its scroll place) while another day is shown.
Widget browserAdbizNotebook(AdbNotebookData data, AdbDayParts? day, {GlobalKey? view}) =>
    _part((_) => page.BrowserAdbizNotebook(key: view, data: data, day: day));
