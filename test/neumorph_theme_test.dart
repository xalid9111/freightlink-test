import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/theme/app_theme.dart';
import 'package:freightlink/core/theme/theme_mode.dart';
import 'package:freightlink/core/widgets/neu_surface.dart';

/// "Neumorf" look (owner, 24.11.2026, SQL 0137): switched on / off by the
/// admin, night and day; off = the app exactly as before.
void main() {
  tearDown(() => AppColors.use(AppPalette.dark));

  test('off = the classic palettes, unchanged', () {
    expect(paletteFor(kThemeNight), same(AppPalette.dark));
    expect(paletteFor(kThemeDay), same(AppPalette.light));
    expect(AppPalette.dark.neumorph, isFalse);
    expect(AppPalette.light.neumorph, isFalse);
  });

  test('on = neumorf at night and by day; it goes before an admin night palette', () {
    expect(paletteFor(kThemeNight, neumorph: true), same(AppPalette.neuDark));
    expect(paletteFor(kThemeDay, neumorph: true), same(AppPalette.neuLight));
    expect(AppPalette.neuDark.isDay, isFalse);
    expect(AppPalette.neuLight.isDay, isTrue);
  });

  test('the classic theme has no neumorf shadows; neumorf has two', () {
    AppColors.use(AppPalette.dark);
    expect(AppColors.neuRaised(), isEmpty);
    final classic = AppTheme.current;
    expect(classic.cardTheme.elevation, 0);
    AppColors.use(AppPalette.neuDark);
    expect(AppColors.neuRaised().length, 2);
    final neu = AppTheme.current;
    expect(neu.cardTheme.elevation, greaterThan(0));
    expect(neu.scaffoldBackgroundColor, const Color(0xFF1C2029));
    AppColors.use(AppPalette.neuLight);
    expect(AppTheme.current.scaffoldBackgroundColor, const Color(0xFFE8EBF0));
  });

  testWidgets('an extended FAB ("Yeni şirkət") keeps its label inside in Neumorf (owner, 27.11.2026)', (t) async {
    for (final p in [AppPalette.neuDark, AppPalette.neuLight]) {
      AppColors.use(p);
      expect(AppTheme.current.floatingActionButtonTheme.shape, isA<StadiumBorder>());
      await t.pumpWidget(MaterialApp(
        key: UniqueKey(),
        theme: AppTheme.current,
        home: Scaffold(
          floatingActionButton: FloatingActionButton.extended(
              key: const ValueKey('fab'), onPressed: () {}, icon: const Icon(Icons.add_business_outlined), label: const Text('Yeni şirkət')),
        ),
      ));
      final fab = t.getRect(find.byKey(const ValueKey('fab')));
      final label = t.getRect(find.text('Yeni şirkət'));
      expect(fab.left <= label.left && label.right <= fab.right, isTrue, reason: '$p: the label stays inside the button');
      expect(fab.width, greaterThan(fab.height), reason: 'a capsule, not a circle');
    }
    AppColors.use(AppPalette.dark);
  });

  testWidgets('NeuSurface adds nothing when off', (t) async {
    AppColors.use(AppPalette.dark);
    await t.pumpWidget(const Directionality(textDirection: TextDirection.ltr, child: NeuSurface(child: SizedBox(width: 10, height: 10))));
    expect(find.byKey(const ValueKey('neu-surface')), findsNothing);
    AppColors.use(AppPalette.neuDark);
    await t.pumpWidget(const Directionality(textDirection: TextDirection.ltr, child: NeuSurface(child: SizedBox(width: 11, height: 10))));
    expect(find.byKey(const ValueKey('neu-surface')), findsOneWidget);
  });

  test('wired: admin switch, server, nav, start-up', () {
    final admin = File('lib/features/admin/presentation/admin_design_page.dart').readAsStringSync();
    expect(admin, contains("ValueKey('design-neumorph')"));
    expect(admin, contains('setNeumorphForAll('));
    final sql = File('supabase/migrations/0137_ui_style_neumorph.sql').readAsStringSync();
    expect(sql, contains('perform public._require_admin();'));
    expect(sql, contains('grant execute on function public.ui_style_current() to anon, authenticated;'));
    expect(sql.contains('drop table'), isFalse);
    final nav = File('lib/core/router/floating_nav.dart').readAsStringSync();
    expect(nav, contains("ValueKey('nav-neu-selected')"));
    final mode = File('lib/core/theme/theme_mode.dart').readAsStringSync();
    expect(mode, contains('kNeumorphCheckedKey'), reason: 'later starts never wait for it');
  });

  test('stage 2 (approved picture B): every screen piece has its neumorf form, the classic one kept', () {
    String src(String p) => File(p).readAsStringSync();
    final loads = src('lib/features/cargo/presentation/cargo_marketplace_screen.dart');
    expect(loads, contains('(AppColors.neumorph ? _NeuHero.new : _Hero.new)('));
    expect(loads, contains("ValueKey('neu-map-frame')"), reason: 'the live map kept (B)');
    // Owner's picture, 25.11.2026: İş Mərkəzi on the counters' line on the
    // right, only "Yük əlavə et +" on the map, on its lower right edge.
    final neu = loads.substring(loads.indexOf('class _NeuHero'), loads.indexOf('class _NeuStat'));
    final stats = neu.indexOf("ValueKey('stat-row')");
    final job = neu.indexOf('JobCenterMapButton(strings: strings)');
    final frame = neu.indexOf("ValueKey('neu-map-frame')");
    expect(stats > 0 && stats < job && job < frame, isTrue, reason: 'İş Mərkəzi beside the counters, above the map');
    expect(RegExp('JobCenterMapButton').allMatches(neu).length, 1, reason: 'no İş Mərkəzi on the map');
    expect(neu, contains('Stack(clipBehavior: Clip.none, children: ['));
    expect(neu.indexOf("strings.t('home_add_load')") > frame, isTrue);
    expect(loads, contains("ValueKey('route-search-neu')"));
    expect(loads, contains("key: ValueKey(isFrom ? 'route-from' : 'route-to')"));
    expect(src('lib/features/empty_trucks/presentation/empty_truck_widgets.dart'), contains("ValueKey('loads-section-neu')"));
    expect(src('lib/features/cargo/presentation/widgets/cargo_category_bar.dart'), contains("ValueKey('cat-neu-\$code')"));
    expect(src('lib/features/cargo/presentation/widgets/cargo_picture.dart'), contains("ValueKey('header-circle-neu')"));
    final market = src('lib/features/market/presentation/market_home_screen.dart');
    expect(market, contains('NeuInsetFrame('), reason: 'the banner kept (B)');
    expect(market, contains("ValueKey('mk-search-neu')"));
    expect(src('lib/features/market/presentation/market_card.dart'), contains("ValueKey('mk-feed-neu')"));
    expect(src('lib/features/tirpark/presentation/map_page_header.dart'), contains('neuInsetDecoration(radius: 20)'));
  });

  testWidgets('no shade at the top of the page any more (owner, 25.11.2026)', (t) async {
    Future<bool> shown(AppPalette p) async {
      AppColors.use(p);
      await t.pumpWidget(MediaQuery(
          data: const MediaQueryData(size: Size(390, 844)),
          child: Directionality(textDirection: TextDirection.ltr, child: NeuTopBlend(key: UniqueKey(), child: const SizedBox.expand()))));
      return find.byKey(const ValueKey('neu-top-blend')).evaluate().isNotEmpty;
    }

    expect(await shown(AppPalette.dark), isFalse, reason: 'classic: nothing added');
    expect(await shown(AppPalette.neuLight), isFalse, reason: 'day: the light bar');
    expect(await shown(AppPalette.neuDark), isFalse, reason: 'the shade is gone at night too');
    final index = File('web/index.html').readAsStringSync();
    expect(index, contains('html.neu, html.neu body, html.neu #app-loading { background: #1C2029; }'));
    expect(index, contains("localStorage.getItem('flutter.ui_neumorph_preview')"));
    expect(index, contains('<meta name="apple-mobile-web-app-status-bar-style" content="black">'),
        reason: 'the solid bar stays (a see-through one moved every tap, 24.10.2026)');
  });

  test('İş Mərkəzi and Maşınlarım in Neumorf (owner, 25.11.2026); the classic look kept', () {
    String src(String p) => File(p).readAsStringSync();
    final jobs = src('lib/features/jobs/presentation/job_center_screen.dart');
    expect(jobs, contains("ValueKey('job-neu-header')"));
    expect(jobs, contains("ValueKey('job-tabs-neu')"));
    expect(jobs, contains('appBar: neu\n          ? null\n          : AppBar('), reason: 'the classic AppBar kept');
    expect(RegExp("ValueKey\\('job-filter-top'\\)").allMatches(jobs).length, 2, reason: 'the same filter in both looks');
    expect(src('lib/features/jobs/presentation/job_feed_widgets.dart'), contains('NeuSurface('));
    final fleet = src('lib/features/fleet/presentation/fleet_screen.dart');
    expect(fleet, contains("ValueKey('fl-tabs-neu')"));
    expect(fleet, contains('neuRaisedDecoration(radius: 22, depth: 0.7)'), reason: 'the counters raised');
    expect(fleet, contains('decoration: neu ? neuRaisedDecoration(radius: 20) : BoxDecoration('), reason: 'Ümumi raised');
    expect(fleet, contains('boxShadow: [BoxShadow(color: glow.withValues(alpha: 0.4), blurRadius: kFleetGlowBlur)],'),
        reason: 'the classic glow kept');
  });

  test('the computer in Neumorf (owner approved 27.11.2026); the classic computer look kept', () {
    String src(String p) => File(p).readAsStringSync();
    final side = src('lib/core/router/main_shell.dart');
    expect(side, contains("ValueKey('desk-side-neu')"));
    expect(side, contains('if (AppColors.neumorph) return _neuItem(it, selected);'));
    expect(side, contains("key: ValueKey('desk-nav-\${it.branch}'),"), reason: 'the same keys / taps');
    final desk = src('lib/features/cargo/presentation/cargo_marketplace_desktop.dart');
    expect(desk, contains('? _DeskNeuHero(strings: strings, cargoList: cargoList, loaded: marketplaceAsync.hasValue)'));
    expect(desk, contains(': _DeskHero(strings: strings, cargoList: cargoList, loaded: marketplaceAsync.hasValue)'), reason: 'classic kept');
    expect(desk, contains("ValueKey('desk-neu-map')"), reason: 'the live map in a pressed-in frame');
    expect(desk, contains("ValueKey('desk-route-neu')"));
    expect(desk, contains("ValueKey('desk-neu-rows')"), reason: 'the phone rows as cards');
    expect(desk, contains('CargoTypeTiles(strings: strings, tileHeight: AppColors.neumorph ? 92 : 64)'), reason: 'the real type pictures');
    final neuHero = desk.substring(desk.indexOf('class _DeskNeuHero'), desk.indexOf('/// Big counter pill of the desktop hero'));
    for (final k in ['stat-loads', 'stat-users', 'stat-carriers', 'desk-job-center', 'desk-add-load']) {
      expect(neuHero, contains("ValueKey('$k')"), reason: k);
    }
    expect(neuHero.indexOf("ValueKey('stat-carriers')") < neuHero.indexOf("ValueKey('desk-job-center')"), isTrue,
        reason: 'İş Mərkəzi on the counters\' line, right');
    final market = src('lib/features/market/presentation/market_home_desktop.dart');
    expect(market, contains("ValueKey('desk-mk-banner-neu')"));
    expect(market, contains('decoration: DeskHeaderActions.searchBox(),'));
    expect(src('lib/core/layout/desk_header_actions.dart'), contains('AppColors.neumorph ? neuInsetDecoration(radius: 28) : pill()'));
  });

  test('Profil and Mesajlar in Neumorf (owner approved pictures); the classic look kept', () {
    final prof = File('lib/features/auth/presentation/profile_screen.dart').readAsStringSync();
    expect(prof, contains("ValueKey('pf-neu-stats')"), reason: 'Yüklərim · Maşınlarım · Online, real numbers');
    expect(prof, contains("ValueKey('pf-neu-primary')"), reason: 'Hesabdan çıxış = the orange button');
    expect(prof, contains('primary: true,'));
    expect(prof, contains('if (await confirmSignOut(context, strings))'), reason: 'still asks first');
    final chats = File('lib/features/chat/presentation/conversations_screen.dart').readAsStringSync();
    expect(chats, contains("ValueKey('msg-neu-header')"));
    expect(chats, contains('appBar: neu ? null : AppBar('));
    expect(chats, contains('if (_tab == 0 ? !e.group : (_tab == 1 ? e.group : e.favorite)) e'));
    expect(chats, contains("onTap: () => context.pushOnce('/messages/new-group')"));
  });

  test('the see-through status bar in Neumorf at night for everybody (owner, 30.11.2026); off on a device = solid', () {
    final index = File('web/index.html').readAsStringSync();
    expect(index, contains("localStorage.getItem('flutter.perf_translucent_bar') !== 'false'"));
    expect(index, contains('new MutationObserver(keepCover)'), reason: 'viewport-fit=cover kept (the 24.10.2026 tap shift)');
    expect(index, contains('window.flStatusBarRoom = function'));
    expect(index, contains('viewport-fit=cover'));
    expect(index, contains('<meta name="apple-mobile-web-app-status-bar-style" content="black">'), reason: 'classic / day: solid');
    expect(File('lib/core/perf/scroll_perf.dart').readAsStringSync(), contains("e.key == 'bar' ||"));
    expect(File('lib/core/perf/scroll_perf.dart').readAsStringSync(), contains("'bar': 'perf_translucent_bar'"));
  });

  test("night: the owner's ground #1C2029, pressed-in parts darker and even; day unchanged (30.11.2026)", () {
    double lum(Color c) => c.computeLuminance();
    AppColors.use(AppPalette.neuDark);
    expect(AppColors.background, const Color(0xFF1C2029));
    // Pressed-in parts stand darker than the ground, raised cards lighter.
    expect(lum(AppColors.cardAlt), lessThan(lum(AppColors.background)));
    expect(lum(AppColors.card), greaterThan(lum(AppColors.background)));
    final inset = neuInsetDecoration(radius: 20);
    final g = inset.gradient! as LinearGradient;
    // Deepest at the upper left, a soft light edge at the lower right.
    expect(lum(g.colors.first), lessThan(lum(AppColors.cardAlt)));
    expect(lum(g.colors.last), greaterThan(lum(AppColors.cardAlt)));
    expect(g.colors.length, 4);
    // Raised edges keep their approved softness around the new ground.
    expect(lum(AppColors.neuShade), lessThan(lum(AppColors.background)));
    expect(lum(AppColors.neuLight), greaterThan(lum(AppColors.background)));
    // Day: exactly as approved.
    AppColors.use(AppPalette.neuLight);
    final day = neuInsetDecoration(radius: 20).gradient! as LinearGradient;
    expect(day.colors.length, 3);
    expect(day.stops, const [0, 0.35, 1]);
  });

  test('raised parts at night: "Qabarıq yastıq" (lit surface, rim, deep soft shadow); day unchanged', () {
    AppColors.use(AppPalette.neuDark);
    final d = neuRaisedDecoration(radius: 20);
    expect(d.gradient, isNotNull);
    expect(d.border, isA<NeuRimBorder>());
    final sh = AppColors.neuRaised();
    expect(sh.first.offset, const Offset(7, 7));
    expect(sh.first.color.a, closeTo(0.55, 0.01));
    expect(neuRaisedDecoration(circle: true).shape, BoxShape.circle);
    // A colour of its own stays flat (no gradient, no rim).
    expect(neuRaisedDecoration(color: Colors.red).gradient, isNull);
    AppColors.use(AppPalette.neuLight);
    expect(neuRaisedDecoration().gradient, isNull);
    expect(neuRaisedDecoration().border, isNull);
    expect(AppColors.neuRaised().first.offset, const Offset(5, 5));
  });

  testWidgets('a raised part animates to and from plain without an error (owner, 30.11.2026: grey boxes on Mesajlar tabs)', (t) async {
    AppColors.use(AppPalette.neuDark);
    var on = true;
    late StateSetter set;
    await t.pumpWidget(MaterialApp(
      home: StatefulBuilder(builder: (_, s) {
        set = s;
        return Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 100,
            height: 42,
            decoration: on ? neuRaisedDecoration(radius: 14, depth: 0.7) : const BoxDecoration(),
          ),
        );
      }),
    ));
    for (var i = 0; i < 3; i++) {
      set(() => on = !on);
      await t.pump(const Duration(milliseconds: 40));
      expect(t.takeException(), isNull);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }
    // The rim is a Border, so every decoration tween can interpolate it.
    expect(const NeuRimBorder(), isA<Border>());
    expect(BoxBorder.lerp(const NeuRimBorder(), null, 0.5), isNotNull);
  });
}
