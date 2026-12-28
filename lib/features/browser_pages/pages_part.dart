import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../core/layout/desktop_layout.dart';
import '../../core/localization/app_strings.dart';
import '../../models/service_models.dart';
import '../cargo/presentation/browser_loads/browser_loads_switch.dart';
import '../cargo/presentation/browser_loads/browser_part.dart';
import '../market/domain/market_models.dart';
import '../tirpark/domain/tir_park.dart';
import 'pages.dart' deferred as browser;
import 'user_page_data.dart';

// Elanlarım, a person's page, a service / shop page and a TIR park page
// scrolled by the phone's own browser (owner, 28.12.2026): one part file. Only
// this file imports it — a deferred part counts as loaded only for the file
// that loaded it.

/// Behind the admin's trial switch, on the phone only.
bool browserPagesOn(BuildContext context, WidgetRef ref) => !isDesktopLayout(context) && ref.watch(browserLoadsOnProvider);

/// Reads the part ahead (BrowserPart.warm).
void warmBrowserPages() => BrowserPart.warm('pages', browser.loadLibrary);

Widget _part(WidgetBuilder builder) => BrowserPart(name: 'pages', load: browser.loadLibrary, builder: builder);

Widget browserMyAds({
  required AppStrings strings,
  required AsyncValue<List<MarketListing>> ads,
  required VoidCallback onNew,
  required Future<void> Function() onRefresh,
}) =>
    _part((_) => browser.BrowserMyAds(strings: strings, ads: ads, onNew: onNew, onRefresh: onRefresh));

Widget browserUserPage(UserPageData data) => _part((_) => browser.BrowserUserPage(data: data));

Widget browserServicePage({
  required ServiceProvider p,
  required bool isOwner,
  required bool write,
  required List<ServiceCategory> categories,
  required Future<void> Function() onRefresh,
}) =>
    _part((_) => browser.BrowserServicePage(p: p, isOwner: isOwner, write: write, categories: categories, onRefresh: onRefresh));

Widget browserParkPage({
  required AppStrings strings,
  required TirPark park,
  required LatLng? here,
  required bool canEdit,
  required bool busy,
  required bool manager,
  required bool isAdmin,
  required String? me,
  required AsyncValue<List<TirParkReview>> reviews,
  required VoidCallback onWrite,
  required VoidCallback onAddPhoto,
  required ValueChanged<int> onPhotoMenu,
  required ValueChanged<TirParkReview> onDelete,
}) =>
    _part((_) => browser.BrowserParkPage(
          strings: strings,
          park: park,
          here: here,
          canEdit: canEdit,
          busy: busy,
          manager: manager,
          isAdmin: isAdmin,
          me: me,
          reviews: reviews,
          onWrite: onWrite,
          onAddPhoto: onAddPhoto,
          onPhotoMenu: onPhotoMenu,
          onDelete: onDelete,
        ));
