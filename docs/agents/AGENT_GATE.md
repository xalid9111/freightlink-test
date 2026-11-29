# AGENT_GATE — the quality gate for agent PRs

> **STATUS: POSTPONED (owner, 29.11.2026, option A).** Priority is the
> TırLink platform's stability at minimum cost. The workflow was disabled
> in Actions and `.github/workflows/agent-gate.yml` removed from `main`
> (its `checks: write` + manual run on any branch was a HIGH audit
> finding). Tests and audits are **manual**: Codex posts TEST_REPORT,
> Copilot posts AUDIT_REPORT on the PR (formats in this folder), the owner
> merges. The hardened gate (no manual dispatch, verified paging, freshness,
> fuzz tests; last commit `450101b`, Codex FAIL open) is kept in **draft
> PR #274**, branch `claude/agent-gate-hotfix`. The text below describes the
> gate as it was designed; it is not running.

> Owner: **Claude** drafts, the **owner** approves. Stage **4A** (owner,
> 29.11.2026): **report only**. The gate writes a neutral check and never
> blocks a merge. It is **not** a required check in `main-protection`;
> making it required (stage 4F) needs the owner's explicit approval.

Files: `.github/workflows/agent-gate.yml` · `scripts/agent_gate/agent_gate.dart`
(GitHub API) · `scripts/agent_gate/gate_logic.dart` (rules, no network) ·
tests `test/agent_gate_test.dart`, `test/workflows_test.dart`.

## What it shows

For every open PR, on its **current head SHA**, one check run
**"agent-gate (report-only)"** (Checks tab of the PR) with:

| Proof | Counts as PASS only when |
|---|---|
| CI | a run of the **AutoFix CI workflow itself** — numeric workflow id resolved on the default branch (today `382971589`) **and** path `.github/workflows/autofix-ci.yml` — on the head SHA, in this repository (not a fork), whose own job `check` (same check suite) succeeded; newest run per event counts (a re-run reports its latest attempt); the PR must not change `autofix-ci.yml` itself |
| Codex test | a check run `tirlink/test` created by the **`tirlink-codex` GitHub App** (stage 4B) succeeded on the head SHA |
| Audit | a trusted audit verdict on the head SHA — **not available yet** (see below); a Copilot review alone is never PASS |
| Owner approval | after stage 4B: a GitHub review **APPROVED** by `xalid9111` on the head SHA, for a PR opened by an agent identity |

| State | Meaning |
|---|---|
| ✅ PASS | proof from a trusted identity, for this SHA |
| ❌ FAIL | failed (a FAIL claim is respected even from an unverified source) |
| ⏳ PENDING | nothing yet for this SHA |
| ⚠️ UNVERIFIED | something exists, but its identity or verdict cannot be trusted (e.g. a TEST_REPORT comment written through the shared account, a Copilot review without a verdict, any owner approval before stage 4B) |
| ♻️ STALE | proof exists only for an older commit of the PR — the new commit voided it |

Principle: **unverified evidence can only make the result worse, never
better.** Text in a comment is never PASS.

## When it runs

`pull_request_target` (opened, new commit, reopened, ready, labels) ·
`check_run` completed (e.g. AutoFix CI finished; never its own check) ·
hourly `schedule` (catches new reviews) · `workflow_dispatch` (one PR or all).
Concurrency: one run per PR at a time; 5-minute timeout; at most 30 open PRs
per run; no paid service, no API key (built-in `GITHUB_TOKEN` only).

## Why the owner approval is UNVERIFIED today

All agents push and comment through the owner's account (Git Credential
Manager on the ASUS ROG). GitHub cannot tell an agent's review from the
owner's, and GitHub never lets an account approve its own PR. Until each
agent has its own GitHub App (stage 4B) **only the owner's own merge click
is an approval**; the gate states this on every PR.

## Why the audit has no PASS yet

A Copilot review is a list of comments, not a verdict, and AUDIT_REPORT
comments are written through the shared account. Planned trusted verdict
(stage 4C/4D, owner decides): Copilot code review on the head SHA **and** no
unresolved review thread (the ruleset already requires conversation
resolution) — or a check `tirlink/audit` from a separate audit App.

## CI identity (Copilot audit of PR #273, MEDIUM — fixed)

**Root cause.** The first version accepted any check run named `check` from
the GitHub Actions app. Every workflow in this repository runs as that same
app, so a job called `check` in any other workflow (also one added by a PR)
looked identical to AutoFix CI.

**Now.** The gate reads the workflow runs, not just the check name: workflow
id + file path (resolved on the default branch) → run on the head SHA → run
of this repository (fork = UNVERIFIED) → the run's own job `check` in the same
check suite → conclusion. Anything else is never PASS:

| Situation | Result |
|---|---|
| green AutoFix CI run(s) with their own green `check` job | PASS |
| only a `check` job from another workflow / file / id | UNVERIFIED |
| run of an older commit only | PENDING (the head SHA has no CI yet) |
| AutoFix CI workflow id not resolvable on `main` | UNVERIFIED |
| run from a fork / head in another repository | UNVERIFIED |
| the PR edits `.github/workflows/autofix-ci.yml` | UNVERIFIED (a CI judging its own new definition is not proof) |
| PR file list incomplete | UNVERIFIED |
| any event's newest run red / cancelled | FAIL |
| newer run or re-run attempt green after a red one | PASS |
| skipped / neutral | UNVERIFIED |

Tested in `test/agent_gate_test.dart` (group "CI: only the AutoFix CI
workflow …").

**The same question for `main-protection` (analysis only, nothing changed).**
The ruleset requires the status check `check` with source "GitHub Actions"
(integration id 15368, read from the API). GitHub's documentation describes
required checks as matched by **name** and, optionally, the **source app**;
GitHub Actions is one app for all workflows. So, by the documented
behaviour, a job named `check` in another workflow of a PR branch could
satisfy the rule, and a PR could also edit `autofix-ci.yml` itself.
**Not tested here** (it would need a test branch with a fake workflow — not
done without the owner's approval). What limits it today: all PRs come from
agents and the owner (no outside contributors with write access; fork PRs
cannot write to this repository), the owner reviews each diff before
merging, and `test/workflows_test.dart` fails CI when a new workflow file
appears — although a PR can change that test too. Options for later (owner
decides): CODEOWNERS + "require review from Code Owners" for
`.github/workflows/**` once agents have their own identities (4B); the
agent gate's CI line as a required check (4F), because it checks the
workflow identity; a unique job name for AutoFix CI is **not** a fix on its
own (any workflow can copy a name).

## Security analysis

**Least privilege (item 10).** Top-level `permissions: {}`; the job has
`actions: read` (AutoFix CI workflow id and runs), `contents: read`,
`pull-requests: read`, `issues: read`, `checks: write` (its own report
only). No secrets, no write to code, labels, PRs or Pages.
Actions pinned to commit SHAs.

**Untrusted PR code (item 10).** The workflow never checks out, builds or
runs the PR: it checks out only `scripts/agent_gate` from the default branch
(`persist-credentials: false`) and talks to the API. `pull_request_target`
is used *because* it runs the default branch's workflow; the classic danger
of that event (checking out the PR head with a privileged token) is absent
and guarded by `test/workflows_test.dart`.

**Tampering with the gate itself (item 9) — today and planned.**

| Risk | Today | Planned protection |
|---|---|---|
| A PR edits `agent-gate.yml` / the script to report PASS | No effect on that PR: the gate runs from `main` | — |
| A PR adds another workflow that writes a check named "agent-gate (report-only)" | Possible (same GitHub Actions identity) | When made required: the ruleset pins the check to GitHub Actions **and** `CODEOWNERS` + "require review from Code Owners" on `.github/workflows/**`, `scripts/agent_gate/**`, `AGENTS.md`, `CLAUDE.md` (needs separate identities, stage 4B), plus `test/workflows_test.dart`'s fixed list of workflows (CI fails on a new file) |
| An agent changes the gate on `main` | Only through a PR the owner merges | Same CODEOWNERS rule; ADR required for gate changes |
| Someone edits the ruleset | Owner's account only | Agents never get admin rights; their Apps get no `administration` permission |

**Shared Windows user (owner's requirement).** Claude, Codex and Copilot run
as the same Windows user on the ASUS ROG. Consequences: any agent can read
files of the others, use the owner's GitHub login stored in Git Credential
Manager, and (later) read another agent's App private key. Separate folders
prevent accidents, not intent. Mitigations by stage: 4B — the owner's login
is removed from the agents' environment *only when the owner decides*
(postponed by the owner on 29.11.2026), each App key in its own file with
an ACL for that use only; stronger — a separate Windows account per agent
(or Windows Sandbox / a VM) so keys and logins are not readable across
agents. Until then the owner's merge click stays the only trusted approval.

**Local Codex poller (not built — owner, 29.11.2026).** A script on the ASUS
ROG that picks PRs labelled `status:needs-test` and runs their tests would
execute PR code (Dart tests, build scripts, `pubspec` dependencies) on the
owner's PC with the owner's files, logins and the local Supabase in reach.
Required before it may exist: only PRs from this repository (no forks) and
only from agent identities on an allow-list; only after AutoFix CI is green;
run in a separate Windows account or VM without the owner's credentials;
outbound-only polling (no inbound port); a kill switch; a per-day run limit.
It remains a manual step until the owner approves this.

## Planned limits (stage 4D, documented only)

- **Max 3 fix rounds per PR**: a round = a `tirlink/test` FAIL or an audit
  FAIL followed by a new commit. After the 3rd FAIL the automation sets
  `status:blocked`, comments for the owner and does nothing more on that PR.
  The gate already shows "Düzəliş dövrü n of 3".
- **Emergency stop**: repository variable `AGENTS_AUTOMATION=off` (all
  automation workflows check it first) and the label `automation:paused`
  (per PR / Issue). The report-only gate itself keeps reporting.
- Only Issues whose `status:ready` label was set by the owner (checked in the
  Issue timeline, not trusted from text) start agent work.
- Bots never react to their own or each other's comments; one job per PR;
  timeouts; a daily cap on automatic runs; budget 0 USD (owner, 29.11.2026):
  no paid API keys, only the existing subscriptions.
