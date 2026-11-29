# TASKS — index of agent tasks

> Owner: **Claude** (only writer). Source of truth: GitHub Issues with the
> `status:*` labels — this file is only a readable index and may lag behind.
> Never put a secret, a phone number or personal data here (public repo).

Update rule: Claude updates this table in the same PR that opens or closes a
task, or in a docs-only PR; nobody else edits it (no merge conflicts).

## Open

| Issue | Title | Status | Agent | Branch | PR | Risk | SQL |
|---|---|---|---|---|---|---|---|
| — | Stage 1: coordination documents | status:needs-test | claude | `claude/agents-coordination-stage1` | (this PR) | low | no |

## Waiting for an owner decision

| Item | Question | Since |
|---|---|---|
| PR #2 `claude/autofix-diagnostics` | Close, or redo on the current `main`? (analysis in the stage-1 report) | 29.11.2026 |
| PR #3 `claude/ios-first-transition-flicker` | Close, or measure again? Conflicts with later start-up work | 29.11.2026 |
| Stage 2 | Approve the `main` ruleset and labels | 29.11.2026 |

## Done (last 10)

| Issue / PR | Title | Merged | SHA |
|---|---|---|---|
| PR #271 | Line endings + `pubspec.lock` | 29.11.2026 | `0986450` |
| PR #270 | TIR Bazarı loading recovery, direct links | 29.11.2026 | `e232118` |
