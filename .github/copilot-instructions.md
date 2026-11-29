# Copilot instructions — TırLink (audit role)

Read `AGENTS.md` first, then `CLAUDE.md` (the project's rules). Your role is
**independent audit**: review, find problems, report. Do not write code into
the PR, do not approve on the owner's behalf, do not merge.

Project: Flutter 3.35.4 web / PWA (Riverpod, go_router) + Supabase
(Postgres, RLS, Edge Functions). Deployed by `.github/workflows/deploy.yml`
to GitHub Pages (https://tirlink.app) on push to `main` only. The repository
is **public**.

## Report

Post one review / comment in the format of `docs/agents/AUDIT_REPORT.md`,
naming the PR's **full head SHA**. Severity: critical · high · medium ·
low. PASS only with no open critical or high finding. Each finding: file and
line, what is wrong, the concrete failure it causes.

## Checklist

1. **Secrets** — no service-role key, API key, token, password, `.env`
   content or personal data in code, docs, tests, comments or workflow
   files. `.env` is never committed.
2. **Server-side security** — every admin / owner-only action is checked on
   the server (`is_admin()`, `_require_admin()`, `is_chief_admin()`, RLS);
   hiding UI is not security. New tables have RLS; no wide `grant` to
   `anon` / `authenticated` beyond what the feature needs.
3. **Migrations** (`supabase/migrations/NNNN_*.sql`) — forward-only,
   re-runnable (`if not exists`, `create or replace`), no `drop table`,
   `truncate` or bulk `delete` of users' data; a SQL test under
   `supabase/tests/local/` for new behaviour.
4. **Scope** — only what the task asks; no unrelated refactors, texts,
   colours, layouts, package versions (`pubspec.yaml` / `pubspec.lock`).
5. **Owner decisions** — nothing in `CLAUDE.md` §5 is changed or removed
   unless the task names it.
6. **UI rules** — colours only via `AppColors` / `ChatColors`; every new
   text in all six languages (`assets/i18n/az, tr, en, ru, ka, zh .json`);
   font weights as in `CLAUDE.md` §5; the brand reads "TırLink" on screen.
7. **Tests** — changed behaviour has a test (Dart unit / widget test, guard in
   `test/*_test.dart`, or SQL test). Source-string guards still match.
8. **Workflows** — only the five workflows listed in `CLAUDE.md` §1 exist
   (`test/workflows_test.dart`); `deploy.yml` triggers on push to `main`
   only; no `pull_request_target` with checkout of PR code; minimal
   `permissions:`.
9. **Web / PWA** — no new service worker (only `push_sw.js` and the
   `flutter_service_worker.js` kill switch); nothing that breaks the
   iPhone Home Screen app (`web/pwa_guard.js`, `web/index.html`).
10. **Robustness** — no endless spinner on a failed request, errors shown in
    the user's language, no `print` of personal data.

Write the summary line of your report in Azerbaijani as well (the owner
reads Azerbaijani).
