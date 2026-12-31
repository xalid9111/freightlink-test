import '../config/store_app.dart';
import '../../features/empty_trucks/presentation/empty_truck_detail_screen.dart';
import '../../features/empty_trucks/presentation/empty_truck_form_screen.dart';
import '../../features/fleet/presentation/fleet_screen.dart' show FleetScreen;
import '../../features/fleet/presentation/fleet_truck_screen.dart' deferred as fl_truck show FleetTruckScreen;
import '../../features/notices/notices.dart' show NoticesScreen;
import '../../features/favorites/favorites.dart' show FavoritesScreen, favTabOf;
import 'package:flutter/widgets.dart' show GlobalKey, Listenable, NavigatorState;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthChangeEvent;

import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/profile_screen.dart';
import '../../features/auth/presentation/settings_screen.dart';
import '../../features/auth/presentation/change_password_screen.dart';
import '../../features/auth/presentation/reset_password_screen.dart';
import '../../features/cargo/presentation/cargo_marketplace_screen.dart';
import '../../features/cargo/presentation/cargo_quick_form.dart';
import '../../features/cargo/presentation/en_route_screen.dart';
import '../../features/cargo/presentation/favorite_cargo_screen.dart';
import '../../features/cargo/presentation/my_cargo_screen.dart';
import '../../features/cargo/presentation/cargo_detail_screen.dart';
import '../../features/cargo/presentation/search_screen.dart';
import '../../features/shipment/presentation/shipments_screen.dart';
import '../../features/chat/presentation/conversations_screen.dart';
import '../../features/chat/presentation/conversation_thread_screen.dart';
import '../../features/chat/presentation/group_thread_screen.dart';
import '../../features/chat/presentation/new_group_screen.dart';
import '../../features/admin/presentation/admin_shell.dart' deferred as adm;
import '../../features/ads/presentation/advertise_screen.dart';
import '../../features/ads/presentation/ad_create_screen.dart';
import '../../features/ads/presentation/ad_order_screen.dart';
import '../../features/ads/presentation/public_profile_screen.dart';
import '../../features/ads/presentation/profile_catalog.dart';
import '../../features/services/presentation/service_detail_screen.dart';
import '../../features/services/presentation/service_edit_screen.dart';
import '../../features/services/presentation/services_map_screen.dart';
import '../auth/auth_link_problem.dart' show authLinkErrorIn;
import '../autofix/route_error_screen.dart';
import '../config/supabase_config.dart';
import 'go_router_refresh_stream.dart';
import 'floating_nav.dart';
import 'main_shell.dart';
import '../../features/jobs/presentation/job_applications_screen.dart' deferred as jb_apps;
import '../../features/jobs/presentation/job_center_screen.dart' deferred as jb_center;
import '../../features/jobs/presentation/job_item_screen.dart' deferred as jb_item;
import '../../features/jobs/presentation/job_results_screen.dart' deferred as jb_results;
import '../../features/jobs/presentation/job_seeker_form.dart' deferred as jb_seeker;
import '../../features/jobs/presentation/job_vacancy_form.dart' deferred as jb_vacancy;
import 'password_recovery.dart';
import '../../features/finance/presentation/finance_screen.dart';
import '../../features/tirpark/presentation/tir_park_booking.dart';
import '../../features/tirpark/presentation/tir_park_detail_screen.dart';
import '../../features/tirpark/presentation/tir_park_manage.dart' deferred as tp_manage;
import '../../features/tirpark/presentation/tir_park_work.dart' deferred as tp_work;
import '../../features/tirpark/presentation/tir_park_screen.dart';
import '../widgets/deferred_page.dart';
import '../../features/market/presentation/market_module.dart' deferred as market;
import 'guest_access.dart';
import '../../features/adbiz/presentation/adbiz_admin_screen.dart' deferred as ab_admin_screen;
import '../../features/adbiz/presentation/adbiz_company_screen.dart' deferred as ab_company_screen;
import '../../features/adbiz/presentation/adbiz_notebook_screen.dart' deferred as ab_notebook_screen;
import '../../features/adbiz/presentation/adbiz_kassa.dart' deferred as ab_kassa;
import '../../features/adbiz/presentation/adbiz_salary.dart' deferred as ab_salary;
import '../../features/adbiz/presentation/adbiz_gate.dart';
import '../../features/support/support.dart';

/// TIR Bazarı's part, read quietly once the first screen is done and the
/// screen is not being touched (owner's screen recording, 21.12.2026), so
/// the tab opens without the black spinner frame.
Future<void> preloadMarketPart() => DeferredPage.preloadWhenIdle('market', market.loadLibrary);

/// Phase 1 shipped `appRouter` as a bare top-level GoRouter. Phase 3
/// promoted it to a Riverpod provider for auth-aware redirects. A later
/// pass added the bottom-navigation shell. This pass adds the real
/// screens under each branch: cargo detail (/cargo/:id) nests under
/// the Home branch (keeps the bottom nav visible, which makes sense
/// for a detail view you'll want to back out of quickly); cargo create
/// (/cargo/create) is attached to the root navigator instead, so it
/// opens full-screen without the bottom nav bar — standard go_router
/// pattern for "this route should cover the whole shell", used here
/// because a multi-section form benefits from the extra vertical space
/// and doesn't want stray tab-switching mid-fill-out. A conversation
/// thread (/messages/:id) nests under the Messages branch like cargo
/// detail. Nothing about the shell structure or redirect logic changed.
final _rootNavigatorKey = GlobalKey<NavigatorState>();

final appRouterProvider = Provider<GoRouter>((ref) {
  final authStream = SupabaseConfig.client.auth.onAuthStateChange;
  final recovery = ref.watch(passwordRecoveryProvider);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    // The link opens Yüklər straight away, also without an account
    // (owner, 07.11.2026, guest_access.dart).
    initialLocation: '/cargo',
    // Unknown route / broken link → reported to AutoFix + a way back.
    errorBuilder: (context, state) => RouteErrorScreen(location: state.uri.toString(), error: state.error),
    // Re-check redirects only when sign-in state can change. A token
    // refresh (every hour, and on every app resume) does not change who is
    // signed in, and re-running the whole router on it caused extra
    // rebuilds / a second transition on iPhone.
    refreshListenable: Listenable.merge([
      GoRouterRefreshStream(authStream.where((s) => s.event != AuthChangeEvent.tokenRefreshed)),
      recovery,
    ]),
    redirect: (context, state) {
      final signedIn = SupabaseConfig.client.auth.currentSession != null;
      final loc = state.matchedLocation;

      // A reset link Supabase refused (expired / already opened): the reset
      // page explains it and sends a new link (owner, 21.11.2026), never the
      // bare login page. The browser's address is looked at only once.
      if (!signedIn && state.uri.queryParameters['link_error'] == null && authLinkErrorIn(state.uri)) {
        return '/reset-password?link_error=1';
      }
      // Password reset link: the screen handles signed-in (recovery) and
      // signed-out (token_hash link / expired link) states itself.
      if (loc == '/reset-password') return null;
      // A recovery session may only be used to set the new password.
      if (signedIn && recovery.value) return '/reset-password';
      final onAuthScreen = loc == '/login' || loc == '/role-select' || loc.startsWith('/register');

      // The stores' apps sell nothing: no banner ad orders there.
      if (isStoreApp && (loc == '/ads' || loc.startsWith('/ad-'))) return '/profile';
      // The bare address opens Yüklər.
      if (state.uri.path == '/' || state.uri.path.isEmpty) return '/cargo';
      // A visitor may look at the public pages (guest_access.dart).
      if (!signedIn && isGuestPath(loc)) return null;
      // Remember where the user was going (e.g. /admin opened from a
      // bookmark) and send them back there right after login.
      if (!signedIn && !onAuthScreen) {
        return Uri(path: '/login', queryParameters: {'from': state.uri.toString()}).toString();
      }
      if (signedIn && onAuthScreen) {
        // Just registered as "Usta / Servis" → fill in the service profile.
        final kind = SupabaseConfig.client.auth.currentUser?.userMetadata?['service_kind'];
        if (loc.startsWith('/register') && (kind == 'individual' || kind == 'center')) {
          return '/service-edit?kind=$kind';
        }
        final from = state.uri.queryParameters['from'];
        if (from != null && from.length > 1 && from.startsWith('/') && !from.startsWith('/login')) return from;
        return '/cargo';
      }
      return null; // no redirect needed
    },
    routes: [
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      // Package 1B: password management (Supabase Auth only).
      GoRoute(
        path: '/reset-password',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => ResetPasswordScreen(
          tokenHash: state.uri.queryParameters['token_hash'],
          linkError: state.uri.queryParameters['link_error'] != null,
        ),
      ),
      GoRoute(
        path: '/settings',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const DeskFrame(section: 4, child: SettingsScreen()),
      ),
      GoRoute(
        path: '/change-password',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const DeskFrame(section: 4, child: ChangePasswordScreen()),
      ),
      // No "Hansı işlə məşğulsunuz?" step any more: one account for
      // everyone, activities are chosen in Profil (0039). Old links land
      // on the registration form.
      GoRoute(
        path: '/role-select',
        redirect: (context, state) => '/register',
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) {
          final role = state.uri.queryParameters['role'] ?? 'cargo_owner';
          final service = state.uri.queryParameters['service'];
          return RegisterScreen(
            role: role,
            serviceKind: (service == 'individual' || service == 'center') ? service : null,
          );
        },
      ),
      GoRoute(
        path: '/cargo/create',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const DeskFrame(section: 0, child: CargoQuickForm()),
      ),
      // "Daşıyıcılar" — empty truck ads (owner, 13.11.2026, 0118).
      GoRoute(
        path: '/trucks/new',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const DeskFrame(section: 0, child: EmptyTruckFormScreen()),
      ),
      // Təklif və iradlar / Problem bildir and the admins' list (0120).
      GoRoute(
        path: '/support',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(
            section: 4,
            child: SupportFormScreen(
                kind: supportKindOf(state.uri.queryParameters['kind']), paymentId: state.uri.queryParameters['payment'])),
      ),
      GoRoute(
        path: '/admin-reports',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const DeskFrame(section: 4, child: AdminSupportScreen()),
      ),
      GoRoute(
        path: '/trucks/mine',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const DeskFrame(section: 0, child: MyEmptyTrucksScreen()),
      ),
      GoRoute(
        path: '/trucks/:id/edit',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 0, child: EmptyTruckFormScreen(editId: state.pathParameters['id'])),
      ),
      GoRoute(
        path: '/trucks/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 0, child: EmptyTruckDetailScreen(id: state.pathParameters['id']!)),
      ),
      // "Yolüstü yük" (owner, 21.10.2026): small loads on the carrier's road.
      GoRoute(
        path: '/cargo/en-route',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const DeskFrame(section: 0, child: EnRouteScreen()),
      ),
      // "Seçilmiş yüklər" (owner, 22.10.2026): the heart at the top right.
      GoRoute(
        path: '/cargo/favorites',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const DeskFrame(section: 0, child: FavoriteCargoScreen()),
      ),
      // İş Mərkəzi — SmartMatch (owner, 26.10.2026): from the Loads header
      // and from Profil.
      GoRoute(
        path: '/jobs',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 0, child: DeferredPage(load: jb_center.loadLibrary, builder: (_) => jb_center.JobCenterScreen())),
      ),
      GoRoute(
        path: '/jobs/mine',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 0, child: DeferredPage(load: jb_center.loadLibrary, builder: (_) => jb_center.JobMyAdsScreen())),
      ),
      GoRoute(
        path: '/jobs/profile',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 0, child: DeferredPage(load: jb_seeker.loadLibrary, builder: (_) => jb_seeker.JobSeekerFormScreen())),
      ),
      GoRoute(
        path: '/jobs/vacancy/new',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 0, child: DeferredPage(load: jb_vacancy.loadLibrary, builder: (_) => jb_vacancy.JobVacancyFormScreen())),
      ),
      GoRoute(
        path: '/jobs/vacancy/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 0, child: DeferredPage(load: jb_vacancy.loadLibrary, builder: (_) => jb_vacancy.JobVacancyFormScreen(id: state.pathParameters['id']))),
      ),
      // PR 2: applications / offers and job notices (owner, 28.10.2026).
      GoRoute(
        path: '/jobs/applications',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 0, child: DeferredPage(load: jb_apps.loadLibrary, builder: (_) => jb_apps.JobApplicationsScreen())),
      ),
      GoRoute(
        path: '/jobs/notifications',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 0, child: DeferredPage(load: jb_apps.loadLibrary, builder: (_) => jb_apps.JobNoticesScreen())),
      ),
      // The page of one ad from "Aktiv elanlar" (owner, 28.10.2026).
      GoRoute(
        path: '/jobs/v/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 0, child: DeferredPage(load: jb_item.loadLibrary, builder: (_) => jb_item.JobItemScreen(vacancy: true, id: state.pathParameters['id']!))),
      ),
      GoRoute(
        path: '/jobs/d/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 0, child: DeferredPage(load: jb_item.loadLibrary, builder: (_) => jb_item.JobItemScreen(vacancy: false, id: state.pathParameters['id']!))),
      ),
      GoRoute(
        path: '/jobs/work',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 0, child: DeferredPage(load: jb_results.loadLibrary, builder: (_) => jb_results.JobResultsScreen(employer: false))),
      ),
      GoRoute(
        path: '/jobs/drivers',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) =>
            DeskFrame(section: 0, child: DeferredPage(load: jb_results.loadLibrary, builder: (_) => jb_results.JobResultsScreen(employer: true, vacancyId: state.uri.queryParameters['vacancy']))),
      ),
      GoRoute(
        path: '/cargo-edit/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 0, child: CargoQuickForm(editCargoId: state.pathParameters['id']!)),
      ),
      // Admin Panel — separate full-screen area, outside the bottom-nav
      // shell. Access is enforced on the server (is_admin()).
      GoRoute(
        path: '/admin',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeferredPage(load: adm.loadLibrary, builder: (_) => adm.AdminShell(section: 'dashboard')),
      ),
      GoRoute(
        path: '/admin/:section',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeferredPage(load: adm.loadLibrary, builder: (_) => adm.AdminShell(section: state.pathParameters['section']!)),
      ),
      // Full-screen copies of detail/chat pages, opened from pages that
      // themselves sit above the tab shell (My loads, profiles, new group):
      // pushing a tab route from there would land UNDER the current page.
      GoRoute(
        path: '/load/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 0, child: CargoDetailScreen(cargoId: state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/chat/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 3, child: ConversationThreadScreen(conversationId: state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/chat-group/:gid',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 3, child: GroupThreadScreen(groupId: state.pathParameters['gid']!)),
      ),
      // "Bəyəndiklərim" (owner, 07.11.2026): Yüklər · TIR Bazarı · Mesajlar · Profillər.
      GoRoute(
        path: '/favorites',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => FavoritesScreen(initial: favTabOf(state.uri.queryParameters['tab'])),
      ),
      // "Bildirişlər" (owner, 17.11.2026): every notice except chat messages.
      GoRoute(
        path: '/notifications',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const NoticesScreen(),
      ),
      GoRoute(
        path: '/user/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 4, child: PublicProfileScreen(userId: state.pathParameters['id']!)),
      ),
      // WhatsApp-style catalog of a user's work (store icon in chats).
      GoRoute(
        path: '/user/:id/catalog',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 4, child: CatalogScreen(userId: state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/ads',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const DeskFrame(section: 4, child: AdvertiseScreen()),
      ),
      // Reklam yarat (template) and one order (payment / receipt / status).
      GoRoute(
        path: '/ad-create',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 4, child: AdCreateScreen(
          initialTemplateId: state.uri.queryParameters['tpl'],
          editOrderId: state.uri.queryParameters['order'],
          serviceId: state.uri.queryParameters['service'],
        )),
      ),
      GoRoute(
        path: '/ad-order/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 4, child: AdOrderScreen(id: state.pathParameters['id']!)),
      ),
      // Profile → Maliyyə və ödənişlər (0037): finance owner only (server-checked).
      GoRoute(
        path: '/finance',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const DeskFrame(section: 4, child: FinanceScreen()),
      ),
      // Services module (migration 0017): profile page, create / edit own
      // service profile, "join as a mechanic / service".
      GoRoute(
        path: '/service/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 5, child: ServiceDetailScreen(id: state.pathParameters['id']!, write: state.uri.queryParameters['write'] == '1')),
      ),
      GoRoute(
        path: '/service-edit',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 5, child: ServiceEditScreen(
            initialKind: state.uri.queryParameters['kind'], shop: state.uri.queryParameters['shop'] == '1',
            initialShopKind: state.uri.queryParameters['shopKind'])),
      ),
      GoRoute(
        path: '/service-edit/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 5, child: ServiceEditScreen(id: state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/service-join',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const DeskFrame(section: 5, child: ServiceJoinScreen()),
      ),
      // "Mağaza əlavə et": the shop kind first (owner, 09.11.2026).
      GoRoute(
        path: '/shop-join',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const DeskFrame(section: 5, child: ShopJoinScreen()),
      ),
      GoRoute(
        path: '/my-cargo',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const DeskFrame(section: 0, child: MyCargoScreen()),
      ),
      // TIR Bazarı pages (deferred module, full screen like the other forms).
      GoRoute(
        path: '/market/new',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 6, child: DeferredPage(part: 'market', load: market.loadLibrary, builder: (_) => market.MarketEditScreen())),
      ),
      GoRoute(
        path: '/market/edit/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 6, child: DeferredPage(
          part: 'market',
          load: market.loadLibrary,
          builder: (_) => market.MarketEditScreen(listingId: state.pathParameters['id']),
        )),
      ),
      GoRoute(
        path: '/market/l/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 6, child: DeferredPage(
          part: 'market',
          load: market.loadLibrary,
          builder: (_) => market.MarketDetailScreen(listingId: state.pathParameters['id']!),
        )),
      ),
      GoRoute(
        path: '/market/mine',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 6, child: DeferredPage(part: 'market', load: market.loadLibrary, builder: (_) => market.MyMarketListingsScreen())),
      ),
      GoRoute(
        path: '/market/favorites',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => DeskFrame(section: 6, child: DeferredPage(part: 'market', load: market.loadLibrary, builder: (_) => market.MarketFavoritesScreen())),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => MainShell(navigationShell: navigationShell, location: state.uri.path),
        branches: [
          StatefulShellBranch(observers: [ShellOverlayObserver()], routes: [
            GoRoute(
              path: '/cargo',
              builder: (context, state) => const NavRoom.behind(child: CargoMarketplaceScreen()),
              routes: [
                GoRoute(
                  path: ':id',
                  // Full screen like a TIR Bazarı ad (owner's picture,
                  // 20.12.2026): the floating bar is not over the load, its
                  // contact panel stands at the bottom; back = Yüklər as before.
                  parentNavigatorKey: _rootNavigatorKey,
                  builder: (context, state) => DeskFrame(section: 0, child: CargoDetailScreen(cargoId: state.pathParameters['id']!)),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(observers: [ShellOverlayObserver()], routes: [
            GoRoute(path: '/search', builder: (context, state) => const NavRoom(child: SearchScreen())),
          ]),
          StatefulShellBranch(observers: [ShellOverlayObserver()], routes: [
            GoRoute(path: '/shipments', builder: (context, state) => const NavRoom(child: ShipmentsScreen())),
          ]),
          StatefulShellBranch(observers: [ShellOverlayObserver()], routes: [
            GoRoute(
              path: '/messages',
              builder: (context, state) => const NavRoom.behind(child: ConversationsScreen()),
              routes: [
                // Specific paths first — ':id' would otherwise match them.
                GoRoute(
                  path: 'new-group',
                  parentNavigatorKey: _rootNavigatorKey,
                  builder: (context, state) => const NewGroupScreen(),
                ),
                GoRoute(
                  path: 'group/:gid',
                  builder: (context, state) => NavRoom(child: GroupThreadScreen(groupId: state.pathParameters['gid']!)),
                ),
                // One thread per person (all load chats + the direct chat).
                GoRoute(
                  path: 'with/:uid',
                  builder: (context, state) => NavRoom(child: ConversationThreadScreen(otherUserId: state.pathParameters['uid']!)),
                ),
                GoRoute(
                  path: ':id',
                  builder: (context, state) => NavRoom(child: ConversationThreadScreen(conversationId: state.pathParameters['id']!)),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(observers: [ShellOverlayObserver()], routes: [
            GoRoute(
              path: '/profile',
              builder: (context, state) => const NavRoom.behind(child: ProfileScreen()),
              // Owner's design (04.11.2026): the details on their own pages.
              routes: [
                GoRoute(path: 'personal', builder: (context, state) => const NavRoom(child: ProfilePersonalScreen())),
                GoRoute(path: 'activity', builder: (context, state) => const NavRoom(child: ProfileActivityScreen())),
                GoRoute(path: 'tirpark', builder: (context, state) => const NavRoom(child: ProfileTirParkScreen())),
                // UTEP Reklam (owner, 10.11.2026, 0110): only from Profil; the
                // server decides who sees what (Baş admin / owner / worker).
                GoRoute(
                  path: 'adbiz',
                  builder: (context, state) => NavRoom(child: AdbizGate(notebook: true, load: ab_notebook_screen.loadLibrary, builder: (_) => DeferredPage(load: ab_notebook_screen.loadLibrary, builder: (_) => ab_notebook_screen.AdbizNotebookScreen()))),
                  routes: [
                    GoRoute(path: 'admin', builder: (context, state) => NavRoom(child: AdbizGate(load: ab_admin_screen.loadLibrary, builder: (_) => DeferredPage(load: ab_admin_screen.loadLibrary, builder: (_) => ab_admin_screen.AdbizAdminScreen())))),
                    GoRoute(
                        path: 'company/:id',
                        builder: (context, state) => NavRoom(child: AdbizGate(load: ab_company_screen.loadLibrary, builder: (_) => DeferredPage(load: ab_company_screen.loadLibrary, builder: (_) => ab_company_screen.AdbizCompanyScreen(companyId: state.pathParameters['id']!))))),
                    // Kassa page of one worker (owner's picture, 05.12.2026; 0145).
                    GoRoute(
                        path: 'kassa/:uid',
                        builder: (context, state) => NavRoom(
                            child: AdbizGate(load: ab_kassa.loadLibrary, builder: (_) => DeferredPage(load: ab_kassa.loadLibrary, builder: (_) => ab_kassa.AdbizKassaScreen(
                                userId: state.pathParameters['uid']!, userName: state.uri.queryParameters['name']))))),
                    // "Mənim hesabım" (owner, 05.12.2026, 0150): the worker's account.
                    GoRoute(path: 'account', builder: (context, state) => NavRoom(child: AdbizGate(load: ab_salary.loadLibrary, builder: (_) => DeferredPage(load: ab_salary.loadLibrary, builder: (_) => ab_salary.AdbizAccountScreen())))),
                    GoRoute(
                        path: 'worker/:uid',
                        builder: (context, state) => NavRoom(
                            child: AdbizGate(load: ab_notebook_screen.loadLibrary, builder: (_) => DeferredPage(load: ab_notebook_screen.loadLibrary, builder: (_) => ab_notebook_screen.AdbizNotebookScreen(
                                userId: state.pathParameters['uid']!, userName: state.uri.queryParameters['name']))))),
                  ],
                ),
              ],
            ),
          ]),
          // Branch 5 — TIRPark (owner, 31.10.2026; was the Services tab).
          // Servislər stays in the same tab, opened from TIRPark.
          StatefulShellBranch(observers: [ShellOverlayObserver()], routes: [
            GoRoute(
              path: '/tirpark',
              builder: (context, state) => const NavRoom(child: TirParkScreen()),
              routes: [
                // One park: pictures, rating, comments (TIRPark PR 2, 0078).
                GoRoute(
                  path: 'p/:id',
                  builder: (context, state) => NavRoom(
                    child: TirParkDetailScreen(
                      parkId: state.pathParameters['id']!,
                      write: state.uri.queryParameters['write'] == '1',
                    ),
                  ),
                ),
                // Managing a park and bookings (owner, 01.11.2026, 0079).
                GoRoute(
                  path: 'manage',
                  builder: (context, state) => NavRoom(child: DeferredPage(load: tp_manage.loadLibrary, builder: (_) => tp_manage.TirParkManageScreen())),
                  routes: [GoRoute(path: 'new', builder: (context, state) => NavRoom(child: DeferredPage(load: tp_manage.loadLibrary, builder: (_) => tp_manage.TirParkManageFormScreen())))],
                ),
                GoRoute(path: 'bookings', builder: (context, state) => const NavRoom(child: MyParkBookingsScreen())),
                // A park's worker (owner, 03.11.2026, 0087).
                GoRoute(path: 'work', builder: (context, state) => NavRoom(child: DeferredPage(load: tp_work.loadLibrary, builder: (_) => tp_work.TirParkWorkScreen()))),
              ],
            ),
            GoRoute(path: '/services', builder: (context, state) => NavRoom(child: ServicesMapScreen(shops: state.uri.queryParameters['shops'] == '1'))),
            // "Maşınlarım" (owner, 20.11.2026, SQL 0130): Xəritə | Maşınlarım.
            GoRoute(
              path: '/fleet',
              builder: (context, state) => NavRoom(child: FleetScreen(tab: state.uri.queryParameters['tab'])),
              routes: [
                GoRoute(path: 't/:id', builder: (context, state) => NavRoom(child: DeferredPage(load: fl_truck.loadLibrary, builder: (_) => fl_truck.FleetTruckScreen(id: state.pathParameters['id']!)))),
              ],
            ),
          ]),
          // Branch 6 — TIR Bazarı: a separate part of the app, downloaded
          // only when the tab is opened (deferred).
          StatefulShellBranch(observers: [ShellOverlayObserver()], routes: [
            GoRoute(
              path: '/market',
              builder: (context, state) => NavRoom.behind(child: DeferredPage(part: 'market', load: market.loadLibrary, builder: (_) => market.MarketHomeScreen())),
            ),
          ]),
        ],
      ),
    ],
  );
});
