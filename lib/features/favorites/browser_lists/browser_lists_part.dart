import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/layout/desktop_layout.dart';
import '../../../core/localization/app_strings.dart';
import '../../cargo/presentation/browser_loads/browser_loads_switch.dart';
import '../../cargo/presentation/browser_loads/browser_part.dart';
import '../../notices/notices.dart' show AppNotice;
import '../favorites.dart' show FavKey, FavTab;
import 'browser_lists_page.dart' deferred as browser;

// Bəyəndiklərim's and Bildirişlər's lists scrolled by the phone's own browser
// (owner, 28.12.2026): one part file. Only this file imports it — a deferred
// part counts as loaded only for the file that loaded it.

/// Behind the admin's trial switch, on the phone only.
bool browserListsOn(BuildContext context, WidgetRef ref) => !isDesktopLayout(context) && ref.watch(browserLoadsOnProvider);

/// Reads the part ahead (BrowserPart.warm).
void warmBrowserListsPage() => BrowserPart.warm('lists', browser.loadLibrary);

Widget browserFavoritesTab({required AppStrings strings, required FavTab tab, List<FavKey> items = const []}) => BrowserPart(
      name: 'lists',
      load: browser.loadLibrary,
      builder: (_) => browser.BrowserFavoritesTab(strings: strings, tab: tab, items: items),
    );

Widget browserNoticesList({
  required AppStrings strings,
  required String lang,
  required AsyncValue<List<AppNotice>> notices,
  required Set<String> answering,
  required ValueChanged<AppNotice> onOpen,
  required void Function(AppNotice n, bool accept) onAnswer,
}) =>
    BrowserPart(
      name: 'lists',
      load: browser.loadLibrary,
      builder: (_) => browser.BrowserNoticesList(
        strings: strings,
        lang: lang,
        notices: notices,
        answering: answering,
        onOpen: onOpen,
        onAnswer: onAnswer,
      ),
    );
