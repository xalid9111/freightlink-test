import 'core/widgets/status_room.dart';
import 'core/widgets/whole_pixel_scroll.dart';
import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'core/auth/session_guard.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/autofix/autofix.dart';
import 'core/brand/site_logos.dart';
import 'core/brand/startup_animations.dart';
import 'core/auth/auth_link_notice.dart';
import 'core/config/supabase_config.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/flag_font.dart';
import 'core/theme/night_preview_badge.dart';
import 'core/theme/theme_mode.dart';
import 'core/theme/ui_scale.dart';
import 'core/layout/desktop_layout.dart' show kDesktopMinWidth;
import 'core/layout/desktop_preview.dart';
import 'core/constants/app_constants.dart';
import 'core/localization/app_localization_delegates.dart';
import 'core/localization/locale_controller.dart';
import 'core/localization/localization_service.dart';
import 'core/site/site_access.dart';
import 'features/cargo/presentation/providers/category_providers.dart';
import 'core/config/env.dart';
import 'core/startup/app_restart_scope.dart';
import 'core/startup/splash.dart';
import 'core/widgets/page_hero.dart';
import 'features/cargo/data/cargo_feed_prefetch.dart';
import 'features/cargo/data/cargo_repository_impl.dart';
import 'features/cargo/presentation/first_screen_pictures.dart';
import 'core/startup/startup_steps.dart';
import 'core/perf/scroll_perf.dart';
import 'core/perf/startup_meter.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Açılış ölçən (owner, 07.12.2026): every step of the start is timed.
  StartupMeter.mark('dart');
  // AutoFix: error tracking + safe recovery (lib/core/autofix).
  AutoFix.instance.install();
  // iPhone Safari / Home Screen apps have a small memory budget: keep the
  // decoded-image cache smaller than Flutter's default (100 MB).
  if (kIsWeb) {
    PaintingBinding.instance.imageCache
      ..maximumSizeBytes = 48 << 20
      ..maximumSize = 300;
  }

  // Faster start (owner, 08.11.2026): the independent steps below run at
  // the same time instead of one after another; runApp() still waits for
  // everything the first screen uses (colours, texts, date names, saved
  // choices), so the first screen looks exactly as before.

  // 1. Environment. The web release / CI build has it from --dart-define;
  // only other builds read the bundled .env (a missing .env must never
  // kill app boot).
  final env = Env.definedAtBuild ? Future<void>.sync(() => dotenv.testLoad()) : _loadDotEnv();

  // 2. Supabase (auth, database, storage, realtime) — after the env.
  final supabaseReady = env.then((_) => SupabaseConfig.initialize());

  // 3. Texts: the saved / device language, Azerbaijani and English before
  // the first screen; the other languages after it (LocaleCatalog).
  final prefs = _prefs();
  final texts = prefs.then((p) => LocalizationService.loadStartup(_startLocale(p)));

  // 4. Date names for every locale (az/tr/ru/en … months and weekdays) —
  // without this `DateFormat` silently falls back to English.
  final dates = initializeDateFormatting();

  // 5. Day / night colours (the server's night palette is waited for only
  // on a device's very first start), display size, desktop preview and the
  // load type last chosen on the Loads page.
  final local = Future.wait([
    loadSavedTheme(serverReady: supabaseReady),
    loadSavedUiScale(),
    loadSavedDesktopPreview(),
    loadCargoCategoryPrefs(),
    // The page banners of the last visit (shown at once, PageHeroMemory).
    PageHeroMemory.load(),
  ]);

  // Flags font: its download starts now, in the background (never waited
  // for). Started after the first screen, the Yüklər cards drew their flags
  // before it was there and the engine fetched Google's whole emoji font
  // (692 KB + 2 more fonts) as well — downloaded and read twice, a freeze
  // (performance, 15.12.2026).
  unawaited(loadFlagFont());

  // 6. Yüklər: the open-loads request leaves now (it waits for the network
  // while the rest starts); the page takes this answer (CargoFeedPrefetch).
  await supabaseReady;
  // A sign-out the user did not ask for (another window, a refused refresh):
  // the sign-in is offered back once and the reason goes to AutoFix.
  SessionGuard.start(SupabaseConfig.client.auth);
  if (CargoFeedPrefetch.opensOnLoads(Uri.base)) {
    CargoFeedPrefetch.start(CargoRepositoryImpl(), SupabaseConfig.client.auth.currentUser?.id);
  }

  final catalog = LocaleCatalog(await texts);
  await dates;
  await local;

  // Stage 2 (owner, 16.11.2026): opened on Yüklər, the rest starts after the
  // first screen, one group at a time (core/startup/startup_steps.dart).
  StartupSteps.start(stagger: CargoFeedPrefetch.opensOnLoads(Uri.base));

  StartupMeter.mark('runApp');
  runApp(
    AppRestartScope(
      beforeRestart: loadSavedTheme,
      builder: (location) => ProviderScope(
        observers: [AutoFixObserver()],
        overrides: [localeCatalogProvider.overrideWith((ref) => catalog)],
        child: FreightLinkApp(openAt: location),
      ),
    ),
  );
  // TIR Bazarı / TIRPark / Servislər / Mağazalar: their banner request leaves
  // right away, while the first screen is being drawn, not after it
  // (pageHeroProvider takes the answer).
  PageHeroPrefetch.start(PageHeroRepository(), Uri.base);
  // The Baş admin's logos (Admin → Loqolar, SQL 0124): read once, in the
  // background; until then (and offline) the built-in logo shows.
  final siteLogos = SiteLogos.load();
  unawaited(siteLogos);
  WidgetsBinding.instance.addPostFrameCallback((_) {
    // The logo of index.html goes away only now: the first screen is drawn.
    // Yüklər on a phone (owner, 22.12.2026: a soft opening): once its own
    // pictures are drawn too, but never past FirstScreenPictures.leaveBy.
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final phone = view.physicalSize.width / view.devicePixelRatio < kDesktopMinWidth;
    if (kIsWeb && phone && CargoFeedPrefetch.opensOnLoads(Uri.base)) {
      unawaited(FirstScreenPictures.ready(logos: siteLogos).whenComplete(hideStartupSplash));
    } else {
      hideStartupSplash();
    }
    StartupMeter.mark('frame');
    if (kIsWeb) unawaited(StartupAnimations.load());
    // The other languages, a little later (the first screen's own requests
    // go first on a slow network).
    Future.delayed(const Duration(seconds: 3), catalog.loadRest);
    // TIR Bazarı's part, quietly, after start-up step 3 and only while the
    // screen is not touched (DeferredPage.preloadWhenIdle).
    if (kIsWeb) unawaited(preloadMarketPart());
  });
}

Future<void> _loadDotEnv() async {
  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {
    // No bundled .env — config comes from compile-time dart-defines.
  }
}

Future<SharedPreferences?> _prefs() async {
  try {
    return await SharedPreferences.getInstance();
  } catch (_) {
    return null;
  }
}

/// The language the first screen will show: the one saved on this device,
/// else the browser's (as LocaleController decides).
Locale? _startLocale(SharedPreferences? prefs) {
  final saved = prefs == null ? null : LocalizationService.supported(savedLocaleCode(prefs));
  return saved ?? LocalizationService.supported(WidgetsBinding.instance.platformDispatcher.locale.languageCode);
}

class FreightLinkApp extends ConsumerWidget {
  /// Phone apps only: the page to go back to after a day / night change.
  final String? openAt;
  const FreightLinkApp({super.key, this.openAt});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    AppRestartScope.attach(router, openAt);
    final locale = ref.watch(currentLocaleProvider);
    final uiScale = ref.watch(uiScaleProvider);
    final desktopPreview = ref.watch(desktopPreviewProvider);
    AutoFix.instance.attachRouter(router);
    AutoFix.instance.attachContainer(ProviderScope.containerOf(context, listen: false));
    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      // Night = the approved dark design; day = chosen in Settings.
      theme: themeForUiScale(AppTheme.current, uiScale),
      darkTheme: themeForUiScale(AppTheme.current, uiScale),
      themeMode: AppColors.isDay ? ThemeMode.light : ThemeMode.dark,
      // Flutter web writes this colour into <meta name="theme-color"> (the
      // iPhone's status bar / app switcher strip). Without it the theme's
      // primaryColor (#141218) overwrote the page ground — the dark strip
      // over the clock (owner, 03.12.2026, Home Screen app).
      color: AppColors.background,
      // Lists move by whole pixels: texts no longer tremble against their
      // cards while scrolling (owner, 27.12.2026).
      scrollBehavior: const WholePixelScrollBehavior(),
      routerConfig: router,
      // Site closed (0068): only admins see the app, others the notice.
      // An admin's try-out of night colours shows a "Bitir" pill (0076).
      scaffoldMessengerKey: appMessengerKey,
      // Scroll smoothness meter + poor-scroll reports (owner, 16.11.2026).
      builder: (context, child) => ScrollPerfScope(
          // No edge strips any more (owner, 03.12.2026: "o əlavələri götür …
          // arxa fon tək rəng"): the app runs to the bottom edge instead.
          child: StatusRoom(child: AuthLinkNotice(
          router: router,
          child: NightPreviewBadge(
              child: SiteGate(child: applyDesktopPreview(context, desktopPreview, applyUiScale(context, uiScale, child))))))),
      locale: locale,
      // Only the app's six languages (owner, 10.12.2026): the same texts and
      // formats as Flutter's Global*Localizations, without its ~80 others.
      localizationsDelegates: AppLocalizationDelegates.delegates,
      supportedLocales: LocalizationService.supportedLocales,
    );
  }
}
