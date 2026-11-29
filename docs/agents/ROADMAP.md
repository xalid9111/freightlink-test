# ROADMAP — stages of the coordination system

> Owner: **Claude** drafts, the **owner** approves each stage separately.
> Stages 0–3 are done; stage 4A is in review. Each later step needs the
> owner's approval. Extra automation budget: 0 USD (owner, 29.11.2026).

| Stage | What | Who | Touches the app? | State |
|---|---|---|---|---|
| 0 | Analysis of GitHub + local setup | Claude | no | done 29.11.2026 |
| 1 | Documents, templates, Copilot instructions | Claude → owner merges | no | done (PR #272) |
| 2 | GitHub settings: `main` ruleset, labels, delete branch on merge | owner (Claude wrote the steps) | no | done 29.11.2026 |
| 3 | Agent folders `D:\TirLink-claude`, `-codex`, `-copilot` (`git worktree`) | Claude | no (existing folders kept) | done 29.11.2026 |
| 4A | `agent-gate` **report only** (`docs/agents/AGENT_GATE.md`) + `CLAUDE.md` §1 + workflow test | Claude | CI only | **in review** |
| 4B | GitHub Apps `tirlink-claude`, `tirlink-codex`; agents stop using the owner's login (when the owner decides) | owner + Claude | no | waiting |
| 4C | Copilot automatic review + trusted audit verdict | owner | no (cost: within existing subscriptions only) | waiting |
| 4D | `agent-flow`: FAIL → back to the author, max 3 fix rounds, emergency stop, board | Claude | CI only | waiting |
| 4E | Pilot P1 (analyze warnings) through the whole chain | all | per task | waiting |
| 4F | `agent-gate` becomes a **required** check in `main-protection` | owner | no | waiting |
| 5 | More pilot tasks (`docs/agents/TASKS.md` P2–P6) | all | per task | waiting |
| 6 | Automatic hand-offs through GitHub | owner decides | no | research below |

## Stage 2 — protect `main` (GitHub ruleset, no bypass)

- Require a pull request before merging; block direct push, force push and
  deletion of `main`.
- Required status check: `check` (AutoFix CI). From stage 4 also
  `agent-gate`.
- Require branches to be up to date before merging (no stale base).
- Require conversation resolution.
- Settings: "Automatically delete head branches" on; auto-merge stays off.
- Labels from `docs/agents/LABELS.md`.

Note: the owner's own account is also an agent account today, so a
"bypass for admins" would also be a bypass for every agent — the ruleset
must have **no bypass list**. Deploy (`deploy.yml`, push to `main`) keeps
working, because merges of PRs are still pushes to `main`.

## Stage 4 — identity and the gate

**Problem.** All agents act as `xalid9111`. GitHub cannot tell an agent's
comment, label or review from the owner's, and GitHub never lets an
account approve its own PR.

**Identities (needed before any trusted gate):**

| Agent | Identity | How |
|---|---|---|
| Owner | `xalid9111` | only the owner's browser / phone; no agent holds its token |
| Claude | its own bot account or the Claude GitHub App | fine-grained token / app installation limited to this repo |
| Codex | the ChatGPT Codex GitHub connector, or its own bot account | same |
| Copilot | GitHub's own Copilot reviewer identity | built in |

**Gate design (`agent-gate`, read-only workflow, required check):**

1. Reads the PR's current head SHA.
2. **Test proof:** a commit status / check `tirlink/test` = success **on that
   SHA**, created by the Codex identity (the ruleset can pin a required
   check to one GitHub App as its source).
3. **Audit proof:** a review on that SHA (`commit_id`) by the Copilot
   reviewer (or the audit identity) with no open critical / high finding.
4. **Owner approval:** a GitHub review "Approve" by `xalid9111` on that SHA.
   Possible only once PR authors are bot identities. Ruleset: "dismiss stale
   approvals when new commits are pushed" + "require approval of the most
   recent push".
5. Anything missing, from another account, or on an older SHA → red, the
   merge button stays locked.

It never trusts the text of a comment; it trusts what GitHub records (the
creator account / app and the SHA). Adding the workflow needs one line in
`CLAUDE.md` §1 and an update of `test/workflows_test.dart` (owner approves).

## Stage 6 — automatic hand-offs (research)

| Option | Gives | Needs | Risk / cost |
|---|---|---|---|
| Copilot code review, auto-requested by the ruleset | audit on every PR without copying text | Copilot plan with code review | lowest effort, first step |
| Claude GitHub Action (`@claude` in an Issue / PR) | Claude starts work from an Issue and opens the PR | `anthropics/claude-code-action`, API key **only as a GitHub Secret** | paid per use; must never get `main` write past the ruleset |
| Codex cloud (`@codex` on a PR / task) | review or code from GitHub | ChatGPT plan + GitHub connector | cloud has no emulator / Android Studio |
| Codex local (ASUS ROG) picks up `status:needs-test` | real device / emulator tests | a local script that polls GitHub (outbound only) with a limited token; or the owner starts Codex | no inbound access to the PC |
| Label-driven workflow (`status:*` change → comment / notify the next agent) | the chain moves without the owner copying text | a small workflow with `issues` / `pull_request` permissions only | low |
| ChatGPT | task texts | GitHub connector (read) or the owner pastes into an Issue form | no write access |
| Self-hosted runner on the ASUS ROG | GitHub runs emulator tests on the PC | — | **not allowed** while the repo is public: a fork PR could run code on the owner's PC |

Realistic order: Copilot auto-review → label workflow that pings the next
agent → `@claude` from Issues → a local Codex poller. The owner keeps the
merge in every variant.

## Public vs private repository (analysis, no change made)

| Area | Public (now) | Private on GitHub Free | Private on GitHub Pro |
|---|---|---|---|
| GitHub Pages for https://tirlink.app | works | **not available — the site would go down** | works, custom domain stays |
| Deploy workflow | unchanged | Pages part fails | unchanged |
| Actions minutes (Linux) | free, unlimited | 2,000 min / month included | 3,000 min / month included |
| Our use | ≈ 850 runs in Nov. 2026, AutoFix CI ≈ 5 min each | likely over the limit | likely somewhat over → paid extra minutes |
| Rulesets / branch protection | available | not available for private repos | available |
| Code and plans visible to others | yes | no | no |
| Supabase, domain DNS, payments of the app | not affected | not affected (site down is the effect) | not affected |

Conclusion: going private needs at least GitHub **Pro** (paid per month)
plus probably extra Actions minutes; on Free the live site stops. Check the
current prices on GitHub's pricing page before deciding — they change.
