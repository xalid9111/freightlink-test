# STATUS — what is happening now

> Owner: **Claude** (only writer). One screen at most. Updated when a task
> starts, changes hands, is blocked or ends. No secrets, no personal data.

Last update: 29.11.2026 · by: claude

## Live

| Item | State |
|---|---|
| `main` head | `ee42f64` (PR #273) |
| Live site https://tirlink.app | deployed, Deploy green |
| AutoFix CI on `main` | green |
| `main` protection | ruleset `main-protection` active (stage 2): PR only, CI `check` required, up to date, conversations resolved, no force push / delete, no bypass, 0 approvals |
| Labels | 33 agent labels (stage 2); `owner-approved` reserved, not created |
| Agent gate | **off** (owner, 29.11.2026, option A): disabled in Actions, workflow file removed by this PR; hardened work kept in **draft PR #274** |
| Tests / audits | manual: Codex TEST_REPORT, Copilot AUDIT_REPORT comments on the PR; the owner merges |

## In progress

| Task | Agent | Folder | Branch | Step |
|---|---|---|---|---|
| Remove the agent gate workflow | claude | `D:\TirLink-claude` | `claude/remove-agent-gate-workflow` | PR open, waiting for CI and owner |

Priority (owner, 29.11.2026): the TırLink platform's stability; agent
tooling only where it is cheap and safe.

## Folders on the ASUS ROG (git worktrees of `D:\TirLink`, stage 3)

| Folder | Used by | State |
|---|---|---|
| `D:\TirLink-claude` | Claude | task branches from `origin/main` |
| `D:\TirLink-codex` | Codex (tests, emulator, local Supabase owner) | rests on `origin/main` (detached) |
| `D:\TirLink-copilot` | Copilot (VS Code, Ask mode, audit only) | rests on `origin/main` (detached) |
| `D:\TirLink` | owner / original clone | `main`, local `pubspec.lock` change kept |
| `D:\TirLink-stability`, `D:\TirLink-local-dev-hygiene` | old work (PR #270, #271) | kept as they are |

Shared on the PC: local Supabase (54321–54324) and emulator `TirLink_API36`
(owner: Codex); web ports Claude 8081 · Codex 8082 · test server 8088.

## Blocked / waiting

- Stage 4B (GitHub Apps for agents) and later: owner approval
  (`docs/agents/ROADMAP.md`). Budget for extra automation: 0 USD.
- PR #2, #3: owner decision (analysis in the stage-1 report).
- Owner's GitHub login stays on the PC until the owner decides.
