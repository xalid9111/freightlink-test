# TASKS — index of agent tasks

> Owner: **Claude** (only writer). Source of truth: GitHub Issues with the
> `status:*` labels — this file is only a readable index and may lag behind.
> Never put a secret, a phone number or personal data here (public repo).

Update rule: Claude updates this table in the same PR that opens or closes a
task, or in a docs-only PR; nobody else edits it (no merge conflicts).

## Open

| Issue | Title | Status | Agent | Branch | PR | Risk | SQL |
|---|---|---|---|---|---|---|---|
| — | Stage 4A: report-only agent gate | status:needs-test | claude | `claude/agents-gate-4a` | (this PR) | low | no |

## Planned pilot tasks (not started — owner, 29.11.2026)

Each becomes an Issue when the owner sets `status:ready`. Order = suggested.

| # | Task | Risk | Must keep |
|---|---|---|---|
| P1 | 22 `flutter analyze` warnings | low | no behaviour change; first pilot through the whole chain |
| P2 | Windows test environment: Python + UTF-8 for `scripts/validate_*.py` | low | CI (Linux) unchanged |
| P3 | Scroll monitor (`ScrollPerfScope`) lifecycle problem | medium | AutoFix perf reports, admin speed meter |
| P4 | Badge state updated without need | medium | the same counts (Mesajlar, TIRPark, TIR Bazarı, Bildirişlər) |
| P5 | ~1000 messages re-read every 20 s | **high** | message sound (once per new message, only for messages arriving while the site is open — MessageSoundRule), unread counts, push, the 20 s resync that catches a lost realtime message (owner, 13.11.2026). Plan: Codex first records today's sound / notification behaviour in tests, then read only what is newer than the last known message |
| P6 | Live map animation performance measurement | low (measure only) | the map's look; fixes only after the numbers |

## Waiting for an owner decision

| Item | Question | Since |
|---|---|---|
| PR #2 `claude/autofix-diagnostics` | Close, or redo on the current `main`? | 29.11.2026 |
| PR #3 `claude/ios-first-transition-flicker` | Close, or measure again? Conflicts with later start-up work | 29.11.2026 |
| Stage 4B | GitHub Apps `tirlink-claude`, `tirlink-codex` | 29.11.2026 |

## Done (last 10)

| Issue / PR | Title | Merged | SHA |
|---|---|---|---|
| PR #272 | Stage 1: coordination documents | 29.11.2026 | `6fd85be` |
| PR #271 | Line endings + `pubspec.lock` | 29.11.2026 | `0986450` |
| PR #270 | TIR Bazarı loading recovery, direct links | 29.11.2026 | `e232118` |
| — | Stage 2: ruleset `main-protection`, 33 labels, delete branch on merge (GitHub settings) | 29.11.2026 | — |
| — | Stage 3: agent folders (git worktrees) | 29.11.2026 | — |
