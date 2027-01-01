# FreightLink — rules for every change (CLAUDE.md)

**Main principle (owner):** fixing one problem must never break another
working feature. *"Bir problemi düzəldərkən başqa işlək funksiyanı pozmaq
qəbuledilməzdir."*

Talk to the owner in **Azerbaijani**, simple numbered steps, a link under
each step. SQL files that must be run are always sent as separate files
to copy-paste.

## 0. DAİMİ ƏMR — TırLink layihəsinin dəyişməz iş qaydaları (owner, 04.12.2026)

Read and apply these FIRST, at the start of every session and every task —
also after the conversation changes, a new session opens or the context is
compacted. They stand above every other rule in this file. Only the owner's
explicit permission may change them. Nothing else in this file is removed by
them.

**Əsas prinsip:** Mənim tapşırığım sənin səlahiyyət sərhədindir. Mənim
icazəm olmadan bu sərhədi keçmə.

1. **Tapşırıq sərhədi.** Yalnız sahibin konkret olaraq verdiyi tapşırığı
   yerinə yetir. Tapşırıqdan kənar heç bir dəyişiklik etmə.
2. **Özbaşına qərar vermə.** Sahibin icazəsi olmadan:
   - dizaynı dəyişmə;
   - funksiya əlavə etmə və ya silmə;
   - mövcud kodu optimallaşdırma;
   - faylları silmə və ya strukturunu dəyişmə;
   - rəngləri, ölçüləri, ikonları və mətnləri dəyişmə;
   - Supabase, SQL və təhlükəsizlik parametrlərinə müdaxilə etmə;
   - merge və deploy etmə.
3. **Mövcud funksiyaların qorunması.** Bir problemi düzəldərkən digər
   işlək funksiyaları, səhifələri və əvvəl təsdiqlənmiş dizaynları pozma.
4. **Əlavə problem aşkarlanarsa** onu özbaşına düzəltmə — sahibə bildir
   və ayrıca icazə al. Tapşırığın icrası üçün əlavə dəyişiklik zəruridirsə,
   əvvəlcə səbəbini izah et (icazədən sonra et).
5. **Limitlərə qənaət.** Lazımsız analizlər, təkrarlanan testlər,
   əlaqəsiz araşdırmalar və əlavə dəyişikliklərlə sahibin istifadə limitini
   sərf etmə. Yalnız tapşırıq üçün zəruri yoxlamaları apar.
6. **Dürüst hesabat.** Yerinə yetirilməmiş işi tamamlanmış kimi göstərmə.
   Yoxlanılmamış funksiyanı uğurlu kimi qeyd etmə.
7. **Daimi yaddaş.** Bu qaydalar bu faylda (CLAUDE.md) saxlanılır və
   söhbət dəyişsə, yeni sessiya açılsa və ya kontekst sıxlaşdırılsa belə
   qüvvədədir.
8. **Sürət və işlək funksiyalar (sahib, 21.12.2026).** *"www.tirlink.app
   projesində bütün düzəlişləri mənim icazəm olmadan dəyişdirmək, silmək,
   funksiyanın işləvselliyini dəyişdirmək və s. dəyişikliklər etmək,
   saytın sürətini yavaşladacaq və ya donduracaq, açılmasını gecikdirə
   biləcək dəyişikliklər etmək qəti qadağandır."* Hər işdən əvvəl plan
   sahibə göstərilir; yalnız onun "bəli"sindən sonra başlanır.

Where §2.3 / §6.2 / §6.3 below allow related changes or finishing without
asking, §0 wins: anything outside the owner's exact task needs his
permission first.

---

## 1. How this project is built and deployed (check before changing code)

| Piece | Where | What it does |
|---|---|---|
| Source | this folder (Flutter 3.50.3 web/PWA since 17.12.2026, was 3.35.4; Riverpod, go_router, Supabase) | |
| Delivery | `xalid9111/freightlink-test` on GitHub | the repo holds the sources directly (no ZIP). Changes arrive as a branch + pull request into `main` |
| Deploy | repo `.github/workflows/deploy.yml` ("Deploy FreightLink Web") | `flutter build web` from the repo root, publishes `build/web` to GitHub Pages on the owner's domain **https://tirlink.app** (`--base-href "/"`; owner, 13.11.2026 — Porkbun DNS: GitHub's four A records, the TXT check, `www` CNAME; the old `/freightlink-test/` base href made the domain open on a black screen). Must trigger on **push to `main` only** (`on: push: branches: [main]`) — verify this whenever the deploy file changes |
| Quality gate | repo `.github/workflows/autofix-ci.yml` (reference copy: `docs/autofix/autofix-ci.yml`) | every branch / PR: static checks, SQL/RLS tests on a throw-away Postgres, `flutter analyze`, `flutter test`, `flutter build web`; result also in Admin → AutoFix |
| Edge Functions | repo `.github/workflows/supabase-functions.yml` ("Supabase functions") | deploys one function from `supabase/functions/` to Supabase, **only by hand** (Actions → Run workflow, works from a phone); needs the secret `SUPABASE_ACCESS_TOKEN` |
| OSM truck parks | repo `.github/workflows/osm-truck-parks.yml` ("OSM truck parks") | TIRPark map data (0117): once a month (+ by hand) downloads Geofabrik's country extracts, filters lorry parking with osmium (`scripts/osm_truck_parks`) and upserts `osm_truck_parks` through the Supabase SQL API (secret `SUPABASE_ACCESS_TOKEN`); never AZ, never Overpass, never Pages |
| Android test app | repo `.github/workflows/android-build.yml` ("Android test app") | **only by hand** (owner, 31.12.2026, store stage 2): builds the Android app `app.tirlink` ("Tirlink", `--dart-define=STORE_APP=true`) as an artifact to install on a phone; test key only, never Google Play, the site or the database |
| iPhone test app | repo `.github/workflows/ios-build.yml` ("iPhone test app") | **only by hand** (owner, 31.12.2026, store stage 4): builds the iPhone app `app.tirlink` on a GitHub Mac without a signature (no Apple account; cannot be put on a phone yet) and opens it on a simulated iPhone with pictures of the screen; never the App Store, the site or the database |
| Auth e-mail | repo `.github/workflows/supabase-auth-email.yml` ("Supabase auth email") | **only by hand** (Actions → Run workflow, from a phone; owner, 21.11.2026: "kompüterim yoxdur, sən et"): writes ONLY the "Reset password" e-mail's subject + body (`supabase/auth/recovery_subject.txt`, `recovery_email.html` = the token_hash link) into Supabase Auth through the Management API (secret `SUPABASE_ACCESS_TOKEN`) and checks it was saved |
| Agent gate | **removed** (owner, 29.11.2026, option A: focus on the platform, minimum cost) | the workflow ran with `checks: write` and accepted a manual run on any branch (Copilot audit, HIGH); it was switched off in Actions and its file removed. `scripts/agent_gate` stays only as code + unit tests; the hardened version waits in draft PR #274 (`claude/agent-gate-hotfix`). Tests and audits are manual: TEST_REPORT / AUDIT_REPORT comments (`docs/agents/`). Bringing a gate back needs the owner |
| Database | Supabase project `jqdqtfmxnqezlsetelpi` | changed **only** by forward-only migrations in `supabase/migrations/` that the owner runs in the SQL editor |
| Runtime errors | AutoFix (`lib/core/autofix`, migration 0034) | Admin → AutoFix (xətalar) |

Only `deploy.yml`, `autofix-ci.yml`, the manual `supabase-functions.yml`,
the monthly / manual data job `osm-truck-parks.yml` (owner, 11.11.2026),
the manual `supabase-auth-email.yml` (owner, 21.11.2026) and the manual
`android-build.yml` and `ios-build.yml` (owner, 31.12.2026) are active
workflows (`agent-gate.yml` removed, owner 29.11.2026). Never add a second Pages deploy workflow (the old `ci.yml` / `deploy-web.yml` from the
ZIP era were intentionally not carried over).

`flutter analyze / test / build` run in GitHub Actions (AutoFix CI on the
pull request). Never claim they passed before the run is green.

## 2. Process for every fix or feature

1. **Backup first.**
   - On GitHub (owner, 1 minute): *Releases → Draft a new release → tag
     `backup-YYYY-MM-DD` on `main` → Publish*. This is the restore point.
2. **Branch.** Work on a separate branch and open a pull request into
   `main`; never push straight to `main`. Deploy does not run on branches.
3. **Scope.** Change only what the task needs. If another file must
   change, list it and say why. Do not "improve" unrelated code, texts,
   colours or layouts. Previous owner decisions stay (see §5).
4. **Regression tests.** Add / update tests for what changed (pure Dart
   unit tests, `test/regression_core_test.dart` guards, SQL tests in
   `supabase/tests/local/NN_*.sql` + `run_local.sh`). A critical feature
   without a test gets one.
5. **Run everything available.**
   - Here: `python3 scripts/validate_i18n.py`, `validate_sql.py`,
     `validate_dart.py`, bracket/const checks, and the full SQL suite:
     `service postgresql start; cp -r . /var/tmp/x; chown -R postgres /var/tmp/x; su postgres -c "cd /var/tmp/x && bash supabase/tests/local/run_local.sh after"`
     (all suites passed, data preservation identical, idempotent re-run).
   - GitHub (branch): AutoFix CI must be **green** (analyze 0 errors, all
     tests, SQL suites, web build).
6. **Critical paths to check every time** (tests + manual list for the
   owner on iPhone Safari/PWA): Loads (Yüklər), Services (Servislər), TIR Bazarı, the
   orange **+** (Yük əlavə et, under the map), Messages (open, send, delete, back), Profile
   + Settings, Ads (create, own picture, order), Admin panel sections,
   back navigation / no freezes on a narrow screen.
7. **Red = stop.** If any test or the build fails, the version is NOT
   ready: do not tell the owner to merge or deploy. Report the exact file
   and line.
8. **Report** in the reply: changed files (and why), SQL to run (if
   any), test results — clearly separated into *ran here*, *ran in
   GitHub*, *not tested (manual)*. Never present untested work as tested.
9. **Merge / deploy** only after a green CI run: owner merges the pull
   request → deploy runs on `main`.
10. **Rollback** (any time): on GitHub open the merged pull request →
    **Revert** → merge the revert PR (deploy rebuilds the previous
    version); or restore from the backup tag. Database migrations are
    additive, so the old app keeps working with the newer database.

## 3. Data and security (never break)

- Never reset Supabase, never delete or rewrite users' data, messages,
  conversations, loads, services. Migrations: forward-only, re-runnable,
  no `drop table` / `truncate` / bulk `delete` (guarded by a test).
- Never put the service-role key or any secret in client code or in the
  repository; `.env` is git-ignored and never committed (`.env.example` only). Never ask the owner to
  paste secrets into chat.
- Hiding UI is not security: every admin action is checked on the server
  (`is_admin()` / `_require_admin()`, RLS).
- No fake numbers, ratings or badges; a feature that does not work is not
  shown as ready.
- AutoFix may only run its pre-defined safe recoveries (read retries,
  reconnect, session refresh, reload when idle). No automatic code or data
  changes.

## 4. Delivery

No ZIP. Commit to a branch, push, open a pull request into `main`, and
check that no real `.env` or secret is in the diff. Send required SQL
files to the owner separately (they are run by hand in the SQL editor).

## 5. Owner decisions to keep

- Bottom bar: Yüklər · TIRPark · TIR Bazarı (centre) · Mesajlar ·
  Profil (owner, 18.10.2026; TIRPark in place of Servislər, 31.10.2026 —
  Servislər is kept and opens from the "Parklar | Servislər" switch on
  TIRPark). TIRPark (0077): parks on the map (approved = orange pin, own
  pending = grey), nearby list (100 km), "TIR parkı əlavə et" (place on
  the map, name, amenities; nearby parks shown first, closer than 60 m
  refused); a user's park waits for admin approval (Admin → TIRPark).
  The "Parklar | Servislər" switch stands on both maps (fixed), with "TIR
  parkı əlavə et" on TIRPark and "Servis əlavə et" on Servislər (owner,
  31.10.2026). Park page (0078): pictures, rating, comments (one per user,
  1–5 stars, approved parks); park pictures and the TIRPark banner (night /
  day, GIF allowed, place, zoom, texts) are changed by admins only.
  TIR park management and booking (owner, 01.11.2026, 0079): Profil →
  "TIR parkı idarə edirəm" (application: contact, address, map place,
  capacity, bookable now, price per hour / day, hours, services; managing
  only after an admin approves it in Admin → TIRPark) and "Park
  rezervasiyalarım". Drivers book on the park page (free places counted
  on the server with the park row locked; 8-character one-time entry
  code + QR checked by the park's manager / admin). Payment (owner,
  01.11.2026, 0080): direct bank transfer to the park — the manager
  enters the park's own details (holder, bank, IBAN / account, card
  number; never CVV / PIN), shown to a driver only after he books (60-
  minute hold); the driver uploads the receipt → "Ödəniş yoxlanılır";
  the manager presses "Ödənişi təsdiqlə" → booking number + code / QR.
  FreightLink takes no money, asks no card data from drivers, no card
  checkout for bookings. Park card (owner, 02.11.2026, 0081): a managed
  park's card on TIRPark shows "Boş yerlər: n" + "Yeri rezerv et" (or
  "Rezervasiya bağlıdır" / "Boş yer yoxdur"); booking = arrival, stay
  (days / hours of the park's unit), TIRs, price × units × TIRs shown
  first; "Ödəniş yoxlanılır" keeps the space; "Rədd et" or a cancel frees
  it. The driver writes the truck's state number (owner, 02.11.2026,
  0082, e.g. 99-ZB-911; required, tidied on the server); the manager sees
  it next to the receipt, on the confirmed booking and at the entry check. On a receipt (owner, 03.11.2026, 0085) the manager is
  told: a red count on Profil → "TIR parkı idarə edirəm", "Yeni ödəniş —
  yoxlayın" at the top of the park, and a message from the driver in
  Mesajlar; no "Təyinat" line on the payment sheet. Days only (owner,
  03.11.2026): the driver picks the arrival day (no hour), managers set a
  price per day; a park still priced per hour shows "Rezervasiya
  bağlıdır" until a day price is saved. Owner panel (owner, 03.11.2026, 0086, stage 1):
  "Park işlədirəm" = only the park's name → admin approves (Admin →
  TIRPark) → "Parkı qur" once (map, capacity, price / day) → the panel
  opens straight away: Ümumi (Tutum · Parkda · Boş · Bu gün = money taken
  today; the money run up by cars still in the park shown apart),
  Maşınlar (add by plate, search, time + money so far, Çıxış), Ayarlar.
  No place numbers, no entry code / QR: a truck is known by its plate.
  Money = price per 24 h × hours / 24 (3 AZN: 5 h 0.63, 1 day 4 h 3.50,
  2 days 6.00), taken at the exit; a paid booking pays only the overstay;
  a new price counts at once for every truck still in the park, old or new
  entry (0090), trucks that left keep what was taken.
  Capacity (0091): a truck still in the park counts even after its booking
  ended; trucks in the park now count only for times that include now (never
  for future days); the stays table (money) is read directly only by the
  owner and admins — workers use the server functions.
  Plates per truck (0092): a booking for n TIRs takes n different plates
  (one field per TIR); each plate comes in on the booking (a truck of a
  running booking may go out and come back), the booking ends with its last
  truck; single-truck bookings and the 5-argument call work as before.
  A booking day starts at 00:00 (Baku); every booked day's places are
  checked. Stage 2 (0087): workers join by an invitation code they accept
  with their own account in Profil → "Park işçisiyəm" (never
  automatically, no passwords made by the owner; once, 7 days); a worker
  adds trucks by plate and records exits, sees places not takings; the
  panel's tabs: Ümumi (+ İşçi fəaliyyəti) · Maşınlar · İşçilər (invite,
  cancel, take off) · Hesabat (30 days: in / out / money taken);
  the worker writes his name and surname with the code and waits; the
  owner is told (notice, Mesajlar, Profil count) and presses Təsdiqlə /
  Rədd et (0088) — only then the worker works; the owner may name ONE
  active worker the park's Admin (0089, İşçilər → shield): he invites,
  approves / rejects and takes off ordinary workers (İşçilər button on
  his worker page), never himself, the owner or the admin role, and sees
  no money; an approved worker never joins / leaves on his own;
  Ayarlar behind the gear. "Yük əlavə et" (orange +) is on the Loads
  page under the live map. Search and Shipments are not in the bar.
  The phone's bar is a floating capsule (owner's picture, 08.11.2026,
  core/router/floating_nav.dart): rounded dark see-through glass, ~0.5 cm
  above the bottom edge with side gaps, the selected tab a bit bigger in
  the accent colour; every tab page makes room for it (NavRoom in
  app_router.dart; Yüklər, TIR Bazarı, Mesajlar and Profil scroll behind
  it), it steps aside while a sheet / dialog / menu or a pushed editor is
  open in a tab and is gone with the keyboard open. The computer keeps its
  sidebar. Option B (owner, 09.11.2026, "daha axıcı olsun"): no blur
  (BackdropFilter) behind the capsule, the glass 92 % dense instead —
  smoother scrolling on weak phones (measured 13 → 16 fps).
- The phone's new design (owner's pictures, 14.12.2026: left orange rail,
  Yüklər, Xəritə, TIR Bazarı, Mesajlar, Profil redrawn; PRs #346–#348) was
  TAKEN BACK (owner, 15.12.2026, after a side-by-side comparison: "Köhnə
  dizayn"): the app is again exactly as before #346 (floating capsule,
  classic pages). SQL 0154 (market_search_flags) and 0155 (conversations.
  market_listing_id / market_title, get_or_create_market_conversation)
  stay in the database and in supabase/migrations (forward-only), unused by
  the app. The design's code stays in git history (revert of the revert).
- TırLink brand (owner, 13.11.2026): every visible "FreightLink" reads
  "TırLink" (Azerbaijani ı, all six languages, page title, Home Screen
  name, notifications). The wordmark (core/widgets/tirlink_wordmark.dart,
  Yüklər header, computer sidebar, admin header, login): "Tır" white,
  "Link" in AppColors.accent — a new night design changes only "Link";
  by day on a light ground "Tır" is dark; under it small www.tirlink.app
  in the colour of "Tır" (not in the admin header). Internal names
  (package, FreightLinkSans fonts, classes) stay.
- The "Neumorf" look (0137, 24.11–03.12.2026) was REMOVED from the app
  (owner, 03.12.2026, option A: "Neumorf dizaynını layihədən çıxart … mövcud
  heç bir işlək funksiya silinməməli və dəyişdirilməməlidir"): every screen
  keeps only its classic branch (the files that changed only for Neumorf are
  back to their pre-Neumorf version; later work — TIR Bazarı step form, Marka →
  Model, Elan yerləşdir button, barter / credit marks, no page jump, UTEP
  Borclar / monthly target — kept), neu_surface.dart, the neu palettes,
  AppTheme._neumorph, the admin's "Neumorf görünüş" card, the ui_neumorph keys
  and their texts are gone. SQL 0137 (ui_style, admin_ui_style_set,
  ui_style_current) stays in the database unused (forward-only); a device's
  old ui_neumorph* keys are simply ignored.
  Still valid from that time, now for the classic look: Safari 26 tints its
  bars with html / body, so AppColors.use paints them with the palette's
  ground (page_ground_web.dart, data-ground, theme-color; html.day kept in
  step); MaterialApp.router gets color: AppColors.background (Flutter web
  writes it into theme-color); while the start-up clip waits / plays html +
  body and theme-color take the clip's ground #01050B (day #FFF), then the
  app's own ground returns; the edge strips (ScreenEdgeFade) are gone.
  The classic ground to the edges (owner, 03.12.2026: "klassik dizaynda mövcud
  fon tam olsun. Başqa rəng filtiri əlavə etmə. Sadəcə klassik fondakı arxa
  fonu uzat"): at night on a phone index.html makes the status bar
  black-translucent (keeps viewport-fit=cover on Flutter's viewport tag — the
  24.10.2026 tap shift) and StatusRoom (core/widgets/status_room.dart, main.dart
  builder) gives the app the bar's height as room on top painted with
  AppColors.background — nothing drawn on top, no filter; in the iPhone's Home
  Screen app iOS reported the page short by the bar's height, so index.html
  gives that gap back to documentElement.clientHeight / visualViewport.height
  only when standalone, portrait and the gap = the bar ± 2 px (flBottomRoom),
  html.fl-full makes Flutter's fixed body that tall (--fl-full-h, !important
  over its inline bottom:0 — the body had cut the app on a straight line), and
  StatusRoom keeps the gap as the bottom safe area (fields / buttons stay); the
  floating bar sits max(19, safe − 25) from the edge (19 pt with the 44 pt
  room, like the owner's iOS 26 reference app) and pwa_guard.js's home-bar
  strip follows the full height. By day, on the computer, or with Ayarlar →
  Sürətölçən → "Saat zolağı şəffaf" off on a device: the solid bar as before
  The top too (owner, 03.12.2026, after the solid bar: "aşağı düzəlib,
  yuxarı hissəni düzəlt"): the see-through bar stays and the app's own
  ground runs under the clock; the bottom cut came from Flutter reading the
  page height once, while the bar's inset was still 0, so the gap was never
  given back. Now any standalone-portrait gap of a status bar's size (18–64
  px) is given back, checked again at load / 0.3 / 1 / 2.5 s, and Flutter is
  sent a resize to measure again when it changes; flStatusBarRoom falls back
  to that gap while the inset is 0.
  (full_height_ios_test.dart).
  Solid black bar for everybody (owner, 04.12.2026, option A, approved
  picture): on a real iPhone the see-through bar still cut the app ~44 pt
  above the bottom, so the status bar is the solid black one again and the
  app runs whole to the bottom; the see-through bar only with the admin's
  switch "Saat zolağı şəffaf" turned on on his device (new key
  perf_translucent_bar_v2, an old saved "on" not carried over).
  The switch is GONE (owner, 08.12.2026, "A təsdiq": turned on on his
  iPhone it moved the whole page ~44 pt down — a gap on top, the floating
  bar pressed to the bottom edge): no "Saat zolağı şəffaf" in Ayarlar, no
  see-through block in index.html (flStatusBarRoom / flBottomRoom / fl-full
  removed); an old saved perf_translucent_bar_v2 is ignored. StatusRoom and
  status_bar_* stay and simply give no room.
  The ground behind the clock again (owner, 17.12.2026: "PWA ekranının
  yuxarısında fonun qara zolaqla kəsilməsi … Flutter 3.50+"): the cause of
  the 24.10.2026 tap shift was the 3.35 engine rewriting the viewport tag
  WITHOUT viewport-fit=cover; Flutter 3.50 keeps it (checked in the engine
  source: 3.47.9 no, 3.50.0 yes). So the app is built with 3.50.3
  (deploy.yml, autofix-ci.yml) and index.html's meta is black-translucent
  (no JS switch, no height tricks): at night the page's ground / the Yüklər
  picture runs up behind the clock, texts and buttons stay under it through
  MediaQuery.padding.top; by day the solid light bar ("default", dark
  clock). Checked in Chromium with iPhone 11 Pro insets (44 / 34): taps hit,
  the floating bar in place. 3.50 side notes: the app's date tables stay the
  3.35 ones (fixtures in test/fixtures), Flutter's debug-only ListTile ink
  hint is ignored in tests (list_tile_ink_hint.dart), tappedKey searches
  the whole tree (a page transition is no longer in the hit path).
  The bottom too (owner's screenshot, 17.12.2026: "Sadəcə aşağını
  düzəltmək lazımdır. Yuxarı hissəsi əladır" — the app ended ~44 pt above
  the bottom on a straight line, black under it): with the see-through bar
  iOS reports the Home Screen page short by the bar's height. index.html,
  ONLY when standalone + the meta is black-translucent + portrait: body
  (html.fl-full) as tall as the screen, and documentElement.clientHeight /
  visualViewport.height report the missing 18–64 px back (window.flBottomRoom,
  which pwa_guard.js's home-bar strip already reads); a resize makes Flutter
  measure again. The top is untouched. Checked in Chromium (screen 812,
  page 768, standalone): before 768, after 812; not yet on a real iPhone.
  Fixed the same night (owner's screenshots: the floating bar's labels cut
  off at the bottom): visualViewport.height is left as the browser gives it
  (on the iPhone it is already the full screen; adding the gap made Flutter
  3.50, which takes the larger of it and clientHeight, 44 pt too tall).
  The first-screen blur (owner: "Yüklər açılanda yuxarıda bulanıqlıq … yük
  kartını açıb geri qayıdanda yox olur"; not drawn by the app — Chromium
  shows a sharp header): a test, ONLY in the same standalone see-through
  mode — once the app's first frame is up (flHideSplash →
  flAfterFirstFrame), the page's address is written again unchanged
  (history.replaceState: no new entry, no popstate), as a navigation does.
  Taken out again (owner, 18.12.2026: it did not confirm the cause; no
  hidden navigation, index.html never changes the history). Measured
  instead (admin-only TopDiagProbe, Admin → AutoFix "Diag: Yüklər yuxarı",
  temporary): first open and back from a load card had the SAME safe area,
  sizes, viewport meta and asset; the shared top layer differed — first
  open only the opaque theme-color, after a page with an AppBar Flutter
  adds a transparent second theme-color (#flutterweb-theme rgba(0,0,0,0))
  and keeps it. index.html now puts that transparent theme-color
  (#fl-clear-bar) from the start, ONLY in the standalone see-through mode;
  the first theme-color (page_ground_web.dart) is untouched. Checked on the
  iPhone the same day: the blur stayed (owner) — taken out again.
  iOS 27.3 (owner's phone, 18.12.2026, Diag: envTop 0, window 768 of an 812
  screen): iOS starts the Home Screen page UNDER a solid status bar (the
  blur is gone with it), and the full-height block still stretched the app
  to 812 — the floating bar's labels were cut at the bottom on every page.
  Now the block acts only when the window really is the whole screen
  (|innerHeight − screen| ≤ 2, the iOS 27.2 case); otherwise it changes
  nothing (Chromium: 27.3-like window 768 → app 768, all five tabs whole;
  27.2-like → 812 as before).
  No status-bar-style tag at all (owner, 18.12.2026, test step 1: turbo.az's
  Home Screen app opens edge to edge on the same iOS 27.3; "bulanıqlıq geri
  qayıda bilər … sadəcə qara hissəsi bulanıq keçid olsa kifayət edir"):
  index.html has no apple-mobile-web-app-status-bar-style (day and night);
  the full-height block runs for any standalone page (still only when the
  window is the whole screen). To be checked on the iPhone after removing
  and re-adding the Home Screen icon; if it does not help, the tag returns.
  Result (owner's Diag, 18.12.2026 20:04, icon re-added): the same — window
  768 of 812, safe-area top 0, a solid bar over the clock; the bottom whole.
  The tag stays out for now (no difference either way). Test step 2 (owner,
  "A bəli"): in the Home Screen app only (navigator.standalone) index.html
  removes the base theme-color at start (Safari tabs, Android, computers keep
  it; the day script and page_ground_web.dart only update one if it exists);
  if the bar stays, this is taken out again (full_height_ios_test.dart).
  Result (owner's Diag, 19.12.2026 00:41, icon re-added, no theme-color on
  the page): the same window 768 / safe-area top 0 / solid bar — taken out
  again; index.html is back to the base theme-color for every page.
- Safari's bars fold on scrolling (owner, 19.12.2026, test B: "Bütün saytlar
  yuxarı sürüşdürülərkən alt üst panel yox olur … bizdə də olsun"): Safari
  folds its bars only when the PAGE scrolls, and Flutter keeps the page still
  (body fixed, touch-action none). ONLY in an iPhone / iPad Safari tab (never
  standalone, Android or computers) index.html (#fl-safari-bars) lets the page
  scroll 160 px: while it is under 40 px the body takes vertical pans
  (pan-y), so the first upward swipe scrolls the page (Safari folds its bars;
  the list does not move with that swipe), then every touch goes to the app
  as before; a tap on the folded bar brings it back. Checked in Chromium
  (iPhone touch): swipe 1 = page 160 px, swipe 2 = the list, tabs open, no
  errors; Safari's own folding only on the iPhone. Taken out if it does not
  work there (full_height_ios_test.dart).
  Both taken back (owner, 19.12.2026, after the research on Safari 26/27 and
  Flutter's fixed page: "Belə qalmasın. Öncəkinə dönək" — Sınaq B + status
  teqi): index.html is exactly as before test step 1 — the black-translucent
  status-bar tag (day: "default"), the full-height block only with it, no
  page scroll in a Safari tab (Safari's bars stay as before). The Home Screen
  icon must be removed and added again to take the tag.
  Everything since 18.12.2026 15:00 Baku taken back (owner, 19.12.2026:
  "Saat 15:00-dan bəri etdiyimiz bütün şeyləri geri qaytar. Test üçün əlavə
  etdiyimiz şeyləri saytdan götür … donma baş verir"): #363–#366 undone; the
  temporary measuring aid is GONE (TopDiagProbe, core/perf/top_diag*.dart,
  the Yüklər metrics listener, window.flTopDiag, top_diag_test); kept only by
  the owner's choice ("Qalsın"): #362's wholeScreen fix (iOS 27.3: the
  floating bar's labels not cut).
  The bottom on iOS 27.3 with a fresh icon (owner, 19–20.12.2026: the top
  behind the clock, but the app ended ~44 pt above the bottom on every page,
  night and day): the full-height block also stretches when the page starts
  behind the clock (env(safe-area-inset-top) ≥ 18, window 768 of 812); the
  solid-bar case (inset 0) is left alone; it no longer reads the tag's live
  value (the day script sets "default", iOS keeps the install-time style).
  Only the page height changes — the top is untouched (full_height_ios_test).
- Night (dark) theme is the default and its look never changes; Day
  mode (owner, 18.10.2026) is chosen in Settings and kept on the device.
  Also on the Profil header (owner's picture, 17.12.2026: "gecə gündüz
  düyməsini bura yerləşdir. Ayarlarda olması tapılmasını çətinləşdirir"):
  DayNightToggle (core/widgets/day_night_toggle.dart) left of the bell — by
  day the orange capsule with the sun and the white knob on the right, at
  night the dark capsule with the moon and the knob on the left; a tap
  slides the knob, then chooseTheme (the same as Ayarlar, which keeps its
  choice); the "Profil" title only shrinks when the row is too narrow
  (day_night_toggle_test.dart).
  No white band over the clock while switching (owner, 20.12.2026: on the
  iPhone, night → day, the status bar went white over the still dark page for
  a moment; the reload stays — "Gecə gündüz ekranı yüklənsin"): iOS paints
  the status bar with body's background (WebKit's edge rule: the fixed,
  viewport-sized body) and keeps the old page on screen until the new one is
  drawn; chooseTheme no longer calls AppColors.use before the reload, so
  html / body keep the old ground until the reloaded page sets the new one
  (index.html's day script, AppColors.use at start). Checked in Chromium: at
  unload body was #FFF before, now the night ground (theme_test.dart).
  Yüklər's background (owner's pictures, 17.12.2026: "Xəritə çıxarılır.
  Yerində gecə və gündüz üçün bu şəkillər əvəz edir … rəsmi bütün arxa fon
  olaraq düzəlt"): on the phone the live map and the cloud pictures are gone;
  the owner's road pictures (assets/images/home_road_night.jpg /
  home_road_day.jpg) stand behind the WHOLE Yüklər page, fixed while it
  scrolls (HomeRoadScene, its own layer); the map's room stays
  (home-road-room), so the counters, CANLI, İş Mərkəzi and "Yük əlavə et +"
  keep their place. Night: the whole picture. Day (owner's choice B:
  "gündüz şəkil yuxarıda, aşağı ağa keçsin"): the picture on top turning
  white under the truck, and white over it as the page scrolls (260 pt), so
  the dark day texts stay readable. The computer keeps its moving map
  (home_road_scene_test.dart).
  The picture sooner (owner, 21.12.2026, video: it came ~0.4 s after the
  first screen): opened on Yüklər on a phone, index.html (<script
  id="home-road-preload">) fetches ONLY the saved mode's picture (day /
  night) at low priority before the app starts; the app takes it from the
  browser. Measured (CPU ×4, slow network): main.dart.js and the first
  screen unchanged, the picture's wait 1.8 → 0.9 s; other pages, the
  computer: nothing fetched (home_road_preload_test.dart).
  Night scrolls (owner, 17.12.2026: "Gecə fonunu sürüşən et. Rəsm sabit
  qalmasın"): at night the picture moves up with the page by exactly the
  scrolled distance (a pull-down never moves it down), its lower edge fading
  into the page colour; the day stays choice B. "CANLI" is gone from the
  phone's Yüklər page (owner, 17.12.2026: "Canlı knopkasını sil"); the
  counters keep their place; the computer's map keeps its badge.
  Night colours (owner, 29.10.2026, 0076): only the admin changes them,
  in Admin → Dizayn və Rənglər (Klassik FreightLink = the old night,
  Bordo Premium, own named combinations; Önizlə on one device, Yayımla
  for all, Əvvəlki temaya qayıt, Sıfırla). AppPalette.light (day) never
  changes; status colours, VIP gold, WhatsApp and pictures keep theirs.
  Colours only via `AppColors` / `ChatColors` (palette getters, see
  `app_theme.dart`), never hard-coded. App font: Arial (Liberation
  Sans). 6 languages: az, tr, en, ru, ka, zh — every new text in all six.
  The chosen language is also kept on the account (users.preferred_lang,
  owner 04.11.2026): a signed-in user gets it in every browser / the Home
  Screen app; a new choice is written to both; zh stays on the device.
  Font weights (owner, 25.10.2026, Turbo.az-like): text, names, routes,
  cities, dates, technical data, filters w400; buttons / active choices
  w500; prices and main headings w600; w700+ only for VIP / PRO badges and
  the ad banner (guarded by test/typography_weights_test.dart).
- Ad banner layout 1200×400 coordinates never change.
  The wide ad banner is no longer shown on the Loads page (owner,
  23.10.2026); ad templates are not deleted (history is kept).
- Loads page (owner, 22–24.10.2026): picture tiles 169 pt wide (147 pt
  owner's picture + 15 %, 24.10.2026), readable text, two in a row, 3 mm apart, no panel behind; one flow
  in pairs (only the last card may stand alone). Chessboard order: load–VIP,
  VIP–load, load–VIP … (owner, 24.10.2026); the VIP order moves on every
  few minutes so each VIP comes to the front; same logic on the computer.
  One load per row on the phone (owner's design approved 17.11.2026 —
  replaces the two tiles there; the computer keeps its tiles):
  CargoListRow — NO load picture; on the left the heart in a round button
  and under it the poster's own profile picture (else the initials) in an
  accent ring; the route with flags in bold (w600); a thin line; "22 T |
  <the load type's own truck icon> Ref | 📅 3 noy" (capital T, no icon
  before it; the tile's short type name rowKindLabel; tonnes and date
  whole, the line scales down only on a very narrow phone); the price in
  AppColors.accent with the currency under it behind a thin upright line,
  Premium / VIP marks over it, ›; kPhoneLoadColumns = 1, so the order is
  load, VIP, load, VIP …. Tested for 6 languages × 320–390 pt × 125 %.
  The computer too (owner, 23.12.2026: "Yüklər kompüterdə telefondakı yük
  kartı formasında görünsün. İstifadəçi şəkil seçsə belə ön səhifəyə karta
  çıxmasın"): the same CargoListRow, as many side by side as fit at ~360 px
  (2–5), equally tall; a load's own picture shows only on its page, never on
  a first-page card. The computer's Daşıyıcılar tiles are unchanged.
  Less clutter (owner's picture, 21.11.2026): the heart and a new "Paylaş"
  stand as two round buttons half over the card's upper right edge
  (kRowButtonsLift); the route runs the whole width on top; the poster's
  picture stands left of the second line (the thin line + "22 T | <icon>
  Ref | 📅 30 noy"); price, marks, icons, › unchanged. Paylaş = the phone's
  share sheet (Web Share: route · price + https://tirlink.app/#/cargo/<id>),
  else the link is copied ("Link kopyalandı ✓"); the computer's tiles
  unchanged. Later the same day (owner's pictures): Paylaş opens "Sürücü
  seç" (cargo_share_sheet.dart) — my Maşınlarım drivers (linked accounts
  only, once each with their plates; typed-only names left out), search by
  name / plate, one picked, "Sürücüyə göndər" = a message in Mesajlar
  (direct chat) with the load in one line + its link; WhatsApp (wa.me) and
  "Başqa yolla" buttons; no drivers = the link shared at once. A TırLink link
  in a chat opens the page in the app (appPathOf → go), others outside. The
  İrəli çək / VIP / Premium marks stand left of the heart on the card's edge
  (no longer over the price); loads still take no "Önə çıxar" (0102 stays).
  The load page's contact panel (owner's picture, 20.12.2026: "Yük kartı
  açıldıqda aşağı hissədə əlaqə üçün panel … TIR Bazarı elan səhifəsindəki
  kimi"): /cargo/:id opens full screen over the tabs (root navigator,
  DeskFrame — no floating bar over it; back = Yüklər at the same place) and,
  on the phone for a load that is not one's own, CargoContactBar stands at
  the bottom: Zəng et (the released number; a visitor signs in; a hidden
  number = PhoneHiddenNote, no call button) · Mesaj yaz (openCargoChat, the
  load chat) · Təklif et (owner's choice "Pəncərə açılsın": a window with
  price in the load's currency + note; "Daşıyıcı" asked first when off; a
  pending offer is updated, not doubled; "Təklifiniz göndərildi ✓"). The
  page's contact card and offer form stay; the computer is unchanged
  (cargo_contact_bar_test.dart).
  Later the same day (owner: "1-A, redaktə et və digər idarə düymələri,
  kompüter olduğu kimi qalsın, təkrarçılıq olmasın"): on the phone one's OWN
  load gets its management buttons (Redaktə et …) in the same bottom panel
  (CargoBottomPanel) instead of the contact bar; the page no longer repeats
  the contact card, "Mesaj yaz" button, offer form or owner buttons (the
  bar has them; Şikayət et and Daxil olan təkliflər stay); the offer window
  also shows the earlier offers and "Təklifi geri götür" for a pending one.
  The computer keeps the old page.
  The phone's Loads page top (owner, later 17.11.2026: "xəritənin sonu
  kəskindir … iş mərkəzi və digərlərini qaytar yerinə"): the old map
  section as before — the logo, slogan, heart and profile picture over the
  cloud scene, the map with "CANLI" and the three counters, the clouds
  below with İş Mərkəzi and "Yük hovuzu +" — only the map's animation is
  lighter: LiveMap routes: false (only the city lights blink, no trucks /
  roads / bursts, a calm timer every 66 ms; the computer keeps its moving
  map); the load-type tiles open on the page ("yük növü bölməsini geri
  qaytar, açıqda dursun"); route search; Yüklər | Daşıyıcılar; the title
  with "n nəticə"; "+ Boş maşın əlavə et" over the Daşıyıcılar list. The
  map's add button reads "Yük əlavə et +" (home_add_load; owner,
  17.11.2026: "Yük hovuzu yerinə Yük əlavə et yazılsın") and the second
  "+ Yük əlavə et" over the loads list is gone. The computer's page is
  unchanged.
  The map's counters (owner's pictures, 22.11.2026, approved mockup): three
  capsules top right above "CANLI", in this order — aktiv yük (accent) ·
  qeydiyyatlı istifadəçi (blue; user_profiles is_active, visitors too) ·
  Daşıyıcılar bölməsindəki daşıyıcı (green; active empty_truck_ads), each an
  exact server count (one row sent). StatCapsule: dark card ground, a 1.6
  border in its colour, the icon in a tinted circle, the number white w600
  with a comma between thousands (statCount, "11,280"); 22 pt tall, 66 pt
  the least width (the picture's size), a longer number widens it; the row
  only shrinks (FittedBox) on a very narrow phone, never cut; the name on a
  long press (Tooltip). A tap: loads → the list, carriers → Daşıyıcılar.
  The computer's three stats follow the same order and data (its look
  unchanged). The old "Son 24 saat" counter is gone.
  Place (owner, 23.11.2026: "sol tərəfə … yazının həmən altında, Canlı sağ
  tərəfdə eyni hizada"): the capsules start at the slogan's left edge (16)
  right under it (kStatRowTop), "CANLI" stands on the same line on the right
  (LiveMap badgeTop: kStatRowTop); kStatRowRightRoom keeps its room, so a
  long number only shrinks the capsules, never runs under "CANLI".
  Above the map (owner's picture, 23.11.2026, later): the counters' line
  (stat-row) stands in the top cloud scene right under the slogan, the map
  starts below it; "CANLI" there is a LiveCapsule (the capsules' height and
  look, a full green border, the breathing light; still for less motion) and
  the map draws no badge of its own (LiveMap showBadge: false); a long number
  only shrinks the capsules. The computer is unchanged. Later the same day
  (owner's marked picture): the counters never run past the slogan's right
  end ("Yüklər dünya üzrə hərəkətdədir"; statRowMaxWidth = the slogan's
  drawn width, text size included — a longer row only shrinks) and "CANLI"
  is exactly a counter's size (StatCapsule.minWidth × height).
  The top cloud scene reaches the top of the page (owner, 10.12.2026, "A"):
  the top picture is only ~74 pt tall at the screen width, the title area
  taller, so a band of the page colour (the published night palette's grey)
  stood over it with a straight line; now the picture's own sky (the colour
  of its top row = AppPalette.dark / light hero, CloudSceneUpward) fills the
  area up to the top; the picture stays where it was, on the map; the
  bottom scene, the top 36 pt fade and the computer are unchanged
  (cloud_scene_upward_test.dart).
  Daşıyıcılar cards (owner's picture 1, 17.11.2026 — replaces the rows
  there; the Loads rows unchanged): EmptyTruckCarrierCard — the carrier's
  own picture (profile photo / company logo via UserAvatar, else the
  initials) in an accent ring, name + the real blue badge + a green
  "● Boşdur" pill right after them (owner's mark, 17.11.2026; on every
  active ad, one's own too), a rating ONLY
  when a real one exists (none yet — nothing made up), heart on another
  carrier's card, divider, the route with flags + ›, the chosen kind's own
  icon (categoryIconAsset) + "Tent • 20 T" | 📅 "Bu gün hazırdır" / "25
  noyabrdan", then "Zəng et" (accent) + "Mesaj" (a visitor signs in first;
  no / hidden number = only Mesaj; one's own ad = Redaktə et). The
  information opens the ad page; the buttons work on their own. "Aktiv
  daşıyıcılar · n nəticə", "+ Boş maşın əlavə et" right above the cards
  (the orange + under the map stays) with "Mənim elanlarım (n)". Tonnes
  always with a capital T (et_free_tons "20 T boş"). Profile photos are
  shrunk at upload (1024 px, quality 85).
- Promotions "Önə çıxar" (owner, 25.10.2026, Turbo.az-like; TIR Bazarı
  0066, Loads 0067): İrəli çək (1/3/5/10 lifts = 3/6/9/15 AZN, first at
  once then every 24 h), VIP (1/5/15/30 days = 5/15/25/40 AZN, daily
  lift), Premium (1/5/15/30 days = 7/20/45/60 AZN, top of the feed, daily
  lift, VIP for the same days). The owner's icons (green arrow, V diamond,
  crown) sit next to the price / city line instead of any frame or seal.
  Paid by the existing card checkout; admin edits prices.
  A load takes no advertising (owner, 07.11.2026, 0102): no "Önə çıxar" on
  a load (Yüklərim / the load page); a TIR Bazarı ad's Premium has no place
  cards (server refuses Yüklər); paid promotions run to their end, nothing
  deleted. Yüklər shows only the parks / services / shops whose Premium
  chose it (0103).
- Daşıyıcılar — empty truck ads (owner's picture, 13.11.2026, SQL 0118):
  under the route search on Yüklər two equal buttons "Yüklər | Daşıyıcılar"
  (loadsSectionProvider; Yüklər first). Yüklər works exactly as before;
  Daşıyıcılar shows only empty truck ads (own table empty_truck_ads, never
  cargo; the old fleet table "trucks" is not used), two in a row like the
  loads (truck picture of its type, "BOŞ", route "🇦🇿 Bakı → 🇹🇷 İstanbul" /
  "→ istənilən istiqamət", "📍 Bakı, Azərbaycan", "20 t boş", truck, "İndi" /
  date); the route search (from = where the truck is, to = where it goes,
  "any direction" fits all) and the load-type tile (QRUPAJ = takes groupage)
  filter it; "Mənim elanlarım (n)" above. The orange + under the map keeps
  its place; on Daşıyıcılar it reads "Boş maşın əlavə et" and opens
  /trucks/new (computer the same). Form (one page): 1) where now — town
  picker, "Xəritədən seç", "Hazırkı yerimi təklif et" (GPS shown only as a
  suggestion, used after "Bu yeri istifadə et"); 2) where to or "İstiqamət
  fərq etmir"; 3) truck type, free tonnes (0–100), load / body kinds;
  4) İndi or date + time; 5) phone + WhatsApp from the profile / the last
  ad, changeable; 6) "Boş maşın elanını paylaş" → Daşıyıcılar + green
  notice. Ad page /trucks/:id: route, now at, going to, truck, tonnes,
  kinds, free, contact (call / WhatsApp sheet, Mesaj yaz = direct chat);
  the owner: Redaktə et, Aktivliyi dayandır / Aktiv et, "Maşın doldu"
  (asked first; gone from the list, re-activate later); nothing deleted.
  Server: empty_truck_save / empty_truck_set_status check every field and
  the owner (admins change status, logged); visitors read active ads
  without phone / WhatsApp columns and see "Əlaqə üçün daxil olun".
  Later the same day (owner's picture): only the chosen button of "Yüklər |
  Daşıyıcılar" has the frame (no second frame); a heart on another
  carrier's card / ad page puts him in Bəyəndiklərim → Profillər
  (user_favorites 'user', no heart on one's own ads); Profil → Mənim
  fəaliyyətim → "Mənim boş maşın elanlarım" (/trucks/mine) with a menu per
  ad (Redaktə et · Dayandır / Aktiv et · Maşın doldu), as on the ad page.
- Deleted users and "Hesabı sil" (owner, 13.11.2026, SQL 0119): every ad of
  a deleted user leaves the lists (_hide_user_ads: loads hidden + paused,
  TIR Bazarı inactive, service / shop suspended, vacancies closed + hidden,
  driver profile off + hidden, empty trucks paused) — admin_delete_user
  and the users deleted before; nothing is deleted. Profil → Şəxsi
  məlumatlarım has "Şifrəni yenilə" (/change-password) and "Hesabı sil"
  (typed SİL / DELETE …, delete_my_account('DELETE'): the same as the
  admin's delete + the e-mail freed, Google link and sessions removed,
  sign-in banned; never for admins / the Founder; audited).
  "Hesabı sil" is shown to admins too; for them a tap only says that an
  admin's account is not deleted this way (owner, 13.11.2026).
  "Hesabdan çıxış" asks first (owner, 24.11.2026: "basan kimi anidən
  çıxmasın"): "Hesabdan çıxmaq istəyirsiniz?" with Xeyr · "Bəli, çıx"
  (confirmSignOut, widgets/sign_out_confirm.dart); only Bəli signs out, Xeyr
  / a tap outside / back stays (sign_out_confirm_test.dart).
- Reset-password e-mail (owner, 13.11.2026): the Supabase "Reset password"
  template links to https://tirlink.app/#/reset-password?token_hash=…&type=
  recovery (docs/RESET_PASSWORD_EMAIL.md) so the link works in any browser
  (Gmail's, Safari, the Home Screen app), not only the one that asked.
  A refused link (owner, 21.11.2026: "şifrəni sıfırla basdıqda bu səhifəyə
  yönləndirilir"): Supabase sends an expired / already opened link back as
  "#error=…&error_code=otp_expired" — the router now opens /reset-password?
  link_error=1 (urlHasAuthLinkError; a cancelled Google sign-in is left
  alone), which says the link is used / expired, that only the NEWEST
  e-mail's link works, and has "Yeni link göndər" + "Girişə qayıt" right
  there (no second notice on top). Such a link means the e-mail still uses
  Supabase's default {{ .ConfirmationURL }} — the token_hash template
  above is what keeps mail scanners and other browsers from using it up.
  The language (flag + AZ / RU …, AuthLanguageButton → the Ayarlar picker)
  stands at the top right of the login, register and reset pages.
- Təklif və iradlar + problems for the admins (owner, 13.11.2026, SQL 0120):
  Profil → Hesab və görünüş → "Təklif və iradlar" (/support: Təklif / irad ·
  Ödəniş problemi · VIP / reklam problemi, text, Göndər → green "Təşəkkürlər!
  Adminlər qeydinizi nəzərə alacaq."); "Ödənişlə problem var? Bildir" on the
  payment sheet (with the payment). support_reports, written only through
  support_report_submit (own payment only, 10 an hour), read: own / admins.
  The server also finds LIVE payment problems itself (failed 30 days, unpaid
  > 30 min, paid but the VIP / Premium / İrəli çək / verified order not
  'paid'), once each. Admins: Profil → admin card → "Bildirişlər" with the
  red count of new ones (/admin-reports: Yeni · Baxılır · Həll olundu ·
  Hamısı; Mesaj yaz to the user, Maliyyə for the finance owner; status
  changes logged in the Audit Log). Nothing in payments / ads is changed.
- İş Mərkəzi — SmartMatch (owner, 26.10.2026, 0069): the approved icon
  (two people, arrows; no background, no frame) with "İş Mərkəzi" under it
  on the Loads map, right under the "CANLI" badge (owner, 27.10.2026; the
  computer has it in the top bar) and a row in Profil. Two independent sides of one account: "İş axtarıram — Sürücü"
  (orange) and "İşçi axtarıram — Sahibkar" (blue). Documents / skills
  ✓ / ✗ / not given (never mixed); requirements Mütləq / Arzuolunan; the
  match percentage only informs — nobody is hidden for a missing
  requirement ("Bütün …" lists everybody). Phone hidden by default (server
  decides), lists only for signed-in users, published at once, an admin
  can hide / show. Chat = the existing Mesajlar.
  Forms (owner, 28.10.2026, pictures 2 and 3, 0072 — replace the 4-step
  wizard of 26.10.2026): one page each, scrolled down, NO "Sürücü |
  Sahibkar" switch on them (chosen on the home page); banners from the
  owner's pictures. Employer: company, work countries (flags, Avropa
  İttifaqı, Başqa), transport (truck pictures, several), licence
  categories B · C1 · C · CE · D1 · D · C1E · D1E · DE, experience, age
  range, documents, skills (compact), extra requirements, İş rejimi
  Daimi · Müvəqqəti · Uzun marşrut · Regional (several at once, 0073),
  salary min–max or
  Danışılacaq, contact (Yalnız mesajla by default) → "Tələblərimi
  yerləşdir". Driver: the same choices about himself → "Profilimi dərc
  et". A ticked document or category = Mütləq (employer) / has it
  (driver), a ticked skill = Arzuolunan. QRUPAJ is not a vehicle.
  İş Mərkəzi home (owner, 28.10.2026, picture 1): orange "Sürücü — Profil /
  Elan ver" and blue "Sahibkar — Vakansiya yerləşdir" cards, "Uyğun
  təkliflər" (SmartMatch), "Mənim elanlarım" (edit, on / off, delete kept),
  "Aktiv elanlar" (vacancies + drivers in one list, Filtrlə); a tap opens
  the ad page /jobs/v/:id · /jobs/d/:id.
  Home design (owner, 29.10.2026 picture): blue "Sahibkar" card left,
  orange "Sürücü" right; "Uyğun təklif" shows the best match (Hamısına bax
  = the rest); "Elanlar" with Sürücülər (n) · Vakansiyalar (n) tabs
  ("Hamısına bax" = both, all); "Mənim elanlarım" is one card ("n aktiv
  elan") that opens /jobs/mine with all the controls (on / off, edit,
  delete, applications).
  "Elanlar" (owner's picture, 05.11.2026): under the heading two side-by-side
  choices — left "Sürücü axtarılır" (employers' vacancies), right "İş
  axtarıram" (drivers looking for work; only truck work: TIR / fura / lorry,
  no bus- or machine-only profiles) — with counts, then two-column
  square-ish cards (4 on the home page; Hamısına bax / Daha 20 = all of the
  chosen side — drivers and employers are never mixed, owner 05.11.2026).
  By role (client view): a driver (profile, no vacancy) sees only
  vacancies, an employer (vacancy, no profile) only drivers; both or none:
  both. The role cards and Uyğun təklif stay as they were.
  PR 2 (owner, 28.10.2026): "Müraciət et" on a vacancy, "İş təklif et" on a
  driver, "Müraciətlər və təkliflər" (/jobs/applications: Göndərildi ·
  Baxıldı · Danışıq gedir · İşə qəbul edildi only when BOTH confirm ·
  Rədd edildi · Bağlandı) and the bell with job notices
  (/jobs/notifications) — the server rules of 0069, no extra SQL.
- Age (owner, 28.10.2026, 0074): picked at registration (required, 16–90)
  and set / changed in Profil; stored as users.birth_date (1 January of
  the year), private (not in user_profiles); the İş Mərkəzi driver form
  starts with it.
- Load types (owner, 25.10.2026, 0063): 13 choices — the first 7 never
  move (TENT … SİSTERN), then Qazel · Manipulyator · Evakuator · Furqon ·
  Lowbed · Avtodaşıyıcı. A second tap on the chosen tile takes the choice
  off (owner, 11.11.2026 — "Sıfırla" no longer needed for it; big / small
  and the route stay); another tile changes it. The chosen tile (or QRUPAJ) is kept on the
  device per account and brought into view on open; big / small is not
  kept. Typed spellings ("Tent", "soyuducu reff", "Qazel" …) are matched
  by `truckCategoryOf` — stored loads are never rewritten.
  One load = one tile (owner, 23.12.2026: "bütün ikonların seçimə uyğun elan
  göstərməsi … bir birinə qarışmasın", choice A): a load is only under the
  tile whose icon its card shows (cargoPictureCategory) — groupage only under
  QRUPAJ, also when an older one carries a truck type (matches +
  fetchByCategory groupage = false); on the load form QRUPAJ and the truck
  types take each other off. Stored loads and Daşıyıcılar unchanged; no SQL.
- Text size (owner, 24.10.2026): 5 steps 1—2—3—4—5 in Profil and in
  Settings (90 / 100 / 108 / 115 / 125 %), kept on the device; 2 = normal
  (the default look). Load page text is larger (info rows 15/17).
- TIR Bazarı phone page (owner, 24.10.2026): no VIP row under the banner;
  VIP ads stand among the ads in the same chessboard order as the Loads
  page (ad–VIP, VIP–ad …, VIP order moves on every few minutes). No gold
  frame or seal on the picture (Premium / VIP marks instead, 0066); rows
  grow with the text size so cards never overlap.
- TIR Bazarı catalogue (owner, 25.10.2026, 0064): ~130 brands; categories
  TIR · Orta yük · Kiçik yük · Qoşqu · Yarımqoşqu · Tikinti · Digər; brand,
  model, category and body type (optional chips in the form) are separate.
  Other spellings ("Mercedes", "КАМАЗ", "FH-16") are joined by
  `canonicalMarketBrand` / `market_name_key` — stored ads never rewritten.
  Logos only with a recorded source (docs/brand_logos.md), otherwise the
  letter square; 48 brand logos (Simple Icons, car-logos-dataset, 3 from the
  owner — Mərhələ 3, 25.10.2026),
  on a white plate in day and night, also in the computer's brand list.
- TIR Bazarı filter (owner, 25.10.2026, 0065): 12 popular brands with logos
  on top (Mercedes-Benz · DAF · Scania · Volvo · MAN · Renault · Iveco ·
  KAMAZ · Schmitz Cargobull · Krone · Kögel · MAZ). Optional per ad:
  Satışdadır / Sifarişlə (empty = in stock), wheel formula (not for
  trailers), equipment (Retarder · ADR · Kondisioner · Yataq), Vuruğu
  yoxdur / var — in the form, the filter, the ad page and on the computer.
  In the filter sheet Marka and Model are only picked, never typed (owner,
  23.11.2026: "yalnız seçilə bilər, yazılması düz deyil"): Marka is a closed
  list (Hamısı + the type's brands; a brand from an earlier search stays),
  the popular tiles set it; Model = the brand's model chips, or a closed list
  when the catalogue has none. The search page (Marka → Model) is unchanged.
- Admin → "Test məlumatlarını sil" (owner, 02.11.2026, 0083): admins
  only (server `_require_admin`, typed SİL) delete fake test profiles,
  loads, services, TIR Bazarı sale ads, job ads and TIR parks (0084) for good. A user goes
  with everything ("Hamısını sil": account + sign-in, loads, services,
  parks he added, ads, chats and messages also with real people,
  comments, bookings, test payments); never oneself, the founder or
  another admin; every deletion in the Audit Log.
- Profil keeps every card built while scrolling (kProfileCacheExtent,
  owner 16.11.2026: rows "jumped" on the way back up).
  Shown once, whole (owner's screen recording, 21.12.2026: after a reload
  Profil showed "T" and an empty cover, then the photo / cover, and an
  admin's card switched from "Admin idarəetməsi" to "Baş admin idarəetməsi"
  with a new Maliyyə row — the cards below moved): the page keeps its
  spinner until its own profile, profile_details (cover), the roles, the
  UTEP card and (admins) the head / finance flags have answered, at most 2 s
  (HoldUntilReady, core/widgets/hold_until_ready.dart); once shown it stays.
  The pictures themselves still load on their own; no new requests, no SQL
  (hold_until_ready_test.dart).
- Profil (owner's two-screen design, 04.11.2026): the card on the Profil tab
  itself has the cover on top (the existing profile_details.cover_url and its
  editor) with the photo half over its edge, name, roles, country, badges; then one
  entry each — "Şəxsi məlumatlarım" (/profile/personal: name, e-mail,
  phone, birth date; owner 09.11.2026: the saved name stays on the card on
  top, no pencil there; below in this order 1) Ad Soyad / Şirkət adı field
  (emptied = faint placeholder) 2) e-mail 3) phone 4) birth date, and
  "Yadda saxla" at the bottom saves the name), "Mənim fəaliyyətim" (/profile/activity: roles 2 × 2 +
  Yüklərim · Servisim · Səhifəm və kataloqum · İş Mərkəzi · Reklam
  sifarişi), "TIR Parkı" (/profile/tirpark: manage, work, bookings, with the
  red count); "Baş admin idarəetməsi" (Maliyyə, Admin Panel) for the
  Baş admin = an admin who is the finance owner (is_finance_admin) or the
  Founder (founder_ids); every other platform admin (users.role = admin,
  appointed by the owner) gets "Admin idarəetməsi" with Admin Panel and
  opens /admin (owner, 04.11.2026, later the same day); Maliyyə only for the
  finance owner; then
  "Hesab və görünüş" (text size, Ayarlar, Hesabdan çıxış).
- Servis / TIRPark "Önə çıxar" (owner, 04.11.2026, 0093): the TIR Bazarı
  sheets (İrəli çək · VIP · Premium), packs, currency and card checkout; own
  prices per section (Admin → Servislər → "Önə çıxar qiymətləri", Admin →
  TIRPark), started from the Loads prices. The area is the service's / park's
  own place on the map (no country choice): promoted first in the Servislər
  list + map / the TIRPark map + list (100 km), with the "Reklam" mark; a tap
  opens the service / park page. Never shown among Loads. Only the service's
  owner (approved, active, real map place) or the park's approved manager
  (approved park) orders; applied only after a verified payment. The park
  owner's panel has "Parkı önə çıxar — reklam ver" on Ümumi (owner,
  05.11.2026); 0095 adds any missing pack with the standard Loads prices
  (never changes an admin's price) and reloads the API.
  Premium places (owner, 07.11.2026, 0103 — replaces 0102's map cards): a
  park's / service's / shop's Premium is always on its own map (as 0093)
  and its sheet has two cards side by side — TIR Bazarı · Yüklər bölməsi
  (one or both; nothing chosen = no order); price: one place = its own
  Premium price, both = + the Yüklər Premium price for the same days (no
  such pack = blocked, no made-up price); after a verified payment TIR
  Bazarı / Yüklər show it as the ad card (owner's picture, 07.11.2026):
  one low card across the page (the owner's size, then 20 % smaller overall: 90 pt tall at normal text, smaller texts / icons / button; was about a quarter of its
  width tall; grows only with the text size) with an orange glow — picture left (its
  photo / background / logo, else the default picture), "REKLAM", the
  kind's icon + name, one line about it (description / specialty, a park's
  amenities; nothing made up), 📍 city · km (km only when the user's place
  is already known; no GPS asked) and an orange "Profilə bax ›"; several =
  swiped with dots; on TIR Bazarı under the search box, on Yüklər above the
  tiles and exactly as wide as the two load cards (never past their edges); a tap opens its page.
  TIR Bazarı ads never pick Yüklər; İrəli çək / VIP unchanged.
- Profile backgrounds (owner, 05.11.2026, 0096): Park, Servis and Mağaza
  (the seller's page, profile_details.cover_url) share one flow — "Fon
  şəklini dəyiş" on the background for the owner only (park: its approved
  manager; service: its owner) → a bottom sheet "Fon şəklini seç":
  "Şablonlardan seç" (active admin templates of that section) or "Öz şəklini
  yüklə" (+ "Yerini düzəlt") → the frame preview (move / zoom) → saved. The
  park page (owner's design): background, round park picture half over its
  edge (tir_parks.logo_url, the manager's own picture, separate), name,
  "Şəkillər · n/10" (gallery stays admin-only), amenities, Yer
  rezervasiyası (unchanged), phone card (Zəng et), route card (Marşrut).
  Admin → "Fon şablonları": add (picture, name, Park / Servis / Mağaza),
  edit, Aktiv / Passiv, delete (profiles keep a deleted template); server
  checks + Audit Log. On TIRPark a tap on a park's name or picture opens its
  page (owner, 05.11.2026); the rest of the card selects it.
- Premium map markers (owner, 05.11.2026): promoted (0093) parks, services
  and shops get the owner's gold icons (assets/images/premium: park, service,
  shop = a service selling spare parts, category spare_parts), 20 % bigger
  than ordinary markers (which stay as they were), never clustered, "Premium"
  label for the Premium tier. 1 s after the map is ready they drop once onto
  their own coordinates (short fall, squash, one small bounce), one after
  another; moving the map never replays it. The switch on both maps is
  Parklar | Servislər | Mağazalar (Mağazalar = the services map filtered to
  spare_parts, /services?shops=1). TIR Bazarı has no map. On Mağazalar no
  service parts show (owner, 05.11.2026): no category chips, no Usta /
  Servis / Evakuator legend or filter, shop words ("n mağaza", "Mağazam"),
  the + reads "Mağaza əlavə et"; the filter keeps the shops.
- Map "+" buttons (owner, 06.11.2026): each section its own form — Servislər
  "+" → /service-join (Usta / Servis mərkəzi registration), Mağazalar "+" →
  /service-edit?kind=center&shop=1 (the same one-per-owner service form with
  spare_parts ticked; an existing service gets the category added).
  Mağaza kind first (owner, 09.11.2026): on Mağazalar both the map "+" and
  the list's "Mağaza əlavə et" open /shop-join (ShopJoinScreen, the look of
  "Usta / Servis kimi qoşul"): "Mağaza" → that shop form as before,
  "İşlənmiş ehtiyat hissələri" → the same form with shop_used ticked
  (&shopKind=shop_used, only shop_* kinds taken). Servislər's "Usta kimi
  qoşul" and "+" keep /service-join.
  "Park rezervasiyalarım" (Rezervasiyalar və statuslar) stands on Profil
  right under "TIR Parkı"; its screen unchanged.
  OSM map data (owner, 11.11.2026, 0117): Azerbaijan shows ONLY the
  platform's own parks (no OSM object with AZ / inside its border is ever
  stored); in Europe and Asia OpenStreetMap places marked for lorries
  (amenity=parking / highway=rest_area|services + hgv=yes|designated|only,
  not private) show on the TIRPark map as a blue "P" pin with "OSM", from
  zoom 7, one screen at a time (osm_truck_parks_in_bounds, ≤ 400, 0.5° grid,
  0.4 s after the map stops, 10 min cache), never in "Yaxınlıqdakı parklar"
  and hidden while a facility filter is on. A tap opens a sheet: name (or
  "TIR dayanacağı"), "Xəritə məlumatı", only the source's facts (fee,
  capacity:hgv, hours, operator, toilets / shower / guard / light), "not
  checked by the platform, no booking", Marşrut, "© OpenStreetMap ·
  ODbL"; admins "Gizlət" (logged). Own table osm_truck_parks (source_id =
  OSM id, upsert = no duplicates, unseen 120 days = not shown, nothing
  deleted), apart from tir_parks: no booking, management, reviews, promo
  or favourites. An OSM object within 150 m of an approved platform park is
  not shown. Data comes in bulk from Geofabrik extracts monthly (phase 1:
  Europe, TR, GE, RU, KZ, UZ, KG, TJ, TM, IR; the rest of Asia = group
  asia-rest, by hand); the app never asks an outside API; public Overpass is
  not used. Admin → TIRPark → "Xəritə məlumatı" shows totals per country.
  Users add NO parking spots (owner, 07.11.2026, 0100): no "Dayanacaq
  əlavə et" in Profil → TIR Parkı, no /tirpark?add= mode; the map's
  "TIR parkı əlavə et +" stays and opens Profil → TIR Parkı (Park
  işlədirəm · Park işçisiyəm); tir_park_add refuses every call
  ('not_available'); users never had a direct INSERT on tir_parks. Parks
  come only from "Park işlədirəm" (admin approval), manager applications
  and the admins; spots added before stay (nothing deleted).
- "Təsdiqlənmiş hesab" (owner's picture, 07.11.2026, 0104): on the Profil
  card under the account owner's details — not verified yet: a pale blue
  badge, the slogan "Etibarını göstər, daha çox müştəri qazan" and "Ayda 20
  AZN · Aktiv et" (price from verified_plans); verified: the clear blue
  badge. Two ways, kept apart: the paid subscription (20 AZN / month,
  verified_subscriptions; ONLY a verified LIVE payment activates it, the
  server refuses a test checkout — no made-up activation; without a live
  shop "Aktiv et" only explains it) and the Baş admin's own grant
  (users.is_verified): only the Baş admin (admin + finance owner or Founder,
  is_chief_admin()) gives / takes it — a trigger refuses every other
  signed-in path ('chief_admin_only'), Admin → İstifadəçilər shows "Mavi tık
  ver" only to him; the SQL editor stays trusted.
  Everywhere (0105): user_profiles.is_verified = the grant OR a running
  paid subscription, so load cards, the load page, Mesajlar, TIR Bazarı and
  the ad banner show the badge for both; the own profile asks the view too.
  Another person's profile page (owner, 07.11.2026): the blue badge sits on
  the photo's corner (where the online dot was); the old pill's place shows
  the presence — a round green dot + "Online" (grey + "Offline").
  Yüklər header (owner's picture, 08.11.2026): the profile picture is 15 %
  bigger (kHeaderProfileScale, drawn over its old 42 pt place so nothing
  else moves) and a verified account (user_profiles.is_verified) gets the
  blue badge on its lower right edge; not verified = no badge. The badge
  is only the blue badge with a white tick — no white ring or frame around
  it (VerifiedPhotoBadge, owner 08.11.2026).
- Map banners (owner, 08.11.2026): switching Parklar | Servislər |
  Mağazalar never reloads the banner picture — the TIRPark / Servislər page
  heroes stay in memory (pageHeroProvider keepAlive for kMapBannerPages);
  an admin's edit still refreshes it. Since 09.11.2026 (owner: the TIR
  Bazarı banner "opened twice" when scrolled away and back) every page
  banner stays in memory the same way, and PageHeroImage decodes the
  picture at its shown size (heroDecodeWidth).
  First open (owner, 09.11.2026: TIR Bazarı showed the old design without
  the banner first, then the banner): until the banner is known only its
  ground stands in its fixed place (pageHeroShownProvider, no default
  texts / icon); the last banner of each page is kept on the device
  (PageHeroMemory, public banner row only) and shown at once on the next
  visit (offline too), the server's answer replaces it when it differs; the
  banner request of the page the app opens on leaves right after runApp()
  (PageHeroPrefetch); the picture and its texts appear together, at its
  first frame (PageHeroImage overlay). Size, place, look and quality as
  before; an admin's edit still refreshes it.
  The computer's map banners (owner, 13.11.2026: "banner düzgün
  görünmür"): Parklar · Servislər · Mağazalar use one wide banner
  (PageHeroBanner whole: true, kDesktopMapBannerHeight = width × 0.16,
  200–260): the whole picture is shown, never cropped (BoxFit.contain;
  centred, or on the right when the app's texts are on), the rest of the
  banner filled with the same picture blurred and darkened. The phone's
  banners are unchanged; TIR Bazarı's desktop banner is unchanged.
  Mağazalar has its own banner (owner, 08.11.2026, 0108): shops_hero
  (picture, texts, place, zoom), page 'shops' on the phone and computer, its
  own pencil; until the admin sets one, assets/images/profile/cover_shop.jpg
  with the shop texts (shop_hero_*). Servislər keeps services_hero, TIRPark
  keeps tirpark_hero; a change to one never touches the others.
- Bəyəndiklərim (owner, 07.11.2026, 0106): one page /favorites with the tabs
  Yüklər · TIR Bazarı · Mesajlar · Profillər (counts); the hearts in the
  Yüklər, TIR Bazarı, Mesajlar and Profil headers open it on their own tab.
  Hearts on a chat (the other person), on another person's profile, on a
  service / shop page and on an approved park page (user_favorites, read only
  by its owner, written only through favorite_set, checked on the server);
  load and ad hearts stay as they were (cargo_favorites / market_favorites).
  Liked chats stand first in Mesajlar with a small heart.
- After publishing (owner, 07.11.2026): a new load → Yüklər, a new TIR
  Bazarı ad → TIR Bazarı, a new service → Servislər, a new shop → Mağazalar,
  a "Park işlədirəm" request → TIRPark, each at once with a clear green
  notice ("… dərc olundu ✓", showPublishedNotice); an error keeps the form
  and what was typed; editing a saved one goes back where it came from;
  "Parkı qur" still opens the owner panel.
  One rule for every add / edit form (owner, 09.11.2026,
  core/router/after_save.dart leaveAfterSave): the form stays until the
  server has answered; after success a short notice, then back to the page
  it was opened from (which reads the refreshed data), or — opened from a
  link, nothing to go back to — the section's main page (load edit → the
  load, ad → the ad / Elanlarım, service → its page, İş Mərkəzi forms →
  /jobs, Şəxsi məlumatlarım → Profil, password → Ayarlar, park setup and
  the panel's Ayarlar → /tirpark/manage, ad order edit → /ads); new items
  still go straight to their section; an error keeps the form and what was
  typed; a double tap never saves twice. Payment / booking flows unchanged.
  Prostoy (free waiting 24 / 36 /
  48 h) is optional: nothing chosen on a new load, a second tap takes the
  choice off; a load without it shows no Prostoy row.
- Browsing without an account (owner, 07.11.2026, 0107): the link opens
  Yüklər straight away (no login page first). A visitor looks at Yüklər,
  TIR Bazarı, TIRPark, Servislər / Mağazalar, a load / ad / park / service
  page and public profiles (isGuestPath in core/router/guest_access.dart);
  anything else — "+" forms, Mesajlar, Profil, Bəyəndiklərim, a message, a
  call, a heart, an offer, a booking, a review, a complaint — opens the
  login page (askSignIn) and brings him back to the same page after signing
  in; the login page has an ✕ back to browsing. A visitor sees no phone
  number (a "Əlaqə üçün daxil olun" button instead). Server (0107): anon
  reads only an allow-list of public catalogue tables, with exactly the
  columns and rows a signed-in stranger reads (twin "<rule>_guest"
  policies), plus the read-only search functions; no users, messages,
  bookings, payments, favourites or job centre; no writes.
  Google sign-in is on (owner, 07.11.2026: Google Cloud project
  "FreightLink", OAuth client "FreightLink Web", published; Supabase
  provider enabled); Apple stays off for now.
- Faster start (owner, 08.11.2026): the same visual order — logo / spinner
  of index.html → the app → the Yüklər page — only sooner and steadier. The
  logo stays until the app's first frame (lib/core/startup/splash.dart calls
  window.flHideSplash; a 30 s safety timer), so no empty dark page in
  between. main.dart runs the independent start-up work at the same time
  and still awaits everything the first screen uses before runApp(); the
  .env file is not downloaded when the build has --dart-define values.
  Texts: only the saved / device language + az + en before the first screen,
  the rest 3 s after it (LocaleCatalog); deploy.yml passes BUILD_ID (the
  commit) and the web app keeps the texts it fetched fresh for that version
  on the device (a new version fetches fresh again; the bundle is the
  fallback; a fetch gives up after 10 s). Night palette (0076): waited for
  only on a device's first start; later the kept copy is used at once and
  the server's answer is kept for the next start (never changed on an open
  screen). Yüklər: the same open-loads query (fetchMarketplace, 1000, same
  order / filters / VIP / Premium) leaves during start-up when the app opens
  on Yüklər and is taken once by marketplaceProvider (CargoFeedPrefetch).
  Owner, 09.11.2026 ("dərhal açılsın"): index.html preconnects to
  www.gstatic.com / fonts.gstatic.com and preloads (as="fetch") the
  three FreightLinkSans fonts and the engine's Roboto (the URL of this
  Flutter version, kept in step by test/startup_speed_test.dart), so the
  engine no longer downloads them one after another after main.dart.js
  (measured: first screen −27 %, cards −19 % on a fast connection, never
  slower). The 709 KB flags font is NOT preloaded or registered earlier —
  measured slower on a slow network / on repeat visits; it stays after the
  first frame.
  Changed (owner, 15.12.2026: "sayt aşırı yavaşlayıb … səbəbini tap"): the
  flags font is still not preloaded or waited for, but main() starts its
  load before runApp (not after the first frame) — the Yüklër cards drew
  their flags first and the engine also downloaded Google's emoji font
  (692 KB) + Noto Sans Symbols + Noto Sans, read on the main thread. Filled /
  outlined button labels carry AppFonts.buttonFallback (ə, ş … from the
  app's Arial, no 194 KB Noto Sans on TIR Bazarı). "CANLI"'s breath and the
  phone map's lights step together on one beat (LightsBeat, every 66 ms):
  the standing Yüklər page asks for ~15 frames a second instead of 60+15
  (idle_frames_fonts_test.dart).
  Then (owner, 15.12.2026, choice A: "saniyədə 15 dəfə yox, 3-4 dəfə
  yanması kifayətdir"): the beat is 250 ms (LiveMap.kLightsEvery) — the
  city lights and "CANLI"'s breath step 4 times a second; measured (CPU ×4)
  the standing Yüklər page 152 → 40 frames / 10 s, main thread 4.9 → 1.5 s.
  Pictures at their shown size, stage 2 (owner, 15.12.2026: "başqasının
  profili 3.6 MB … şəkillər orijinal ölçüdə … elanın böyük şəkli qara
  qalır"): LightNetworkImage / storageLightUrl (core/utils/light_image.dart)
  ask the image service for ANY public storage picture at about its drawn
  size (WebP, the whole picture, v kept, frame values applied in the app as
  before; a GIF / other site / a refusal = the original file) — every
  UserAvatar (light: true by default), the Profil / public profile covers,
  service / shop / park covers and round logos, a service's photos, the
  header logo; the ad page's thumbnails are light, its big photo stays the
  original but shows its list-card light copy (kMarketPreviewWidth) while
  it comes instead of an empty box. Chips carry AppFonts.buttonFallback.
  Measured (live → new): ad page pictures 1632 → 539 KB, another person's
  profile 2549 → 252 KB, a service page 2867 → 563 KB + no Noto Sans
  (light_pages_test.dart).
  Two files of every open (owner, 16.12.2026, "1-A, 2-A"): the flags font
  is the same 259 flags with coarser outlines (units per em 128, specks
  under ~2 % of a flag left out; scripts/shrink_flag_font.py) — 693 → 320
  KB, the same look at the app's sizes, a little less sharp when very large;
  index.html reads the Baş admin's phone icon from its 512 px light copy
  (lightIconUrl, also "supabase.co//storage" addresses; the original when
  refused) — 238 → 10 KB, the built icons the same (light_icon_flags_test).
  The 20 s re-reads (owner's iPhone meter, 17.12.2026: Profil 30 fps / a
  534 ms stop, a 507 ms tap, Yüklər 396 ms — each while messages 101 KB /
  notices 48 KB were read again): liveWithResync keyOf — a periodic read
  whose rows carry the same keys (receivedMessageKey, noticeKey) as the list
  last given out is not given out again, so badges, sound, Mesajlar and the
  bell are not rebuilt for nothing; any change still goes out at once, the
  read itself (sound reliability, 13.11.2026) stays (live_resync_test).
  Turbo.az-style loading (owner, 09.11.2026): Yüklər shows its first rows
  from a small first answer (every VIP / Premium / İrəli çək load + the 24
  newest, cargo_feed_first.dart) while the full feed (unchanged) loads; only
  rows that are already final are shown (same cards and VIP / Premium
  order, tested on random feeds), the count and filters wait for the full
  feed. The load-type pictures are read once per session in one request
  (allCargoTemplatesProvider; an admin's change refreshes them), so cards
  never re-ask the server or re-open their picture while scrolling. Other
  people's profiles asked for together go in one user_profiles request (the
  old one-by-one read is the fallback).
  Page by page from the server (owner, 09.11.2026, SQL 0109 approved):
  without a filter Yüklər reads the promoted loads (cargo_feed_promoted),
  one page of 20 of the others at a time in the app's order (latest lift,
  then newest — cargo_feed_page, the next page after the last load, asked
  for when the end of the list comes near) and the counter
  (cargo_feed_count); it never downloads the whole feed. Only final rows
  are shown (pagedRows, random-feed test). With a route / type filter, on
  the computer, and until 0109 is run (CargoFeedPager legacy) the full feed
  is used as before. The functions only read, with the caller's rights.
- Service / shop pages (owner, 07.11.2026): the list card opens the profile
  (its buttons keep their own work); no mini map on the profile (address +
  "Marşrut" stay); a shop shows "Mağaza" as title and kind. "Mesaj yaz" on a
  page opens a page chat (0100: conversations.service_id / service_name /
  service_kind set only by get_or_create_service_conversation; the receiver
  is the owner; the person-to-person chat stays separate) — the thread shows
  "Mağaza: … / Servis: …" with a link to the page, the Mesajlar list names it.
- Google / Apple sign-in (owner, 07.11.2026): Supabase OAuth back to the
  app's address; a button is active only when its provider is on in
  Supabase (/auth/v1/settings), otherwise greyed out with a note. Panel
  steps in docs/OAUTH_GOOGLE_APPLE.md; no keys in the repository.
- Usta / Servis and Mağaza profile forms (owner's pictures, 06.11.2026,
  0097): one long scrolled page each, the same order — logo (left) +
  background (right), name (empty; faint placeholder "Servis adı" / "Mağaza
  adı" only), kinds, about, Ünvan (city, address, map + "Xəritədə yeri
  seç", GPS), phone + WhatsApp, iş saatları + 24/7, photos (up to 10), the
  save button at the end. The shop form shows only shop fields: product
  kinds shop_* (Yeni and İşlənmiş ehtiyat hissələri can both be chosen,
  Mühərrik, Elektrik, Təkər və disk, Yağlar, Aksesuarlar, Digər), no
  Usta / Servis choice, ixtisas or mobile service; the shop_* kinds never
  show on the service form or the Servislər chips. The service form keeps
  every service kind and field. Choice chips keep the existing look (no
  extra frames). Logo = service_providers.logo_url (service_set_logo,
  owner only, own picture); shown round on the service / shop page. No
  ready names, logos, texts or watermarks on backgrounds.
  Look (owner's picture 2, 06.11.2026): small labels over the fields
  ("Mağazanın adı *", "Məhsul kateqoriyaları *", "Təsvir", "Şəhər", "Tam
  ünvan"), fields with icons, dashed "add" boxes, "Xəritədə yeri seç" on
  the map, Telefon | WhatsApp and İş saatları | 24/7 side by side, the
  open-now row and the orange save button. The web build reads the texts
  (assets/i18n) fresh ("no-cache"), so a new version never shows raw keys.
  Logo + background as on the Profil card (owner, 06.11.2026): the
  background on top with a camera button, the round logo half over its
  lower edge with a small camera, the name beside it. Never empty: until
  the owner puts his own, the default pictures (assets/images/profile —
  abstract waves, orange for Servis, blue for Mağaza; no text / logo /
  watermark) show on the form and on the service / shop page.
- Service / shop advertising (owner, 06.11.2026): only "Önə çıxar"
  (İrəli çək · VIP · Premium, 0093) on the service page — the old banner
  ad ("Servis reklamı", /ad-create?service=) is no longer offered there,
  and Profil → Mənim fəaliyyətim shows "Reklam sifarişi" only to a user who
  already has ad orders (to pay / follow); /ads itself stays. The admins'
  old banner templates (ad_templates, audience service / all, active) are
  offered in "Fon şəklini seç" → Şablonlardan seç for Servis and Mağaza; a
  picked one is copied into the owner's own folder (no SQL needed).
- No admin approval for services, shops and parking spots (owner,
  06.11.2026, 0098 + 0099): a last trigger (zz_service_publish) publishes
  every service / shop its owner makes or saves (a re-run of an old guard
  cannot bring the waiting back); the waiting ones were published once;
  (0100: users add no parking spots any more); rejected /
  suspended / hidden stay; the admin can still take any of them down. The
  admin approves ONLY "Park işlədirəm" (park owner requests / manager
  applications — a park with a manager application keeps waiting). Each map its own places: a
  shop (spare_parts + shop_* only, ServiceProvider.isShop) only on
  Mağazalar, a service (also one that sells parts) only on Servislər,
  parks only on Parklar.
- UTEP Reklam — ad business management (owner, 10.11.2026, SQL 0110,
  lib/features/adbiz): a separate sub-module, many companies (UTEP Reklam
  first; the existing ads / banner / Premium untouched). Only the Baş admin
  (is_chief_admin) switches it on for an existing account — at once, no
  invitation — as Sahibkar or İşçi of a company, switches it off / on,
  creates companies, sets each company's daily target (nothing hard-coded)
  and a worker's own target (history kept; a new target counts only for
  days opened later), and may let an owner add / take off workers
  (owner_manages_staff, off at the start). Entered only from Profil (a
  card with the UTEP Reklam logo — that logo only inside this module):
  "Reklam iş dəftəri" (open the day → target / collected / remaining /
  bar → jobs name + amount, Enter saves → close the day, also below the
  target; a closed day is the worker's no more), "Reklam biznes
  idarəetməsi" for the owner (day / month / year income, expenses, net
  profit, workers, open / closed days, archive) and "Reklam idarəetməsi"
  for the Baş admin (every company). Data kept apart by RLS + server
  checks; no direct writes; every money change audited (adbiz_audit:
  old / new / who / when); a double tap never adds twice (client_key);
  users.role never changed; live on every device (realtime streams).
  Worker panel (owner's picture, 10.11.2026, SQL 0111): in this order — the
  UTEP header (logo | UTEP Reklam / Reklam idarəetmə sistemi | name + role),
  Bugünkü iş günü, then the numbers card of the owner's design (10.11.2026,
  later the same day): Hədəf · Mənfi (still missing to the target) · Rasxod
  in whole amounts ("235 AZN"; ₼ is not in the font), "money left / target"
  ("90/235", money left = jobs − the day's rasxod) over a LIVING bar (fills
  smoothly; a star at the target end blinks and glows to motivate — still
  for phones asking for less motion), and "Hədəfə qalan" in big numbers
  under it (235 − 90 = 145); no calculation box, NO percent anywhere on the
  worker panel; Yeni iş əlavə et, Görülən işlər (+ "Düzəliş yalnız
  admin tərəfindən mümkündür") + Cəmi (Gəlir), Rasxod (xərc əlavə et) +
  Günün xərcləri (Cəmi), Günü bağla. No net-profit card for the worker
  (owner panel only). The worker adds jobs and rasxod into his open day but
  never changes / deletes a saved one (server: only the company's owner /
  Baş admin, audited); rasxod = adbiz_expenses with day_id / user_id, so the
  owner's report counts it.
  A day ends at 23:59 Baku (owner, 10.11.2026, SQL 0112): an open day of an
  earlier date counts as closed — the worker writes only into today's open
  day; the forgotten day is closed on the server (closed_at 23:59:59,
  closed_by empty = automatic, audited) when the notebook / business page
  opens (adbiz_sweep), when the next day opens, and nightly by pg_cron if
  the project has it. "Gün 23:59-da avtomatik bağlanır" stands under "Günü
  bağla". A worker who closed TODAY's day himself may open it again the
  same day ("Günü yenidən aç"); a day closed by the owner / Baş admin or
  automatically stays theirs to re-open.
  Owner panel + motivation (owner's picture and words, 10.11.2026, SQL
  0113): "Reklam biznes idarəetməsi" looks like the owner's picture — dark
  teal glass (AppColors.adb*, only inside UTEP; a light version by day):
  header (UTEP logo | company | profile ⌄ menu), Gün · Ay · İl pills with ‹
  date ›, Ümumi gəlir · Xərclər · Xalis mənfəət, "Kartla … · Nağd …",
  Aktiv / Bağlanmış günlər, İşçilər (+ İşçi əlavə et when allowed; a row:
  name, role, amount, card amount, ⋯ = days / task / …), Gündəlik hədəf
  (✏️ Baş admin only; the switch = the workers see the target, bar and
  Mənfi or not), "Yazı və tapşırıq", Xərclər, Arxiv. Amounts as "60 AZN"
  (no ₼ in the font). The owner / Baş admin writes the words shown instead
  of "Hədəfə qalan", a task for every worker and one per worker (audited).
  A job paid by card: a "Kart" tick when adding it, the same tick at the
  end of every saved job — the worker puts / takes it off only on his own
  open day (a mistake), the owner / Baş admin any day; card money is income,
  shown apart in the report. Closing the day shows the result at once:
  "Təbriklər!" at / over the target, otherwise how much stayed in the minus;
  a closed day (also automatic) shows the same. Day mode: the bar's star is
  green (night keeps the accent). 0113 also fixed the rights checks for an
  account in no company (null = let through; now a plain no).
  The day-result message is the owner's to write (owner, 10.11.2026, SQL
  0114): "Yazı və tapşırıq" ✏️ has "Hədəfə çatmayanda yazı" and "Hədəfə
  çatanda yazı" (200 letters; {qalan} / {gəlir} / {hədəf} become the day's
  numbers; empty = the app's words); shown in the close-day dialog and on
  the closed day's card; the titles ("Gün bağlandı" / "Təbriklər!") stay;
  owner / Baş admin only, audited.
  The UTEP logo (owner's files, 10.11.2026): no white plate — the white
  logo (utep_reklam_logo_white.png) at night, the logo in its own colours
  (utep_reklam_logo.png) by day, picked by the theme's brightness; size and
  place unchanged.
  Month / year cards and deleting a day (owner's picture, 10.11.2026, SQL
  0115): on the owner panel "Ay" shows the year's 12 month cards and "İl"
  the years — each card: the name over it, the net income (jobs −
  expenses) on a dark green top, and on a red bottom the sum over its
  closed days of (the day's money left − that day's own target), so a
  month with no days is 0 / 0; past months come from the stored days; a
  tap on a month opens it, on a year its months; "5784 AZN" (no ₼). The
  owner / Baş admin deletes a (test) day — Arxiv 🗑 (a worker is picked
  when several worked that date) or "Günü sil" in the worker's notebook —
  always asked first, naming the jobs and rasxod that go with it; the whole
  day is kept in the history (adbiz_audit 'day.delete'); a worker never
  deletes.
  The old account carried over (owner, 10.11.2026, SQL 0116: "hesabı köçür,
  bu proqramla davam edəcəm"): adbiz_month_import holds a month's figures
  from before the program (net, minus / plus); 0116 added UTEP Reklam's
  2026 table once — January to November (November = up to 10.11), no
  December, never over the owner's own fixes. Every card = old figures +
  the program's days; months and years then simply go on from the
  program. The chosen month's "Köhnə hesab" row on the Ay view with ✏️
  (owner / Baş admin; both empty = taken off; audited); no direct writes.
  The iPhone's number pad has no minus key (owner, 23.11.2026: "mənfi seçə
  bilmirəm"): both "Köhnə hesab" fields carry a "−/+" button at their start
  (AdbizSignButton, adbizFlipSign) that turns the typed amount's sign round.
  A saved job shows at once (owner, 20.11.2026: "yazdığı an görünmür …
  iki qeyd"): the device keeps what it just saved until the lists bring it
  (adbizJustSavedProvider, adbizMergeEntries), the jobs stand in ONE fixed
  order (time, then id — adbizSortEntries; scrolling never moves them), the
  button reads "Yadda saxlanılır…", and the same name + amount within 10
  minutes asks "Bu iş artıq yazılıb … Yenə əlavə et?" first. The worker
  changes a job's PRICE (never its name) on his own today's open day: ✎ →
  "Qiyməti dəyiş" (new price + "Qeyd", required, empty — no ready text) →
  OK (SQL 0132, adbiz_entry_worker_fix: first price kept in fixed_from,
  fix_note, audited 'entry.worker_fix'); the row shows "düzəldildi (40 →
  35) · the note"; a closed / past day stays the owner's / Baş admin's.
  The month's "Ümumi mənfi" (owner, 21.11.2026, SQL 0133): the Baş admin
  sets the company's MONTHLY target (Aylıq hədəf ✏️ on the owner panel;
  adbiz_month_targets, counted from that month on; UTEP Reklam 6110 AZN
  from November 2026); a month with a target: gap = the month's net (+ the
  old account's net) − target × the workers of that month; months before
  any target keep the old figures (5999). The worker's notebook always
  shows "Bu ay" (aylıq hədəf · toplanan · a STILL bar · Ümumi mənfi in red,
  or "🎉 Təbriklər! Aylıq hədəf yerinə yetirildi · +… AZN";
  adbiz_my_month); the animated day bar is unchanged. Closing the day
  says "Təbriklər! Hədəf yerinə yetirildi" (target reached) and adds the
  month's Ümumi mənfi. The owner panel's totals are FOUR parts, left to
  right: Ümumi gəlir · Rasxodlar · Karta köçürülən (jobs paid by card,
  inside the income) · Xalis gəlir (gəlir − rasxod); Ay shows "Noyabr ·
  indiyə qədər (1–21)" over them; the old "Kartla · Nağd" line is gone.
  Ümumi mənfi in place of Rasxodlar (owner, 22.11.2026: "rasxodlar +
  mənfilər … cəm o ayın mənfisi"): the panel's second part reads "Ümumi
  mənfi" in Gün · Ay · İl = target(s) + rasxod − income (Ay / İl = the
  month / year card's red half, so the old account counts; Gün = the targets
  of that date's days, open ones too); a plus shows "+… AZN" in green.
  Rasxod itself stays in Xərclər and the notebook.
  Variant A (owner, 22.11.2026: three mockups, "A bəndi"): the panel's top is
  ONE card — "XALIS GƏLİR" with the amount big in adbGold, the old account
  line under it, then three chips Ümumi gəlir · Ümumi mənfi · Karta
  köçürülən (one size). The month / year cards are rows (AdbizPeriodTile):
  name, a green bar = its net against the list's largest net, the net and
  under it "mənfi …" (the same signed figure the red half showed, adb_row_gap);
  the chosen one framed in adbTeal; a tap opens it as before.
  The chip reads "Mənfi" (adb_minus) and its amount is red and always
  written with "-" (owner, 22.11.2026: "+3530.50 AZN yerinə sadəcə
  -3530.50"; adbizMinusText = "-" + the amount's size, 0 = "0 AZN").
  The daily target comes from the monthly one (owner, 22.11.2026: "6110
  yazıram, sistem onu 26 iş gününə bölür"): "Şirkəti düzəlt" / a new
  company asks for the MONTHLY target and shows live "Gündəlik hədəf: 6110
  / 26 = 235 AZN" (adbizDailyFromMonthly, kAdbizWorkDays = 26; 7000 →
  269.23, two decimals as the server keeps them); saving writes the month
  target (adbiz_set_month_target, from this month) AND the company's daily
  target; the panel's Aylıq hədəf ✏️ does the same. No SQL; a worker's own
  target still overrides; days already opened keep their target.
  One panel for Gün · Ay · İl (owner's pictures, 21.11.2026): the four parts
  stand right under the period bar in all three (with "21 noyabr 2026" /
  "Noyabr · indiyə qədər (1–21)" / "2026 · indiyə qədər" over them), the
  month / year cards under the panel; Xalis gəlir = the cards' net, so the
  old account counts too ("Xalis gəlirə köhnə hesab daxildir: …"). The
  chosen view AND its date stay until the owner changes them, also after
  the app is closed (adbiz_view_<company> on the device).
  Always fresh (owner, 21.11.2026: "noyabrın 1-nə 500 AZN yazdım, panel
  dəyişmədi"): every notebook write (adbizResync) also reloads the panel's
  report, month / year cards and expenses; the panel reads again every 20 s
  and when the owner comes back from a worker's notebook. The four amounts
  stand in one size (adbizFitSize). Checked end to end in SQL test 170.
  The owner's own example checked (27.11.2026: "ayın əvvəli -6110 … gün
  sonunda gəlir 235 → -5875"): SQL test 174 — a fresh company, monthly
  target 6110: the month starts at −6110 on the panel and in the notebook,
  day 1 with 235 → −5875, day 2 with 260 − 25 rasxod → −5640. (In Neumorf, removed 03.12.2026,
  the "Yeni şirkət" button (an extended FAB) is a capsule, not a circle
  (FloatingActionButtonThemeData StadiumBorder; a plain FAB stays round).)
  A company with NO monthly target (owner, 27.11.2026: Neuro Reklam had
  none — its month did not start at −6110): the panel's "Aylıq hədəf" card
  shows to the Baş admin also then ("Təyin edilməyib", adb_month_target_none)
  with ✏️ prefilled with the daily target × 26; the owner sees no card.
  Görülən işlər (owner, 16.11.2026): the newest job on top, each keeps its
  number (12, 11 … 1) — the worker's notebook and the owner's / Baş admin's
  view of it alike. A company is deleted by a long press in "Reklam
  idarəetməsi" (Baş admin only, asked first; SQL 0126,
  adbiz_admin_company_delete): off the list (deleted_at), switched off so
  its people lose the module, never switched on or given people again; its
  days, jobs, rasxod and history stay in the database (adbiz_audit
  'company.delete').
  The worker's bar (owner's picture, 10.11.2026, "daha canlı"): a thin
  outlined capsule, a neon green line of light filling it (glow + a core
  whitening to the tip), a twinkling four-ray spark at the tip and a green
  ringed star at the target end (AdbizNeonBarPainter; AppColors.adbNeon /
  adbNeonCore / adbTrack / adbStar — green at night too now, a deeper green
  by day); still for phones asking for less motion; numbers unchanged.
  Later the same day (owner's pictures): the numbers card shows ONLY Hədəf
  and Mənfi (no Rasxod column; the rasxod keeps its own card and is taken
  off in Mənfi), and the bar is a thick glowing fill coloured by its place
  on the way — dark red at the start, then red, orange, yellow, green at the
  target (AppColors.adbHeat), the spark at the tip, the green star at the end;
  "111/245" over it, no percent.
  The worker's own report in code (owner, 03.12.2026: "işçi hesabatı tam
  görməməlidir, sadəcə mənfiləri göstərmək kifayətdir … 235 hədəfi
  gizlətmə, mənfi aylıq gizlətmə, günlük mənfini gizlətmə"): in a worker's
  own notebook (AdbizDayPanel masked = not the owner's / Baş admin's view
  and adbiz role İşçi) jobs read "İ-12", rasxod "R-3" (adb_code_job /
  adb_code_expense, 6 languages) with ••• for amounts; Cəmi gəlir, Kartla,
  Günün xərcləri, "35/235", the month's Toplanan and Günün yekunu's income /
  rasxod / qalan lines are hidden; Hədəf, the day's Mənfi / Hədəfə qalan and
  the month's Aylıq hədəf + Ümumi mənfi stay; adding / fixing / closing work
  as before; the owner's / Baş admin's view unchanged. Screen only — the
  server still lets the worker read his rows (adbiz_worker_masked_test.dart).
  Changed later the same day (owner: "görünən işləri gizlətmə … həm
  yönətici, həm də işçi görə bilsin. İşçi profilində sadəcə 6110 gizlənsin"):
  no codes / ••• any more — the worker sees his jobs, rasxod, totals, "35/235"
  and Günün yekunu as before; ONLY the month card's "Aylıq hədəf" row is
  hidden from him (AdbizMonthCard masked); the owner's view shows it.
  Borclar (owner's approved picture, 03.12.2026, SQL 0141): a "Borclar" card
  on the right of the worker's notebook and of the owner's panel (below on a
  phone; AdbizDebtsCard) — every open debt (Kimdən / nə üçün, date, worker,
  amount, 🗑), "Cəmi borc" and a line to add one; the worker adds into his
  own notebook, the owner / Baş admin into any worker's (a worker picker on
  the panel). Deleted = paid: the worker writes a note (required), the owner
  / Baş admin optionally; a delete by anybody else sends the company's owner
  a notice (adbiz_debt_paid → the company panel). The open total is added to
  Ümumi mənfi (the notebook's "Bu ay", "borc daxil: …") and to the panel's
  Mənfi for a period that includes today. adbiz_debts: read by the worker /
  the owner / the Baş admin (RLS), written only through adbiz_debt_add /
  adbiz_debt_delete, deleted_at keeps the history, every change audited
  (adbiz_debts_test.dart, SQL 178).
  Phone on a debt (owner, 03.12.2026, SQL 0142: "nömrə məcburi olsun …
  qarşısına WhatsApp logosu … +994 avtomatik yazılsın"): the add line has a
  required "Telefon nömrəsi" field that starts with "+994 " (the rest typed;
  a number without + gets +994, kept as +digits — adbizDebtPhone; server
  adbiz_debt_add p_phone, 'phone_required'); each debt shows "☎ +994 50 …"
  (a tap calls) and the WhatsApp logo (AdbizWhatsAppLogo, drawn in code; a
  tap = openWhatsAppChat) in the worker's notebook and on the owner's panel;
  debts from before 0142 show no number.
  The day's own result on closing (owner's picture, 03.12.2026: "gün
  bağlandığında həmin gün üçün bildirilsin … 235 AZN tamamlanmadığında açıq
  qalan mənfi bildirilsin"): the close-day dialog and the closed day's
  banner add a row under the text (the owner's own text too) — "Günün
  mənfisi (03.12.2026) −53 AZN" in red (target − money left) or "Hədəfdən
  artıq (…) +15 AZN" in green (AdbizDayResultRow, adb-result-day). No SQL.
  Later the same day (owner's picture: "bu ayın ümumi mənfisi gün
  bağlandığında görünməsin … bu mənfi balaca göstərilsin. Toplanan pul
  şkalası qalsın, amma məbləğ yazı ilə göstərilməsin"): the dialog no longer
  repeats the month's Ümumi mənfi (the "Bu ay" card has it); on the "Bu ay"
  card Ümumi mənfi is small (16, label 14.5); the worker's own card keeps the
  bar but no "Toplanan … AZN" row (the owner's view keeps it).
  "+994" fixed (owner, 03.12.2026: "nömrəni kopyala yapışdır edə bilmirəm …
  +994 toxunulmaz olsun. Yapışdır edəndə avtomatik düzənlənsin"): "+994"
  stands in front of the field and is never typed over; the field keeps only
  the 9 local digits written like WhatsApp ("77 107 89 27", AdbizPhoneFormatter
  / adbizLocalPhone): a pasted "+994 77 107 89 27", "994771078927", "00994…"
  or "077…" loses its code / 0, more than 9 digits are cut. No SQL change.
  A job shown twice for a few seconds (owner, 03.12.2026): Supabase's live
  stream (supabase 2.16) appends an INSERT its first read already had (the
  notebook re-subscribes right after a write); adbizUniqueRows keeps one row
  per id in the jobs, days and rasxod streams (adbiz_unique_rows_test.dart).
  The notebook page no longer jumps while scrolling (owner's screen
  recording, 24.12.2026): its lazy ListView dropped the tall day panel once
  off screen and rebuilt it without its rasxod for a moment; the page is a
  SingleChildScrollView now (all built, own layers). Numbers, look and SQL
  unchanged (adbiz_notebook_scroll_test.dart).
  Never wait for realtime (owner, 13.11.2026: "the last 50 AZN job did not
  show"): the notebook's days, jobs and rasxod are the realtime stream PLUS
  a plain server read at once and every 20 s (adbizLive), and every write
  on the device reads the day again at once (adbizResync); a realtime error
  never empties the list.
  Kassa: the open day and card payouts (owner, 21.12.2026, SQL 0156, "A
  razıyam, B razıyam"; the kassa showed −46.66 while 100 AZN was in it):
  A — a day's salary belongs to the kassa period its day was OPENED in
  (adbiz_days.opened_at): "Kassa bağlandı" takes the day open at that moment
  in with its pay (adbiz_kassa_closes.day_salary, _adbiz_open_day_pay) and
  the next period never counts it again (not as Yığılmış maaş, not when
  "Maaşı götür" is pressed later); B — "Ödənildi" opens AdbizPayBonusDialog:
  Məbləğ (the whole account by default; less leaves the rest in the account,
  adbiz_bonus_payouts.carry) and Kassadan (nağd) · Kartla (method; a card
  payout never leaves the kassa); "Geri qaytar" undoes the last one, its
  remainder too; the last-payout line says "· Kartla". adbiz_bonus_pay(p_user,
  p_amount, p_method); before 0156 the app makes only the old whole-account
  cash call and says "SQL 0156" for the rest (adbiz_kassa_card_payout_test,
  SQL 188).
  "Bu ay götürdüyü" (owner, 21.12.2026, SQL 0157, answers "1 bəli, 2 B, 3 B,
  4 bəli"): on "Mənim hesabım" and on a worker's account page a card shows
  the calendar month's (Baku) money taken = daily pay taken + "Ödənildi"
  payouts (kassadan + kartla) + the Baş admin's corrections; "Hələ
  verilməyib" (closed days not yet paid) stands apart, not in the total;
  ‹ › change the month. Only the Baş admin adds a correction ("Düzəliş et":
  + əlavə verildi / − artıq yazılıb, amount, Kassadan · Kartla, date, note
  required; a cash one moves the kassa too) and takes one back (🗑, asked
  first; deleted_at, audited 'pay.adjust' / 'pay.adjust_delete'); the worker
  sees only the total, never the correction rows. adbiz_pay_adjustments (no
  direct access), adbiz_month_taken / adbiz_pay_adjust_add / _delete; the
  card is hidden until 0157 is run (adbiz_month_taken_test, SQL 189).
  The Baş admin's way to it (owner, 21.12.2026: "baş admin panelindən bu
  səhifəni görə + düzəliş edə bilmirəm" — no page opened a worker's
  account): the same card stands on the worker's kassa page (Ümumi kassa →
  the worker, /profile/adbiz/kassa/<uid>) under its cards.
  "Bonus" · "Əlavə" (owner, 21.12.2026, SQL 0158: "düzəliş et pəncərəsinə 2
  buton əlavə et … sistem bunları işçi pəncərəsində görsün"; answers "a)
  bəli, b) bəli görsün, c) işçi yuxarıda sadəcə toplam verilən pulu
  görsün"): with "+ Əlavə verildi" the window has Bonus · Əlavə (one or
  none, a second tap takes it off; never with −; adbiz_pay_adjustments.kind,
  adbiz_pay_adjust_add p_kind). Such a row is shown to the worker too —
  "Bonus" / "Əlavə ödəniş" · kassadan / kartla, date, amount and the note
  (no 🗑, no who); a plain correction stays hidden from him. On top the
  worker sees only the total (no Gündəlik maaş / Kassadan / Kartla chips);
  the owner's / Baş admin's view, the totals and the kassa are unchanged
  (adbiz_month_taken_test, SQL 190).
  "Ödənildi" pays the piled-up daily pay too (owner, 29.12.2026, SQL 0162:
  "Pulu ödədim, amma 50 AZN yazılıb" → "Hazırla"): "Hesabda yığılıb" on the
  worker's card = the account + closed days whose pay he did not take, but
  "Ödənildi" settled only the account. Now the window shows both parts and
  pays both by default (less = the daily pay first, the rest stays); the Baş
  admin's row shows the same total as the worker's card. The kassa: that pay
  had already left it — cash never takes it twice, by card it comes back into
  the kassa; "Geri qaytar" undoes both. adbiz_bonus_pay p_salary; before 0162
  is run everything is as before (adbiz_kassa_card_payout_test, SQL 194).
  Its addresses open for nobody else (owner, 31.12.2026: "səhifə ümumiyyətlə
  açılmasa, daha düzgündür"): AdbizGate (adbiz_gate.dart) stands before every
  /profile/adbiz… page — an account that is neither the Baş admin nor added
  by him lands on Profil; the notebook's address takes a Baş admin who is no
  worker to "Reklam idarəetməsi"; no internet never throws a worker out. The
  people he added: unchanged, no SQL (adbiz_gate_test.dart).
- Sounds and counts (owner, 13.11.2026): the message sound plays once per
  NEW unread message id (never per count change), and the received list is
  realtime + a server read every 20 s (liveWithResync), so a late / lost
  realtime message still rings; sounds go through Web Audio (decoded once,
  unlocked by the first tap; the <audio> element is the fallback);
  Ayarlar → Bildirişlər → "Səsi və bildirişi yoxla" plays it inside the tap,
  asks for notifications and says what the browser allows. Sound with the
  app closed needs Web Push (stage 2, not built yet). TIRPark and TIR
  Bazarı carry a count of what is new since the last look (new approved
  parks + published services / shops; new active ads, not one's own),
  kept on the device per account, the first time = now, cleared when the
  section is opened, counted on the server only (no rows), on open / resume
  and every minute (core/notify/new_items_badges.dart).
- Web Push (owner, 14.11.2026, SQL 0121, docs/WEB_PUSH.md): notifications
  while TırLink is closed. Standard text "Əli: Yeni mesajınız var"; the first
  80 characters only if the user turns "Mesajın ilk 80 simvolunu göstər" on;
  one notification per chat ("(+n)", tag + Topic); none for the chat being
  read (push_active heartbeat every 30 s, 40 s window); a tap opens the chat.
  Stage 1 events: private messages; admins: suggestions / payment / VIP
  problems; the park's approved manager: new booking, receipt (one push, not
  also the receipt's chat message), worker request (+ the park's admin
  worker); İş Mərkəzi: the other side of a new application / offer. Only to
  that user / authorised admin. Server: push_outbox triggers (never block the
  write) → pg_net → Edge Function push-send (Vault secret checked by
  push_hook_check, service role; VAPID keys only in function secrets) → only
  Apple / Google / Mozilla / Microsoft endpoints; 404/410 devices removed.
  Client: web/push.js (the tap arms the request; iPhone asks only inside the
  same tap's real touchend / click, like the sound unlock; armed 15 s, else
  "düyməyə bir daha basın") +
  web/push_sw.js (push + notificationclick; since 22.12.2026 the whole app
  shell, see "Fast opening"; from 07.12.2026, owner "A
  təsdiq", it kept ONE file, main.dart.js of the published version —
  app_build.txt = the commit, written by deploy.yml, read fresh on every
  open; the copy is kept only when the file carries that commit, a new
  version is fetched at once; no app_build.txt / 3 s / a reload request =
  the network; APP_CACHE_ON = false is the kill switch; pwa_guard.js
  registers it for everybody 4 s after load, asking for nothing);
  pwa_guard.js still removes every other service worker and
  flutter_service_worker.js stays the kill switch. Ayarlar → Bildirişlər →
  "Proqram bağlı olanda da bildiriş" (Aktiv et / Söndür, Mesajlar, Vacib
  bildirişlər, preview; iPhone Safari tab: "Ana ekrana əlavə et" guide).
  Sign-out and a deleted / blocked account remove the device; a quiet
  re-save 8 s after start / on resume (never asks). Measured: first screen
  and page switch unchanged within noise (iPhone 13 emulation, CPU ×4).
- "Telefon nömrəmi gizlət" + Kişi / Qadın (owner, 14.11.2026, SQL 0122):
  Profil → Şəxsi məlumatlarım has a switch; turning it on asks first
  (hidden on every ad: Yüklər, TIR Bazarı, Boş maşın, Servis / Mağaza; only
  Mesajlar; can be undone) and shows the green "Nömrəniz gizlədildi ✓".
  Server-enforced: my_set_phone_hidden moves the ads' phone / WhatsApp into
  the private hidden_ad_phones (no grants) and a trigger keeps new / edited
  ads empty; get_cargo_contact / get_user_contact release no number to
  others (owner and admins still see it); turning it off brings every
  number back. TIR parks keep their business phone. Ads show "📵 Nömrə
  gizlidir — Mesaj yazın" instead of the call buttons (PhoneHiddenNote,
  view user_phone_privacy). Gender (users.gender male / female / empty,
  my_set_gender) is optional and private (own row + admins), next to the
  birth date; a second tap takes it off.
  Only the Baş admin (owner, 14.11.2026, SQL 0123): while hidden, the
  account's own number (users.phone) also moves into hidden_user_phones
  and the load / İş Mərkəzi numbers into hidden_ad_phones, so plain admins
  see "🔒 Gizlidir" everywhere (lists, contact RPCs); the owner reads his own
  number via my_phone(); the Baş admin (is_chief_admin) opens it with
  "Gizli nömrəni göstər" (admin_hidden_phones, every look in the Audit Log);
  a hidden number cannot be taken by another account.
  The e-mail too (owner, 17.11.2026, SQL 0127: "həm telefonu, həm də e-mail
  ünvanı gizlədilsin, sadəcə mesaj"): while hidden, get_cargo_contact /
  get_user_contact give no e-mail to others (plain admins included); the
  owner and the Baş admin still see it; users.email (sign-in) never changes.
  Hearts on loads / ads insert with ON CONFLICT DO NOTHING (ignoreDuplicates)
  — users have no UPDATE right on cargo_favorites / market_favorites, so a
  plain upsert was refused (owner, 17.11.2026: "bəyənmə işləmir").
- TIR Bazarı "Alış-satış | Elan yerləşdir" (owner, 14.11.2026): when the
  title and the button do not fit side by side (long language, big text
  size) the title goes on top and the button under it; never one letter per
  line — tested for 6 languages × 5 text sizes × 320 / 360 / 390 pt.
  The ad page on a narrow phone at a big text size (owner, 30.11.2026,
  Android, ru, text size 5: the place stood one letter a line): the place
  card puts "Xəritədə göstər" under the place when the place would keep
  less than 140 pt (MarketLocationCard), and the seller's Redaktə et ·
  Satılıb kimi qeyd et · 🗑 go one under another when their labels do not
  fit (MarketOwnerButtons); a normal phone keeps the old rows
  (market_narrow_layout_test.dart, 6 languages × 5 sizes × 320–412 pt).
- TIR Bazarı trailers (owner, 30.11.2026, SQL 0139: "qoşqu seçildikdə …
  yürüş, at gücü, sürət qutusu, mühərrik, yanacaq olmamalıdır, onun yerinə
  təzə və işlənmiş"): a Qoşqu or Yarımqoşqu (marketHasEngine false) asks
  "Yeni / İşlənmiş" (market_listings.item_condition 'new' / 'used', optional)
  instead of mileage, engine, power, fuel and gearbox; saving a trailer
  clears those five; its ad page shows the condition and no engine rows.
  Trucks unchanged. Before 0139 is run the choice is left out (optional
  column fallback), nothing else breaks.
  "Satış fəaliyyətini aktivləşdirin" asks only when Satış is really off
  (owner, 30.11.2026: "hər dəfə bu bildiriş gəlməsin … yaddaşda qalsın"):
  a tap before the server answered read the still-empty activities; now
  the device remembers "Satış on" per account (SellerMemory, act_seller_on_
  <uid>, rewritten by every server answer — turned off in Profil = asked
  again) and otherwise the answer is awaited (whenKnown, ≤ 6 s);
  seller_dialog_memory_test.dart.
  The sale form step by step (owner's approved design, 30.11.2026, SQL
  0140: "səhifələr basıldıqca digərinə keçsin … baş qarışmadan doldursun"):
  one section a page — "Addım n / 7" + a bar, Geri · Növbəti (the last
  "Elanı dərc et"; a step's missing field stops Növbəti with its message;
  the phone's back = the step before; "Saxla" keeps a draft any time).
  Kateqoriya = one field that opens a searchable list (MarketKindPicker,
  market_kinds.dart) in three groups — MAŞINLAR: Dartıcı (kabin, the
  owner's icon) + the Loads icons in their order; QOŞQU / YARIMQOŞQU: Reff
  qoşqu · Tent qoşqu · Samosval kuzası (the owner's icons,
  assets/images/market, day + night) · Digər qoşqu; DİGƏR: Tikinti · Digər;
  a tap on a row picks it and moves on. A row only sets category + body
  type (the old "Kuzov tipi" chips are gone; TIR / Orta / Kiçik follow the
  row); an older ad stands on its row or shows its category's name. A dump
  body (Samosval, Samosval kuzası) asks "Kuzanın həcmi" 10–40 m³
  (body_volume_m3, 1–100); the price page has "Barter mümkündür" and
  "Faizlə (kreditlə) satış" (barter / credit) — the card's picture shows a
  green ⇄ / orange % top left (MarketDealBadges), the ad page their rows,
  the card's details line "30 m³". Before 0140 is run the three are left
  out (optional columns); market_form_steps_test.dart, SQL 177.
  TIR Bazarı page top (owner's picture, 30.11.2026): under the banner ONE
  big orange "Elan yerləşdir" button across the page (MarketNewAdButton,
  mk_place_ad; replaces the "Al və sat | Satış elanı yerləşdir | truck"
  card), then the search; the classic page has no type pills any more
  (Neumorf, removed 03.12.2026, had its own line); the computer page is unchanged.
  Filters like Turbo.az (owner's pictures, 30.11.2026): they stay up top in
  the search line; once that line has scrolled away above
  (marketFiltersAway), an orange "Filtrlər" pill (MarketFloatingFilters,
  ⚙ + the word, a dot when a filter is on) slides in on the right just above
  the floating bar and opens the same filter sheet; back up, it goes away
  (the computer page is unchanged).
  Marka → Model like Turbo.az (owner's pictures, 30.11.2026: "keçid ardıcıl
  olsun … hazırdır basdıqdan sonra mövcud səhifəyə geri dönsün … model qeyd
  etmədən hazırdır seçilə bilsin"): the Marka page (✕, title, search,
  Populyar with logos and counts) → a brand opens its Model page: the
  models with their counts and a TICK BOX each (several at once), "Sıfırla"
  top right, "Hazırdır" fixed at the bottom, never blocked (no tick = the
  whole brand) → back where the flow began. The filter sheet's Marka and
  Model are closed fields (_PickField) that open the same pages and come
  back to the sheet with the choice (Model alone = openMarketModels).
  "Bütün markaları göstər" (owner's Turbo.az pictures, 12.12.2026): an
  accent outlined button under the popular brand logos in the filter sheet
  (mk-filter-all-brands, mk_show_all_brands, 6 languages) opens the same
  full-screen Marka page — typed search ("Marka axtar", every letter),
  Populyar, all brands with counts → Model → "Hazırdır" → back to the sheet.
  Drawn once (owner, 12.12.2026: "1 saniyə içində iki dəfə yüklənir"): the
  page read the brand counts afresh on every open (autoDispose) and first
  drew the list without Populyar / counts, then redrew it; now a spinner
  stands until the counts come (mk-brand-loading) and they stay 5 minutes
  after the page closes (kMarketBrandIndexKeep), so a reopen is instant
  (market_brand_page_once_test.dart).
  The sale form's Marka (owner, 12.12.2026: "marka seçimində həm axtarış,
  həm də marka loqoları olsun … yarımçıq səhifə açılmasın, tam açılsın"): no
  half-screen dropdown menu any more — a closed field (mk-form-brand, the
  chosen brand's logo) opens a full page (openMarketBrandChoice): ✕, Marka,
  "Marka axtar" (every letter, other spellings), Populyar with logos, every
  brand of the category A–Z with its logo, "Digər" last (= typed by hand as
  before); a tap picks and goes back, ✕ changes nothing. Model unchanged
  (market_form_brand_page_test.dart).
  MarketFilter.models holds several ticked models (model = the first);
  the search sends every spelling of each in p_models (no SQL change).
  The filter sheet like Turbo.az (owner's pictures, 30.11.2026: "Elanları
  göstər … sürüşdürülsə belə sabit yerində qalsın … qiymət yazmadan"):
  "Filtrlər" + "Sıfırla" (mk-filter-reset) on top, the choices scroll in
  between, "Elanları göstər" (mk_show_ads, mk-filter-show) fixed at the
  bottom — a brand / model alone is enough, nothing else is required.
- The app icon number (owner, 14.11.2026): read chats leave the phone's
  notification shade (an open chat closes its own notification, no unread =
  all chat notifications closed) and the icon number follows the unread
  count where the browser allows (AppBadgeSync, web/push.js clear / badge).
- TIR Link logo and app icons (owner's file, 14.11.2026): the logo
  (assets/images/brand/tirlink_logo.png; TirLinkWordmark showLogo) stands
  left of "TırLink" on Yüklər and the computer's sidebar instead of the old
  orange chart icon; www.tirlink.app right under the word, the slogan on its
  own line ("dünya üzrə" accent). Size (owner, 15.11.2026): the logo is as
  tall as "TırLink" + www.tirlink.app together (top of the word to the
  bottom of the site line, left of both; drawn as a background picture in
  an IntrinsicHeight row so only the text decides the height). Home
  Screen / manifest / tab icons are square and not transparent on the dark
  #02050C ground, under new names (tirlink-icon-v3-*, tirlink-apple-touch-
  v3.png, favicon-v3.png) so no cache keeps the old icon; the old file names
  hold the new picture too. The start-up screen shows the logo
  (tirlink-logo-v2-144.webp / .png, 72 px) on the same dark ground with the
  same spinner; no service worker added (tirlink_icons_test.dart).
  No dark rim (owner, 15.11.2026: "kənarlarında qara xətt olmasın"): the
  icons (v3 names) show the logo edge to edge — its own glossy rim cut off,
  the corners the phones round off filled with the logo's own colours
  (blurred), the maskable ones the logo in the safe centre on the same
  colours; tested at the edges and inside the iOS corners.
  The new TırLink "t" icon (owner, 24.11.2026: Google showed the old icon):
  the Home Screen / manifest / apple-touch icons are the owner's IMG_8528
  (the white "t" with the chart and the orange arrow on its dark ground),
  cut square inside its rounded corners (no white corner), under new names
  tirlink-icon-v4-* / tirlink-apple-touch-v4.png; the maskable ones hold
  the logo at 80 % on its own blurred ground. Every old icon name (v3,
  Icon-*, apple-touch-icon, favicon.png / -v3) now holds the new picture,
  so no old icon is a fallback anywhere (notifications too). favicon.ico /
  tirlink-favicon-t-* and the Organization logo (tirlink-logo-org-512, T on
  white) were already the new T logo. Admin → Loqolar shows this built-in
  icon for "Telefon ikonu" (kBuiltInAppIcon); a logo the Baş admin chose
  still wins. The start-up logo and the in-app logo are unchanged.
  The start-up logo has rounded corners like the app icon (owner,
  25.11.2026: "loqo kənarları dairə şəklində olsun, kvadrat deyil"):
  index.html #app-loading img border-radius 16 px (of 72), the built-in and
  an admin's Yüklənmə səhifəsi logo alike.
  The logo stays put (owner's screen recording, 21.12.2026: it dropped ~22
  pt 0.6 s after it showed, Android and iPhone — the phone grew the page by
  its bar's height and the centred box moved): the logo's centre is the
  window's middle measured once right after the markup (<script
  id="splash-place">, --fl-splash-y; only a new width — a turn — measures
  again), the spinner hangs 50 px under it (it no longer pushes the logo
  up, so the Baş admin's logo is in the exact middle).
  The Android launch (owner's video, 22.12.2026, choice A): a tap on the
  Home Screen icon shows Android's OWN launch screen (~1.6 s: the icon in the
  middle of the whole screen) and then our start-up page (~1.1 s) — our logo
  stood ~24 pt higher and ~9 % smaller, a visible jump. In the Android Home
  Screen app only (Android + display-mode standalone) <script
  id="splash-place"> puts the logo at screen.height / 2 minus the clock's bar
  (the page starts under it; the first try without it dropped the logo ~40 pt,
  owner's 2nd video — clockBar: what the screen has more than the window,
  less the 24 navigation bar and Chrome's 56 opening toolbar, 24–48) and html.fl-android-launch makes it 78 px (an admin's own picture keeps its
  square corners); tabs, iPhone and computers unchanged
  (android_launch_logo_test.dart). The white strip at the very bottom for
  ~0.17 s right after the tap is Android's own navigation bar during the
  window's opening animation, before our page exists — the manifest's
  colours are already dark (#02050C); nothing in the page can reach it.
  The soft opening (owner, 22.12.2026, choice A, tap.az's opening as the
  sample: "yumşaq açılış ver ki yüklənmə üçün zaman qazanaq … kəskin keçid
  olmasın"): opened on Yüklər on a phone (day + night), the start-up logo
  stays until the page's own pictures (road, header logo, İş Mərkəzi, the
  first load-type icons) are drawn — at most 1.5 s after the first frame
  (FirstScreenPictures, no new requests) — and then melts away over 450 ms
  (html.fl-soft-open; before, the plain logo was cut without any fade). The
  owner accepted ~1 s more of the logo screen for a page that comes whole.
  Other pages, the computer: as before; less motion = no fade
  (soft_opening_test.dart).
  Fast opening (owner, 22.12.2026: "ikona basıldığında ən sürətli açılış …
  1.5 saniyəni keçməsin"): three causes, three changes. 1) web/push_sw.js keeps
  the whole APP SHELL of one version on the device (index.html, main.dart.js +
  its parts, boot files, fonts, first pictures — app_shell.json, written by
  scripts/app_shell_manifest.py in deploy.yml with SHA-256), so an opening
  asks the network for none of it; replaces the 07.12.2026 one-file copy and
  its version question before every start. A new version is looked for 4 s
  AFTER the page has loaded (and on coming back, at most every 10 min), put
  together completely and checked, and shows on the NEXT opening (before: at
  once); an open page keeps its own version's files; half a deploy is never
  used; APP_CACHE_ON = false is the kill switch. 2) The Baş admin's logo is
  drawn once and kept (localStorage fl_splash_ready_*); the Home Screen icon
  sizes are made once, after the opening (Cache tirlink-look-v1), no longer
  on every start. 3) The soft opening's wait for the pictures counts from the
  start of the opening (FirstScreenPictures.leaveBy 1050 ms + the 450 ms
  fade = 1.5 s) instead of up to 1.5 s more after the page was ready; a road
  picture that comes later appears softly (SoftPicture, 300 ms). Measured
  (Chromium, repeat opening): start-up logo 0.46 → 0.07 s, the logo begins to
  leave 2.8 → 1.7 s; CPU ×3: 5.8 → 2.9 s. Android's own launch screen before our
  page cannot be shortened from the site (app_file_cache_test.dart,
  soft_opening_test.dart).
  Day start-up logo (owner, 21.12.2026, choice B, SQL 0159): Admin →
  Loqolar has a fourth place "Yüklənmə səhifəsi (gündüz)" (slot splash_day,
  preview on white); in day mode the start-up page shows it, else the
  built-in day logo — never the night logo (its white letters vanished on
  the white ground); night unchanged (splash_day_logo_test, SQL 191).
  Start-up animation (PR #279 + SQL 0138, hotfix owner 30.11.2026): when
  the device's animation is on (computer on by default, phone only after the
  Baş admin enables it; the setting reaches a device on its next start),
  ONE layer shows — no old logo / spinner — the clip of the last chosen theme
  (day / night) plays to its end while the app loads behind it, the last frame
  stays until the app's first frame, then a 240 ms fade; never looped. Off,
  reduced motion, an error, refused autoplay (e.g. iPhone Low Power Mode) or no
  playback within 2.5 s → the static logo + spinner; a stalled clip holds the
  app at most its length + 1.5 s (web/index.html, startup_speed_test).
  The first open (owner, 30.11.2026: "telefonda ilk açılış yükləməsində
  animasiya görünmür"): the setting reached a device only through the app
  (localStorage fl_startup_animations_v1), so a phone's FIRST start knew
  nothing and showed the static logo. Now, with nothing kept, index.html
  reads the public startup_animations row itself (meta fl-supabase: the
  public URL + anon key, filled into build/web/index.html by deploy.yml;
  placeholders in the repo), waits at most 1.5 s, builds and keeps the same
  config the app writes; a failure = the old behaviour ("no-setting" in Admin
  → Açılış animasiyaları, which also says "ilk açılış").
  Android's launch screen and no wait for the clip (owner, 10.12.2026, "A ve
  x"): Android draws its own first screen from the maskable icon (~240 dp),
  so the logo stood ~180 dp tall; the maskable icons now hold the logo small
  (reach 15.5 % of the side: built-in tirlink-icon-v8-maskable-*, manifest
  ?v=7; the Baş admin's upload the same in index.html iconPng, the fade
  ending inside the picture's own edge) — ~57 dp there like the iPhone's
  72 pt start-up icon; the Home Screen icon's logo is smaller too (accepted);
  the "any" / iPhone icons are unchanged. An installed Android app takes it
  when Chrome refreshes its icon (days) or after adding it again. The
  start-up clip no longer holds a ready app: maybeLeaveStartup waits only for
  flHideSplash and fades the clip out mid-play (240 ms); a clip that ends
  first keeps its last frame (startup_speed_test, tirlink_icons_test).
- AutoFix self-healing (owner, 15.11.2026: "bunları həll et və avtomatik
  həll yolunu tap"): a realtime / socket drop fails several chat streams at
  once — ONE reconnect covers them all and each is counted as recovered
  (_chatReconnectPending); a picture that did not arrive (Unable to load
  asset, AbortError, network) is "network / image", recoverable, and the
  app's load-type pictures retry by themselves (RetryAssetImage: 2 s, 6 s,
  then the fallback icon; no report per card); an expired / other-browser
  e-mail link (otp_expired, code verifier) is "auth_link", the auth stream
  goes on, and the user sees "Bu link artıq işləmir … Şifrəni unutdum"
  with "Giriş" (AuthLinkNotice, appMessengerKey; 6 languages).
  Recovered realtime drops are not reported (owner, 10.12.2026, "A
  təsdiq": 78 records, every one auto-recovered): a realtime drop that
  AutoFix reconnects is held on the device (RealtimeHold); only when the
  reconnect does not help (the limiter allows no more) does it go to Admin →
  AutoFix with every held count; 5 quiet minutes = recovered, forgotten
  (autofix_realtime_hold_test.dart).
  Admin → Fon şablonları no longer throws (owner, 10.12.2026, "A"): AutoFix
  showed "Null check operator used on a null value" — a "Redaktə et" / "Sil"
  tooltip was open while the list rebuilt and a card moved to another index
  (Flutter's sliver list clears a moved child's layoutOffset for that frame).
  The page is a SingleChildScrollView + Column now, same look
  (admin_cover_tooltip_test.dart).
  The drawing engine's breakdown (owner's report, 27.12.2026, "Beli"
  28.12.2026: 28 records of one moment on an iPhone — a WebAssembly trap in
  CanvasKit's own malloc / free, then "RenderBox was not laid out" for every
  card; what damaged its memory is unknown): isEngineCrash → one record
  (engine_crash, with the engine's memory in MB, how long the page was open and
  the way back from the background), its echoes are left out; the report leaves
  (≤ 3 s), then the page loads again by itself, at most once in 2 minutes
  (flEngineReloadAllowed, pwa_guard.js; broken again sooner = when they are over). Checked in Chromium with the same
  error put into the engine (autofix_engine_crash_test.dart).
- Back swipe order (owner, 15.11.2026, Home Screen app): a swipe always goes
  ONE STEP BACK through the pages in the order they were opened (Şifrəni
  dəyiş → Şəxsi məlumatlarım → Profil → …), never forward: web/pwa_guard.js
  sees a browser move to a higher Flutter history number (forward), stops
  it before Flutter and goes one step back instead (at the first page it
  stays). Pages opened by a tap are unchanged (never_forward_nav_test.dart).
- The iPhone home bar (owner, 23.11.2026: "uygulama dəyişdirmək
  istədiyimdə səhifə öz özünə hərəkət edir"): the app-switch swipe from the
  very bottom edge no longer scrolls the page — web/pwa_guard.js keeps a
  touch that STARTS in the home-bar strip (below the floating bar: the
  safe-area inset − 12, at least 12 px; only where there is an inset) from
  Flutter from its start to its end; nothing is prevented (iOS still
  switches apps), every other touch and the bar's tabs are untouched
  (home_bar_swipe_test.dart).
  Fixed later the same day (owner: "aşağıdan yuxarı sürüşdürüb səhifəni
  qaldıranda yük kartları … hərəkətə başlayır"): the inset was always 0 —
  Flutter replaces the viewport tag without viewport-fit=cover — so the
  guard never ran. Now a fixed strip (HOME_STRIP = 28 px from the bottom,
  every touch screen): a touch starting there that moves never reaches the
  page; one that ends as a tap is handed to Flutter then (down + up), so the
  bar's lower edge still opens its tab. Checked in Chromium with real touch
  events (bottom-edge swipe = page still, the live site moved; swipes
  higher up scroll).
- Message sound only for messages that arrive while the site is open (owner,
  15.11.2026: "saytı açarkən bildiriş səsi gəlir"): MessageSoundRule — a
  new id AND written after this visit started (2 min clock grace); old
  unread messages (also when the first list comes empty) stay silent and
  only show in the counters; private and group messages alike.
- Admin → Loqolar (owner, 15.11.2026, SQL 0124): the Baş admin changes the
  logo of three places — Telefon ikonu (Home Screen / tab icon, square, not
  transparent on kAppIconGround), Ana səhifədəki loqo (left of "TırLink":
  Yüklər, computer sidebar, login page) and Yüklənmə səhifəsi (start-up
  screen): upload → frame (move / zoom, square; ImageFrameEditorScreen) →
  preview → Yadda saxla (rendered PNG in market-photos, admin_site_logo_set:
  chief admin only, Audit Log) or "Standarta qaytar" (null = built-in).
  site_logos is read by everybody (also visitors) after start
  (SiteLogos.load); the header follows at once (SiteLogos.homeLogo); the
  device keeps a copy (localStorage fl_site_logos) that the inline
  <script id="site-logos"> in index.html applies before the app loads: the
  start-up logo and the apple-touch / tab icon links + an Android manifest
  with the new icon. Nothing saved = the built-in files untouched. An
  already installed iPhone icon changes only when added again.
- Faster site, stage 1 (owner, 16.11.2026): the admins' heavy PNGs — the
  load-type templates (cargo-photos/templates/…, 2.5 MB) and page banners
  (…/hero_…, 2.7 MB) — are asked for through Supabase's image service as
  WebP at the shown size (lightImageUrl / LightImage, core/utils/
  light_image.dart: widths 480 · 640 · 960 · 1280 · 1920 · 2400, quality
  80; ~40 KB a card, ~180 KB a banner; measured Yüklər + TIR Bazarı 17 MB →
  1.2 MB); never a GIF; the original file is the fallback; stored files and
  addresses unchanged. Since 16.11.2026 (owner's meter: 300–480 ms stops on
  iPhone) also the TIR Bazarı ad photo on LIST cards (MarketPhoto light:
  true; the ad page and full screen keep the original), and a light picture
  is never shrunk again on the phone (cacheWidth only for the original
  fallback) — Safari shrinks on the main thread. Uploads are already
  shrunk on the device (≤ 1600 px, quality ~80); stored photos are not
  rewritten. Always with
  resize=contain (owner, 16.11.2026: the cards looked "zoomed in" — with
  only a width the service kept the original height and cut a narrow strip;
  now the WHOLE picture comes, lighter, the card size unchanged).
  The poster's photo on a Yüklər row too (owner, 13.12.2026: "profil
  şəkillərini sən düzəlt" — stops while scrolling): it was the full upload
  (up to 1024 px) shrunk on the phone's main thread per row; now UserAvatar
  light: true (only CargoListRow) asks the image service for avatars/… at
  its drawn size rounded up to 32 px (avatarLightUrl, WebP, the "v"
  cache-buster kept, the frame drawn in the app as before) and never shrinks
  it again; a failure = the original once, as before; every other avatar
  unchanged (avatar_light_test.dart).
- Faster site, stage 2 (owner, 16.11.2026): opened on Yüklər, what the
  first screen does not need starts after it (StartupSteps, core/startup/
  startup_steps.dart): +1.5 s messages received (badge, sound), +3 s the
  live map's movement, who is online, group chats, +5 s the new-load
  watcher and the TIRPark / TIR Bazarı new counts; opened on any other page
  everything at once; a 15 s safety net; nothing turned off.
  Smart live map (owner's choice 1, same day; changed later that day:
  "animasiya azalsın amma davam etsin, dayanmasın"): a fast phone keeps the
  moving map as before; a slow one (first moving 2 s slower than 25 frames
  a second, LiveMapSpeed) NEVER stands still while watched — it moves calmly:
  8 trucks, moved by a timer every 3 of its frame gaps (LiveMapSpeed.
  calmEvery, 0.12–0.8 s), "CANLI" breathing to the same beat; it rests only
  out of view, while scrolling and in the background.
  Measured (iPhone 13 emulation, CPU ×4): 10–20 s after opening the main
  thread blocked 9.6 s → 0, scroll 7.5 → 4.1 s, back to Yüklər 8.0 → 0.4 s.
- Faster site, stage 3 (owner, 16.11.2026, choice 1): the signs FreightLink
  Sans lacks — ₺ ₼ ₽ ₾ (TirLinkSigns, Regular + Bold) and ✓ (TirLinkCheck),
  tiny Noto subsets under OFL in assets/fonts/signs — stand in
  AppFonts.fallback after the flags, so the browser no longer downloads a
  195 KB Google font on TIR Bazarı; the İrəli çək / VIP / Premium icons are
  256-colour transparent PNGs (~100 KB → 13–21 KB each, same 256 px, same
  look at their ≤ 46 pt size).
  Later the same day (owner's picture): the icons are FLAT — green arrow,
  red-orange gem with a dark V, orange crown (same files, 2–9 KB) — and the
  "Önə çıxar" cards stand three side by side also on the phone: a plain
  card (AppColors.card, grey edge), the white title with the icon on its
  line, "3 AZN-dən" in AppColors.blue under it (no ".00" on whole amounts,
  promoFromPrice); tested for 6 languages × 320–390 pt × text size.
- Smaller app file (owner, 10.12.2026, "A + B + C"): main.dart.js 6.93 →
  5.58 MB (gzip 1.91 → 1.59 MB). A — Admin panel (/admin, AdminShell) and
  UTEP Reklam (/profile/adbiz …) are `deferred as` part files opened through
  DeferredPage (like the TIR Bazarı module); C — İş Mərkəzi (/jobs …),
  Maşınlarım's truck page (/fleet/t/:id) and TIR Park management / work
  (/tirpark/manage, /tirpark/work) the same; their first open may show the
  short spinner while the part arrives, later opens none
  (deferred_sections_test.dart: no direct import pulls them back).
  TIR Bazarı without the black frame (owner's screen recording, 21.12.2026:
  a tap on the tab showed ~0.3 s of a black screen with a spinner): its part
  ("market", 9 files, ~74 KB gzip) is read quietly once start-up step 3 is
  free AND nobody has touched the screen for 2 s (DeferredPage.
  preloadWhenIdle, main.dart → preloadMarketPart, web only; an error or 2
  minutes of touching = loaded on open as before); a DeferredPage whose part
  is loaded builds its page at once, no spinner frame. Measured (CPU ×4):
  black 0.9 s → none, content 1.9 → 1.2 s after the tap, the preload one 63
  ms task ~14 s after opening (deferred_preload_test.dart). B — the
  app's own Material / Cupertino / Widgets delegates for ONLY az · tr · ru ·
  en · ka · zh (core/localization/app_localization_delegates.dart, the same
  classes Flutter's switch returns) with Flutter's own date tables of those
  languages + en_US (app_date_tables.dart, copied unchanged), so every date,
  label and number reads as before (app_localization_delegates_test.dart
  compares them with Flutter's Global*Localizations). No design, text or SQL
  change.
- Promote anybody's ad (owner, 16.11.2026, SQL 0125: "dostuma deyə bilərəm
  ki, gir elanı aktiv elə"): every ACTIVE TIR Bazarı ad page shows the three
  "Önə çıxar" cards to every signed-in user (non-owners with the hint
  "Bu elanı siz də önə çıxara bilərsiniz — satıcıya kömək edin"); the owner
  also keeps his button under his actions. market_vip_order_create /
  market_promo_order_create no longer require the owner — any signed-in
  user, active ads only; the order is the payer's and only he pays it; the
  server sets the price; the ad changes only after a verified payment.
  Visitors see no cards. Loads keep no advertising (0102). The sheet's texts
  say "the ad", not "your ad". No message to the seller (not asked yet).
- Scroll smoothness meter (owner, 16.11.2026: "sürüşdürəndə xırda tutmalar,
  yazılar titrəyir … sürətölçən qoy və mexanizm düzəlt ki, axıcılıqda problem
  yarananda rahat məlumat götürəsən"; owner's phone: iPhone 11 Pro):
  ScrollPerfScope (core/perf/scroll_perf.dart, at the app root) measures every
  vertical scroll on every device (frames a second, the longest gap, missed
  frames; 3 frames / 100 ms are enough to judge). A poor scroll (< 45 fps or a
  gap > 100 ms) goes to Admin → AutoFix (kind freeze, source perf: page,
  screen, browser, test switches; at most once per page per 10 min and 6 per
  visit; no personal data). Admins: Ayarlar → "Sürətölçən (admin)" — a live
  box (fps · ən uzun · buraxılan; green / red) and test switches kept on the
  device only: toxunuşu hamarla (Flutter pointer resampling), xəritəni
  dayandır, kart şəkillərini gizlət. A poor scroll = under 25 fps or a gap
  over 100 ms (a steady 30 — battery saving / the 30 FPS choice — is not).
  Smooth finger (owner, 23.11.2026: "sətir axıcılığını, sürüşməni pürüzsüz
  et. Piksel-piksel keçməsin"): Flutter's pointer resampling (the old test
  switch "toxunuşu hamarla") is ON by default on phones / tablets
  (PerfFlags.resampleByDefault: iOS, Android; a computer's mouse not) — the
  finger's moves are spread evenly over the screen's frames instead of
  landing in uneven steps; the admin's switch still turns it off on his
  device (a saved choice wins).
  Only while a finger scrolls a list (owner, 24.11.2026: "loqolar üçün şəkil
  yükləmək olmur" — the gallery stopped opening): a resampled tap reached
  the app a frame late, outside the touch, and the iPhone opens the photo
  picker (also the share sheet, links) only inside the touch. Now
  GestureBinding.resamplingEnabled is on only from a finger's
  ScrollStartNotification to the finger lifting (PerfFlags.fingerScroll,
  set in ScrollPerfScope); a tap is never resampled (scroll_perf_test.dart).
  OFF by default again (owner, 24.11.2026: "sürüşmə çox yavaşdır …
  sətirlərdə ilişmə olur"): resampling draws the list 38 ms behind the
  finger (Flutter's samplingOffset) and, switched on at a scroll's start,
  held the first moves back — a catch at every start. resampleByDefault =
  false on every device; the saved choice moved to perf_resample_v2 so an
  old "on" is not carried over; only the admin's test switch turns it on.
- "FPS artırıcı" (owner, 16.11.2026: "1x 2x 3x və 30 / 40 / 50–60 fps"; the
  owner's iPhone measured a steady 30 = Low Power Mode, 2x 21 → 29 fps in
  emulation): Ayarlar → Görünüş for everyone (DisplaySpeedSettings,
  core/perf/display_prefs.dart), kept on the device: "Görüntü dəqiqliyi"
  1x · 2x · 3x (up to the screen's own; none on a 1x screen; 1x says the
  text gets blurry) and "Kadr sürəti" 30 FPS · (40 FPS only on 90 Hz+
  screens) · Maks (50–60) (default); after a change "İndi yenidən aç".
  web/index.html <script id="render-scale"> applies both before the app
  starts (devicePixelRatio = the chosen sharpness when below the screen's;
  requestAnimationFrame limited to the cap — it never makes anything
  faster) and writes native_dpr / refresh_hz. The admin's old 2x switch
  counts as 2x until a choice is made. The Profil cover opens at its shown
  size (ResizeImage; a big upload stopped Profil ~0.27 s).
- Bildirişlər (owner, 17.11.2026, SQL 0128: "mesajdan başqa gələn bütün
  bildirişlər ora gəlsin, neçə bildiriş varsa kənarına yazılsın"; "ürək və
  bildirişlər hər səhifədə sabitlənsin"): a bell LEFT of the heart on every
  page — Yüklər, TIR Bazarı, Mesajlar, Profil, the map banners of TIRPark /
  Servislər / Mağazalar (bell + heart top right there; the admin's banner
  pencil moved to the lower right) and the computer's header (its bell now
  opens Bildirişlər; Mesajlar keeps its count in the sidebar). The red
  number = my unread notices (notifications table; realtime + a read every
  20 s), never chat messages. /notifications lists them newest first (unread
  bold, "Hamısını oxunmuş et"); a tap marks it read and opens its place: a
  new offer on my load (0128) → the load, my offer accepted / rejected
  (0128) → the load, TIR Park booking (0128) / receipt (0085) / worker
  request (0088) → the park panel, İş Mərkəzi (0069) → as before. The
  offer's "Daxil olan təkliflər" on the load page and the İş Mərkəzi bell
  are unchanged. A visitor's tap opens sign-in.
  Settled ones leave (owner, 18.11.2026: "işçi təsdiqlənib, amma yenə də
  görünür … basdıqda qara səhifə"): a worker request no longer 'pending' /
  a receipt no longer 'payment_review' is hidden from the list and the count
  (asked from tir_park_workers_list / the booking; only a definite answer
  hides; stored rows unchanged); a TIRPark notice opens /tirpark/manage with
  go (it lives inside the TIRPark tab — pushed over /notifications it was a
  black page).
  Read ones leave too (owner, 22.11.2026: "toxunulub təsdiq olunduqdan
  sonra silinməlidir … baş qarışıqlığı yaranır"): a notice that is read —
  tapped, answered (Qəbul et / Rədd et) or "Hamısını oxunmuş et" — is no
  longer listed (visibleNotices skips is_read; a tapped one leaves at once);
  the row stays in the database (is_read = true), nothing is deleted.
- "Xəritə" tab (owner's picture, 20.11.2026, SQL 0129 — stage 1; stage 2 =
  Maşınlarım): the bottom bar's TIRPark tab reads "Xəritə" (nav_map, same
  place / route / new-items count). Parklar, Servislər and Mağazalar have NO
  banner any more (phone and computer, "tam çıxsın"; the hero tables stay in
  the database, nothing is prefetched for them): MapPageHeader = TırLink
  mark · "Xəritə" · 🔔 · ❤️; the search, filter and Parklar · Servislər ·
  Mağazalar (three separate pills, the chosen one orange) over the map; park
  pins carry their name on the right from zoom 10.5 (TirParkNamedPin); the
  nearby list (100 km) starts at 36 % of the map, its lowest is 20 % (the
  title above the floating bar) and it STAYS where the finger leaves it
  (snap off; only a pin lifts it — a short swipe on a card counted as a tap
  and lifted it back up). Users add parks again (0129, the 0099 rules:
  signed in, not blocked, ≥ 2 letters, nothing closer than 60 m, 10 a day,
  shown at once, an admin can hide): "TIR parkı əlavə et +" → move the map
  under the pin → name, city, amenities → "TIR parkı əlavə edildi ✓". The
  park management system is switched OFF in the app (kParkManagementOn =
  false: no "TIR Parkı" / "Park rezervasiyalarım" on Profil, no booking on
  the park card / page, no TIR Park notices); the server, parks, bookings,
  workers and their history are untouched — the flag brings them back.
  Later the same day (owner's pictures: "tam aşağıda olsun, sürüşdürüb
  açanda açılsın … xəritəni bağlamasın … sağ tərəfdə əlavə et + alt panelin
  həmən üstündə, konum işarəsi onun üzərində"): on Parklar, Servislər and
  Mağazalar the list RESTS CLOSED as one thin strip (handle + one line:
  "Yaxınlıqdakı TIR parkları · n park · 100 km" / "n servis · 100 km …",
  kTirParkSheetPeek = 58 pt), opens by a pull or a tap on that line (half
  open, kTirParkSheetOpen 0.55; a second tap closes it), a pin opens it to
  show the card; on the RIGHT, right on top of the list, the place button
  and under it the round orange + (MapAddRoundButton: Park / Servis /
  Mağaza əlavə et, its words only as a tooltip) — they ride up and down with
  the list and leave when it is opened high; "Bugünkü plan" under the
  list's line.
  "Konum üçün icazə ver" (owner, 20.12.2026, Android: the place button said
  "Mövqeyinizi təyin etmək olmadı" at once and the dot stood at Baku's
  centre; "Xəritə bölməsinə girəndə Konum üçün icazə ver yazısı çıxsın və
  konumu aktiv etdikdə konum düzgün göstərsin"): Parklar, Servislər and
  Mağazalar open through mapLocate (services/presentation/location_ask.dart)
  — location not allowed yet = the window "Konum üçün icazə ver" (Sonra ·
  İcazə ver; once a visit on entering, again from the place button; blocked
  in the browser = where to open it + "Yenidən"); allowed = straight to the
  place. A second tap while the GPS still searches waits for the same answer
  (UserLocationController._running); on the web no timeLimit reaches the
  browser (geolocator_web 4.1.4 sends it in microseconds: 15 s ≈ 4 h — the
  app's own .timeout limits it), a 30 s old fix is taken at once
  (gpsSettings), and a coarse first answer (> 60 m) is refined by the GPS
  for up to 30 s. The maps draw "my place" only for a real position — never
  the city guessed from the internet connection (map_location_ask_test.dart).
  A pasted coordinate (owner, 21.12.2026: "Google xəritələrdən kopyalanan
  koordinatı yapışdırdıqda … xəritədəki koordinatla eyni işləsin" — the text
  went to Nominatim, which answered with a nearby object): the Parklar and
  Servislər / Mağazalar searches read it first (core/utils/coordinates.dart
  parseCoordinates: "40.4293, 49.7681", "40,4293 49,7681", 40°25'45.5"N
  49°46'05.2"E, a full Google Maps link — !3d!4d, ?q= / query=, @lat,lng; a
  maps.app.goo.gl short link has no numbers and is not read) and the map goes
  to exactly that point at zoom 17 (kCoordinateZoom; the add-park pin lands
  on it); nothing is sent to the address service; impossible numbers say
  "Yer tapılmadı" (coordinates_test.dart).
  Satellite view (owner, 21.12.2026: "xəritəyə peyk görüntüsü … pulsuz" →
  "TomTom ilə davam et"): on Parklar, Servislər and Mağazalar a round button
  over the place button (MapSatelliteButton, map-satellite; satellite icon,
  map icon in the accent colour while on) switches the street map ↔ TomTom's
  satellite tiles (MapSatellite, core/widgets/map_tiles.dart:
  api.tomtom.com/map/1/tile/sat/main, free daily tile allowance; "© TomTom"
  credit); the choice is kept on the device (map_satellite_v1); other maps
  (route map, park panel) stay street. The key is the GitHub secret
  TOMTOM_KEY passed by deploy.yml (--dart-define); no key = no button, the
  maps as before (map_satellite_test.dart).
  Switching keeps the map's place (owner, 21.12.2026: "peyk görüntüsü açıq
  vəziyyətdə Parklar, Servislər, Mağazalar arasında keçid etdikdə ekran
  qaralır 3-4 saniyə" → "1, 2 və 4"): each pill is its own page with a new
  map that started elsewhere (Parklar Baku zoom 10 → my place 11, Servislər /
  Mağazalar zoom 11 → 12), so every switch downloaded two other sets of tiles
  over the dark ground. Now MapCameraMemory (core/widgets/map_camera_memory
  .dart) keeps where the Xəritə map stood in this visit; the next one opens
  exactly there and does not jump to my place on its own (_fromMemory); "my
  place" is one zoom on all three (kMyPlaceZoom = 12). Measured in Chromium:
  Parklar → Servislər asked 30 new tiles before, 0 now
  (map_camera_memory_test.dart).
  Two fingers turn the map (owner, 22.12.2026, "kompas düyməsi ilə
  birlikdə"): ONLY Parklar, Servislər and Mağazalar (kTurnableMapInteraction,
  core/widgets/map_rotation.dart); a pinch zooms unless the fingers clearly
  turn first (gesture race, 20°); every pin, its name and my place stay
  upright (MarkerLayer rotate: true); MapCameraMemory keeps the turn between
  the three; while turned a round compass button (MapCompassButton,
  map-compass, map_north "Şimala qaytar", the needle points north) stands
  over the satellite button and a tap turns the map back to north (then it
  goes). Every other map keeps rotation off (map_rotation_test.dart).
  The compass's place (owner's picture, 22.12.2026, "həmişə görünsün";
  then "şəkil yalnız yer üçün idi, rəngin fərqi yoxdur, dizaynımıza uyğun
  et"): ALWAYS shown, right-aligned under the filter button — under the
  pills on Parklar / Mağazalar, under the category chips on Servislər — no
  longer in the bottom buttons; the look of the maps' round buttons
  (AppColors.card, AppColors.line, 50 pt) with a needle drawn in code
  (CompassPainter: accent north half + a small N, textSoft south half) that
  turns with the map; a tap on a turned map turns it back to north.
  The user's own place (owner, 21.11.2026: "işıq kimi yanıb sönsün, diqqət
  çəksin", mockup approved) blinks on Parklar, Servislər and Mağazalar:
  MyLocationDot (core/widgets/my_location_dot.dart) — the blue dot with its
  white ring, a breathing glow and a light wave spreading out and fading
  every 1.8 s, in its own RepaintBoundary; phones asking for less motion
  get a still halo.
- "Maşınlarım" (owner's pictures and answers, 20.11.2026, SQL 0130 —
  stage 2 of the Xəritə tab; lib/features/fleet): "Xəritə | Maşınlarım"
  under the header on Parklar / Servislər / Mağazalar and on /fleet
  (inside the Xəritə tab; a visitor signs in first). A carrier adds his own
  trucks by hand: name ("Volvo FH 2022"), plate, the driver's name. The
  page: "n maşın · n boş · n işdə" + "Maşın əlavə et", "Ümumi" (income ·
  expenses · profit per currency), Maşınlar | İş cədvəli, today's date +
  Hamısı / Boş / İşdə, truck cards (Boşdur green / İşdədir orange; a busy
  truck shows its job "14:30 • Bakı → Gəncə ›", a free one "İş əlavə et" and
  "Boş maşın elanı ver" → /trucks/new), "Yaxın işlər", the driver's own
  trucks apart, "Sürücü kodu ilə qoşul". Truck page /fleet/t/:id: profit
  ("Qazanc" / "Mənfi qazanc") = the jobs' agreed prices − the APPROVED
  expenses, per truck and per currency (AZN · USD · EUR · RUB · TRY, never
  converted), "Danışılan qiymət", İşlər (planned → active → done /
  cancelled), Rasxodlar (a tap: name, amount, currency, Yadda saxla, Sil).
  The driver joins with the owner's one-time code (7 days) using his own
  account; he sees his truck and its jobs WITHOUT prices
  (fleet_driver_jobs) and writes expenses that wait ("Təsdiq gözləyir"):
  the owner gets a bell notice (fleet_expense → the truck page) and presses
  Təsdiqlə / Rədd et (or edits = approves); only then it counts; the notice
  leaves once decided. "Bugünkü plan" (today's next job + "Cədvələ bax")
  stands over the nearby parks on the map. Server: own rows only (RLS), every
  write through fleet_* functions, a double tap never adds twice
  (client_key), "Sil" = deleted_at (history kept), nothing deleted.
  The driver from the registered users (owner, 20.11.2026, SQL 0131): typing
  the driver's name (≥ 2 letters) lists TırLink accounts (picture, name,
  blue badge — no phone / e-mail, never oneself or a blocked account,
  fleet_driver_search, ≤ 10); "Seç" → on save he gets a bell notice "…
  sizi sürücü kimi əlavə edir" with Qəbul et / Rədd et and the truck shows
  "Sürücü təsdiqi gözləyir" (pending_driver_id) — never linked without his
  yes (fleet_driver_answer: yes = linked like the code, the owner is told
  either way); ✕ on the chosen one takes it back; a name not in the list
  is just typed as before; the one-time code stays. The truck page's
  "Sürücünü hesabla bağla" (owner, 21.11.2026: "kodla deyil, axtarılaraq
  əlavə edilsin") opens the same search (showFleetDriverSearch: name →
  accounts → tap = the invitation, he answers Qəbul et); the one-time code
  is only the small "Kodla qoşulma" link at its bottom. The truck page's
  Qazanc card has the approved expenses' total in red on the right
  ("Rasxod", per currency) with "+ n təsdiq gözləyir" under it.
  The "Ümumi" card (owner's design, approved in the design editor
  21.11.2026): the card glows blue (AppColors.blue border + glow), one row
  of three tiles per currency — Gəlir and Qazanc glowing tiles, Rasxodlar
  plain with the amount in AppColors.accentFill, Qazanc green (red when
  negative); each amount with its currency. The app draws the glow exactly like the
  editor (owner, 21.11.2026: "fon rəngi eyni deyil, kölgə çox görünür"):
  glowing tiles keep AppColors.card as their ground (Flutter paints a
  shadow under the box too; the web glow lies only outside), blur
  kFleetGlowBlur = 21.6 (= CSS 26 px), 40 % colour, 53 % border.
- No empty first screen, no second load at start-up (owner, 22.11.2026:
  "ilk açanda 0 maşın gəlir, sonra yenidən yüklənir … kartlar iki dəfə
  yüklənməsin"): currentUserIdProvider takes the id of the session
  Supabase restores on the device before runApp() (sessionUserIdProvider)
  until the auth stream's first answer, so pages read their data ONCE with
  the right account; the same id from the stream re-reads nothing, a real
  sign-out still clears it (test/auth_start_test.dart). AutoFix's admin-
  command poll and report flush no longer throw when the page becomes
  visible before Supabase has started (an uncaught error on every cold
  start).
- Coming back to the app keeps the place (owner, 23.11.2026, iPhone 11 Pro
  Home Screen app: "başqa tətbiqə keçib geri qayıdanda səhifə aşağıdan
  yuxarıya avtomatik sürüşür"): on coming back the token is renewed and the
  users row read could fail for a moment — the auth stream then said
  "signed out", every list (they all follow currentUserIdProvider) emptied,
  the iOS bounce slid the page up and the lists were read again from the
  top. Now a failed read for the SAME session keeps the known user
  (userAfterFailedRead; another account or nobody known = as before), so
  the lists, the page and its scroll place stay; a real sign-out still
  clears them (auth_resume_test.dart). Android uses the same path.
- A sign-out the user did not ask for (owner, 28.11.2026: on the computer —
  the TırLink app window with Chrome and Edge open — "daxil oluram, 10–15
  saniyə sonra giriş səhifəsinə qaytarır"): every window of the site shares
  the session and hears the others (Supabase's BroadcastChannel), so an old
  window whose own refresh failed signed every window out. SessionGuard
  (core/auth/session_guard.dart, started in main.dart) offers this window's
  last refresh token back to the server once (at most once a minute) after
  such a sign-out: a really signed-out / deleted / blocked account is
  refused and stays out; "Hesabdan çıxış" (SessionGuard.userSignsOut) is
  never offered back. Each one goes to AutoFix ("gözlənilməz çıxış":
  reason = another window / sessionExpired, restored, the local clock's
  difference from the server's in seconds).
- Who stays in a closed site (owner, 24.11.2026, SQL 0134: "sayt bağlıdır
  aktiv etdiyimdə sadəcə icazə girişi olan istifadəçilər saytda qala bilir:
  admin, Baş admin və icazə verilən istifadəçi"): Admin → İstifadəçilər →
  Redaktə et has "Bağlı saytda girişə icazə" (users.login_allowed, empty =
  no; admin_user_login_allowed_set, admins only, Audit Log; a trigger stops
  anybody giving it to himself). While the site is closed (0068) admins, the
  Baş admin and the allowed accounts use the app (site_status 'allowed',
  SiteStatus.blocks); everybody else, visitors too, sees the notice as
  before; its button reads "Giriş" (allowed accounts sign in there). Server:
  login_allowlist_hook — a Supabase "Customize Access Token" hook the owner
  switches on in Authentication → Hooks — refuses a not-allowed sign-in /
  token renewal only while the site is closed (no registration then either);
  any error inside lets the token through; the app says "Sayt hazırda
  bağlıdır …" (error_site_closed). An open site: everybody as before.
- The about page in six languages (owner, 24.11.2026, SEO): plain HTML
  pages GitHub Pages serves directly (no app, no #/ route) — AZ stays at
  /haqqimizda/ (its text, canonical and JSON-LD unchanged; only the hreflang
  links and the language links added), TR /tr/hakkimizda/, EN /en/about/,
  RU /ru/o-nas/, KA /ka/about/, ZH /zh/about/ (hreflang zh-Hans). Each: the
  full text in its language with the app's own section names, its own
  title / description / canonical, a WebPage JSON-LD (the same publisher as
  the Organization), the same reciprocal hreflang set + x-default =
  /en/about/, plain links to the other languages, no redirect, no meta
  keywords, no unproven claims. sitemap.xml lists them with xhtml:link
  alternates; no app pages, ads or #/ routes (seo_pages_test.dart).
- Messages tab lists only chats the user is part of (even for admins).
  Shown once, whole (owner's screen recording, 21.12.2026: the list changed
  3–4 times in 1.4 s — the group alone, then chats with "?" / "Şəxsi
  söhbət", then the names): Mesajlar keeps its spinner until the chats, the
  groups, the order data (chatClears / chatActivity) and every partner's
  name have answered, at most 2 s (kChatListHold; then what has come is
  shown, as before); once shown the list never turns back into the spinner
  (chatListReady, chat_list_logic_test.dart). Pictures still come by
  themselves; no new requests, no SQL.
- Users block one another (owner, 24.11.2026, SQL 0135: "istifadəçilər bir
  birlərini blok edə bilsinlər … Mesajlar → ada basılaraq profilə keçilir və
  sonda Blok et"): another person's profile ends with "Blok et" (signed in,
  never one's own; "Blokdan çıxar" once blocked), always asked first
  ("{name} bloklansın?" Xeyr · "Bəli, blok et"; confirmAndSetUserBlock,
  chat/data/user_blocks.dart). Server: user_blocks (read only by the
  blocker, written only through user_block_set), user_block_state ({i_blocked,
  blocked_me}); a trigger refuses every private message across a block, both
  ways ('user_blocked'; admins still write). The chat shows ChatBlockedBar in
  place of the field ("Bu istifadəçini blokladınız" + Blokdan çıxar / "Bu
  istifadəçiyə mesaj göndərmək mümkün deyil"); old chats and messages stay,
  nothing deleted; without 0135 nothing changes (user_blocks_test.dart, SQL 172).
  Silent for the blocked one (owner, 24.11.2026, SQL 0136: "bloka atılan
  istifadəçi bloklayanın səhifəsini boş görməlidir … bloklanma barəsində
  bildiriş verilməməlidir … profil şəkli … erişimi sınırlansın"): he gets
  NO notice — his field stays, his messages are saved with
  messages.blocked_drop (set only by the trigger, never changed later) and
  never reach the blocker (not shown, no unread count / sound, no push, do
  not move the chat up in my_chat_activity; still dropped after an
  unblock); only the blocker sees ChatBlockedBar. The blocker's page is
  EMPTY for him (profile-empty-for-blocked: the plain cover, initials, the
  name, Mesaj yaz, Blok et — no picture, cover, presence, badge, age,
  country, phone, catalogue, services or loads); the chat header and the
  Mesajlar list show no picture / presence (user_blocked_me_ids), the call
  and WhatsApp buttons get no number. A visitor's public view is unchanged.
- "WhatsApp ilə davam et" (owner's picture, 24.11.2026: "fayl göndər
  basdıqda … WhatsApp birbaşa istifadəçinin WhatsApp mesaj bölməsini açsın …
  ikonu ən başda 1-ci olsun"): the FIRST row of a direct chat's attach sheet
  (above Şəkil · Kamera · Olduğum məkan · Fayl; ChatWhatsAppRow, a green
  round icon) opens wa.me/<the other person's number> inside the tap (iPhone);
  the number is the one the server releases (get_user_contact, read when the
  chat opens); hidden / not released / no country code = greyed with the
  reason. Groups have no such row (chat_whatsapp_row_test.dart).
  Straight into WhatsApp (owner, 24.11.2026: "bir başa WhatsApp profilini
  açsın"): on a phone the row opens whatsapp://send?phone=… in the same
  window inside the tap (core/utils/whatsapp_open.dart openWhatsAppChat) —
  no wa.me "Continue to chat" page; if the app did not open within 1.6 s
  (not installed) a notice offers "Brauzerdə aç" (wa.me) with a new tap; a
  computer keeps wa.me.
- The chat header's "son görülmə: …" (owner, 22.11.2026: "axıcı olsun və
  avtomatik sürüşərək geridə qalan qismi görünsün"): MarqueeText
  (core/widgets/marquee_text.dart) — when it does not fit it rests 1.6 s,
  glides smoothly to its end (28 pt / s), rests, glides back, repeats; a
  text that fits stands still; less motion = the plain ellipsis.
- Chat links and long chats (owner, 16.11.2026): http(s) / www links in a
  message (direct and group) are underlined and open with a tap in a new
  tab (LinkifiedText; only http / https). Older messages stay in the
  archive: the newest 300 load first and the next 300 come by themselves
  when the top nears the screen (ChatOlderLoader, groups too); a round ⌄
  at the lower right shows once the user reads further up, with the count
  of new messages that came in meanwhile, and brings the chat back to the
  newest message (ChatJumpToLatest, widgets/chat_scroll.dart).
- Loads page header is compact (owner, 27.10.2026): the logo with the
  slogan "Yüklər dünya üzrə hərəkətdədir" in one small line under it; no
  big headline / "CANLI XƏRİTƏ" label over the map on the phone (the
  computer keeps its hero text). The "CANLI" badge stays on the map.
- App Store / Google Play, stage 1 (owner, 26.12.2026: "Bəli, app.tirlink
  olsun, 1-ci mərhələyə başla"; "Yayimlama adi Tirlink olsun"): the stores'
  app id is app.tirlink, the name there "Tirlink" (in the app the brand
  stays TırLink). Payments, the stores' review and publishing come last.
  Legal pages in six languages, plain HTML with one section per language
  ("#ru"): /privacy.html, /terms.html, /delete-account.html
  (core/legal/legal_links.dart; Ayarlar has both). Registration has a box
  "İstifadə şərtləri və Məxfilik siyasəti … qəbul edirəm" (required), the
  same sentence stands under Google / Apple on the login page. "Şikayət et"
  on another person's profile and in the long-press menu of his message
  (features/reports/report_user.dart → public.reports, target 'user' with
  the message quoted → Admin → Şikayətlər). SQL 0160: bad words
  (blocked_words, server only; "word*" = any ending) are saved as "***" in
  messages, ads, comments and names; nothing is ever refused. SQL 0161:
  "Hesabı sil" erases the user's ads, profile page and numbers (an ad with a
  chat / shipment / payment keeps an empty hidden row, messages stay under
  "Silinmiş istifadəçi"), then the app removes his uploaded pictures
  (own_files_eraser.dart); the admin's delete is as before
  (store_rules_test.dart, SQL 192 + 193).
  Stage 2 (owner, 31.12.2026: "2-ci mərhələyə başlayaq … çatışmazlıqları aradan
  qaldıraq"; the site itself is unchanged): Android builds with Flutter 3.50's
  tools (AGP 9.3.1, Kotlin 2.4.20, Gradle 9.5.0), id app.tirlink, name
  "Tirlink", place permission; iPhone: the same id and name, iOS 15, the
  reasons for place / camera / pictures / microphone. Only in the phone apps:
  Paylaş copies the site's link (appPageLink; it threw), Google comes back to
  app.tirlink://login-callback (needs that address in Supabase's Redirect
  URLs), day / night at once (AppRestartScope), voice messages
  (voice_file_native.dart) and the two sounds (assets/sounds) work, no "FPS
  artırıcı". STORE_APP=true (isStoreApp, core/config/store_app.dart) hides
  every buy button (Önə çıxar, the blue badge's "Aktiv et", Reklam sifarişi) —
  never set for the site. "Şikayət et" also ends an İş Mərkəzi ad, an empty
  truck ad and a TIR park page (owner, 31.12.2026; site and apps, never on
  one's own; a visitor signs in first; reportAd / reportPark in
  features/reports/report_user.dart: an ad = target 'user' (its owner), a park
  = 'other', with the name and link in the details; no SQL). Still open: Apple
  sign-in, the iPhone app's push, the map services' terms, the store key
  (store_app_test.dart).
  Notifications of the Android app (owner, 01.01.2027: "Android uygulamada
  bildirişlərə icazə vermir" → "Başla"; docs/WEB_PUSH.md): the site's events,
  texts and choices, sent by push-send through Firebase (secret
  FCM_SERVICE_ACCOUNT in Supabase; GOOGLE_SERVICES_JSON in GitHub for the
  build; neither in the repository). Written in Kotlin (PushChannel.kt,
  PushService.kt), NOT with the firebase_* Flutter packages: those would make
  the site's main.dart.js bigger. Asked only by "Bildirişləri aktiv et" in
  Ayarlar; one notification per chat "(+n)"; a tap opens the chat / page over
  the open one. No SQL: the device code is kept as
  https://fcm.googleapis.com/app/<code>. The site's push is unchanged
  (android_push_test.dart, push_test.ts).
- Lists move by whole pixels (owner's screen recording, 27.12.2026: "saytda
  titrəmə var"): the engine draws a line of text on a whole pixel, cards and
  pictures at the exact broken place, so while a list glided each text jumped
  up to half a pixel against its card (measured in his video, 2x sharpness).
  WholePixelScrollBehavior (core/widgets/whole_pixel_scroll.dart, main.dart)
  draws every up / down list on a whole pixel, the night road picture too;
  the scroll's speed, feel and taps are Flutter's own. No pinned slivers in
  such a list (they would tremble instead; whole_pixel_scroll_test.dart).
  No catch when the finger lifts (owner, 27.12.2026: "titrəmə olmasın"):
  Flutter begins the glide one frame late (30 · 30 · 0 · 29 pt, worst at the
  battery saver's 30 frames); SteadyBouncing / SteadyClampingScrollPhysics
  (same file) begin the same glide that much earlier — speed, length and end
  as Flutter's (steady_lift_test.dart). A list that sets its own physics uses
  the Steady… class.
  The trial page /sinaq-yukler.html (owner, 27.12.2026: "Hazırla"; hidden,
  noindex, made-up sample loads, no server): Yüklər-like cards the BROWSER
  scrolls, to compare on the phone in Low Power Mode (iOS holds the page's
  own drawing to 30 frames there). Taken out once the owner has decided.
  Yüklər scrolled by the browser, stage 1 (owner, 27.12.2026: "Bəli, 1-ci
  mərhələyə başla"): ONLY an admin with Ayarlar → Sürətölçən → "Sınaq: Yüklər
  səhifəsinin yeni sürüşməsi" on (off by default, on that device,
  perf_browser_feed) sees Yüklər as HTML the phone's browser scrolls
  (lib/features/cargo/presentation/browser_loads, its own deferred part, web
  only); the same loads, order, counts, texts and actions as the classic page,
  which stays for everybody else and is the fallback. Everything typed by users
  is escaped (esc / safeImageUrl). A sheet / page over it takes the touches
  (_watchCover). On iPhone the flags are the phone's own (Safari cannot draw
  the app's flag font). By day it says color-scheme "only light": Safari 27.3
  (Adaptive Dark Mode) darkened its light page on a phone in dark mode (owner's
  pictures, 27.12.2026); then the whole site by day (index.html html.day, "hər
  ikisinə bəli"). Startup slow no longer counts a start spent in the
  background; the meter's switches= names browser_feed. Stage 2 (owner,
  27.12.2026, "yeni Yüklər səhifəsini tamamlamağa başla"): the Premium places
  card (swiped, dots), pull to refresh (130 px from the top, the app's round
  sign) and Daşıyıcılar (the same cards and buttons; a phone number never
  stands in the page's HTML) are on the new page too, still only for the admin's switch. Measured with drawing held to 30
  frames: 55 against 13 a second. Stages 2–4 (all functions · comparison ·
  everybody) only with the owner's yes (browser_loads_test.dart).
  TIR Bazarı's ad list too (owner, 27.12.2026, "bəli, TIR Bazarı səhifəsinə
  başla"; the same admin switch, now "Yüklər və TIR Bazarı"): features/market/
  presentation/browser_market, its own deferred part — banner, "Elan yerləşdir",
  search, Premium places, ad cards in the same order, floating "Filtrlər", pull
  to refresh; the filter sheet, Marka → Model, forms and the ad page are the
  classic ones. Shared: browser_parts.dart, browser_view_web.dart. Measured:
  55 against 13 frames a second (drawing held to 30), opening 1.05 against
  2.57 s (CPU ×4). Next, each only with his yes: Mesajlar, Profil, the
  lists, İş Mərkəzi + Maşınlarım, a chat (browser_market_test.dart).
  The load page and the ad page too (owner, 27.12.2026, "Beli bawla"; the same
  switch): the top line and the bottom panel stay the classic ones, only the
  middle is scrolled by the browser (browser_load_page.dart, browser_ad_page
  .dart, shared look browser_detail_html.dart); the lists read their parts ahead
  quietly (BrowserPart.warm, never waited for). Measured (30 frames held):
  55 against 18–20 a second, opening not slower (browser_detail_test.dart).
  Mesajlar's list too (owner, 28.12.2026, "Birləşdirdim"; the same switch):
  features/chat/presentation/browser_chats, its own part read ahead from
  Yüklər; the header, the search field and the delete question stay the
  classic ones. A row pulled to the left past 40 % (or a quick flick) or held
  0.5 s asks about deleting (data-sw, BrowserPageView.onSwipe / onHold); a
  slanted move scrolls the list. Measured (30 frames held): 56 against 16 a
  second; first open the same, coming back to the tab ~0.08 s later at CPU ×4
  without a graphics card (the second drawing layer every such page has)
  (browser_chats_test.dart).
  The inside of a chat too, a person's and a group's (owner, 28.12.2026,
  "Bəli, söhbətin içini yeni üsula keçirməyə başla"; the same switch):
  features/chat/presentation/browser_thread, its own part read ahead after
  Mesajlar's. Only the messages; the header, the writing field and the menu
  stay the classic ones. The box is anchored to its end (column-reverse) and
  stands ready with the wait sign while the messages are on their way (else
  opening was ~0.2 s slower at CPU ×4; now ~0.05 s). 40 rows are written at
  first, the loaded ones 60 at a time as the top comes near, then the archive
  (300) as before. His idea of loading 10 at a time was measured first: 10 and
  300 messages scroll alike in the classic chat (17 / 17–18 frames), so the
  drawing was the cause, not the count. Measured (30 frames held): 56 against
  17–18 a second (browser_thread_test.dart).
  Profil and "Mənim fəaliyyətim" too (owner, 28.12.2026, "Birləşdirdim, bəli,
  Profil səhifəsinə başla"; the same switch): features/auth/presentation/
  browser_profile, its own part read ahead from Yüklər. The rows (texts, icons,
  what a tap does) are written once in profile_screen.dart and shown by both
  pages; the whole page is HTML, its header too. "Şəxsi məlumatlarım" stays the
  classic form (it has text fields). Measured (30 frames held): 51 against 15
  a second; opening not slower (browser_profile_test.dart).
  Bildirişlər and Bəyəndiklərim too (owner, 28.12.2026, "Bildirişlər və
  Bəyəndiklərim səhifələrinə başla"; the same switch): features/favorites/
  browser_lists, one part read ahead from Yüklər and imported ONLY by
  browser_lists_part.dart (a deferred part counts as loaded only for the file
  that loaded it — a second importer showed a grey page). Title, "Hamısını
  oxunmuş et" and the four tabs stay the classic ones; a swipe to the side
  still changes the tab. Measured (30 frames held): 53–54 against 14–15 a
  second; the first open of Bildirişlər ~0.2 s later at CPU ×4 without a
  graphics card, later opens not (browser_lists_test.dart).
  Elanlarım, a person's page (/user/:id), a service / shop page and a TIR park
  page too (owner, 28.12.2026, "Birləşdirdim, bəli, Elanlarım və profil
  səhifələrinə başla"; the same switch): features/browser_pages, one part read
  ahead from Yüklər, imported ONLY by pages_part.dart. The top lines, hearts,
  windows and forms stay the classic ones (a person's page has its title line in
  the HTML); what a button does is written once and used by both pages. A phone
  number is never in the HTML for a visitor or when hidden. Measured (30 frames
  held): 52–53 against 14–16 a second; opening not slower the first time
  (browser_pages_test.dart).
  Maşınlarım (the list and a truck's page) and İş Mərkəzi (home, Mənim
  elanlarım, the lists, an ad, applications, notices) too (owner, 28.12.2026,
  "Beli iw merkezi utep reklam mawinlarim sehifelerine bawla"; the same switch):
  features/browser_work, two parts read ahead from Yüklər, each imported ONLY by
  its own file (work_part.dart, jobs_part.dart). Headers, forms and windows stay
  the classic ones; who may do what and what a button does are written once and
  used by both pages; a driver gets no prices in the HTML. Measured (30 frames
  held): 52–53 against 14–15 a second (browser_work_test.dart).
  UTEP Reklam too (owner, 28.12.2026, "Birləşdirdim, bəli, UTEP Reklam
  səhifələrinə başla"; the same switch, only narrower than 900 px): Reklam
  idarəetməsi, a company's panel (Gün · Ay · İl), the notebook, a worker's
  kassa page and "Mənim hesabım" (browser_work/adbiz_*.dart), one part read
  ahead from Profil, imported ONLY by adbiz_part.dart. Every number, check and
  action is worked out by the classic screens and handed over (adbiz_data.dart);
  the pages read and write nothing themselves. Headers, windows and menus stay
  the classic ones. Its text fields are the phone's own (PageField,
  browser_field.dart: the classic controllers and formatters; what is typed
  stays while the lists refresh; the field stays in sight over the keyboard).
  Measured (30 frames held): 52–58 against 16–20 a second; the first open
  sooner, later ones ~0.03–0.06 s later at CPU ×4 (browser_adbiz_test.dart).
  A dropped connection in a group (owner, 28.12.2026, "qrup problemini də
  düzəlt"; for EVERYBODY): an open group chat keeps its messages instead of
  "could not load" and is joined again by itself like a person's chat (AutoFix
  reconnect, coming back to the app) (group_chat_drop_test.dart).
  For EVERYBODY (his picture: "resim kartlari gorunmesin"): the phone's ad page
  shows no small pictures under the big one; the computer keeps them.
- Login page (owner, 27.12.2026: "x işləmir"): ✕ and the language button lie
  over the form, whose scroll area took their taps on a short screen
  (login_close_test.dart).
- WhatsApp OTP / Meta work is paused until the owner says "Meta davam".
- One account for everyone: no role step at signup. In Profil the user
  turns on any combination of Daşıyıcı · Yük verən · Usta / Servis · Satış
  (users.activities, 0039). Turning one off deletes nothing and never
  closes existing chats; users.role is kept as it was.
- TIR Bazarı sale ads are published at once, no admin approval (owner,
  18.10.2026, 0041); the admin moderates afterwards (deactivate, VIP,
  delete). Chat from an ad opens the full-screen `/chat/:id`.

## 6. Daimi inkişaf və kod təhlükəsizliyi qaydaları (owner, 25.10.2026)

These rules apply to every future change, together with §1–§5 (they do
not replace them). Main principle: *tapşırıqdan kənar işlək sistemi
qoruyaraq, tapşırığın tamamlanması üçün zəruri bütün əlaqəli
dəyişiklikləri sərbəst həyata keçir.*

1. **Mövcud sistemi qoru.** Tapşırığa aid olmayan funksiyaları,
   dizaynları, məlumatları və faylları dəyişmə; işlək funksiyaları
   səbəbsiz yenidən yazma və silmə. GitHub, Supabase və tətbiq
   arxitekturasını qoru (§1). İstifadəçi məlumatlarına və mövcud
   elanlara zərər vurma (§3).
2. **Zəruri əlaqəli dəyişikliklərə icazə var.** Tapşırığın düzgün
   işləməsi üçün başqa funksiya da dəyişməlidirsə, onu da et — yalnız
   zəruri hissəni, səbəbini yekun hesabatda yaz. Əlaqəli funksiyaları da
   test et. Yalnız simptomu yox, əsas səbəbi düzəlt.
3. **İşi tam yekunlaşdır.** Hər xırda addım üçün təsdiq istəmə.
   Razılaşdırılmış tapşırığı analiz, kod və testlə birlikdə bitir; test
   xətalarını imkan daxilində özün düzəlt. Eyni problemin təkrar
   qayıtmasına yol vermə (regression test əlavə et, §2.4).
4. **Dəyişikliklərin təhlükəsizliyi.**
   - Hər tapşırıq ayrıca branch və PR-da (§2.2).
   - Mövcud funksiyaların pozulmadığını uyğun testlərlə yoxla (§2.5–2.7).
   - SQL miqrasiyası və verilənlər bazasında riskli dəyişiklik üçün
     **əvvəlcədən** sahibin təsdiqini al.
   - `main`-ə birləşdirmə və canlı yayım yalnız sahibin təsdiqi ilə.
   - Təsdiqsiz məlumat silmə, cədvəl dəyişmə və ya təhlükəli əməliyyat yox.
   - Sahibdən təsdiq yalnız həqiqətən vacib və riskli qərarlarda istənir.
5. **Resurslara qənaət.** Lazımsız araşdırma və təkrar əməliyyatdan
   yayın; mövcud kodu və komponentləri təkrar istifadə et; tapşırığı
   mümkün qədər bir iş dövründə bitir. Məhdudiyyət varsa, konkret
   səbəbini və ən praktik həllini bildir.
6. **Yekun hesabat** (qısa, hər tapşırıqdan sonra, §2.8 ilə birlikdə):
   - Nə dəyişdi?
   - Hansı əlaqəli funksiyalar düzəldildi?
   - Hansı testlər keçdi (burada / GitHub / yoxlanmayıb)?
   - Hansı problemlər qaldı?
   - PR linki.
