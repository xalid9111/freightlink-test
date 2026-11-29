# AGENTS.md — how AI agents work together on TırLink

> **Xülasə (sahib üçün):** Bu fayl bütün AI agentlərinin (ChatGPT, Claude,
> Codex, Copilot və gələcəkdə qoşulacaqların) birgə iş qaydasıdır. Layihənin
> öz qaydaları `CLAUDE.md`-dədir və dəyişmir — bu fayl onların üstündən
> yalnız **kim nə edir, iş necə ötürülür, merge nə vaxt mümkündür** sualına
> cavab verir. Son qərar və merge həmişə layihə rəhbərinindir.

Status: stages 1–3 done (documents, `main` ruleset + labels, agent folders);
stage **4A**: the agent gate runs in **report-only** mode
(`docs/agents/AGENT_GATE.md`) — it shows, per PR head SHA, CI · Codex test ·
audit · owner approval and never blocks a merge. Later stages start only
after the owner approves each one — see `docs/agents/ROADMAP.md`.

---

## 0. Read this first (every agent, every task)

1. **`CLAUDE.md` is the project's law.** Its rules (§1 build / deploy,
   §2 process, §3 data and security, §5 owner decisions, §6 safety) apply to
   every agent, not only Claude. This file never overrides them; if the two
   disagree, `CLAUDE.md` wins and the owner is asked.
2. Talk to the owner in **Azerbaijani**, in short numbered steps.
3. Never present untested work as tested. Say what ran *here*, what ran in
   *GitHub*, and what was *not tested*.

## 1. Roles

| Role | Does | Never does |
|---|---|---|
| **Owner** (layihə rəhbəri, GitHub `xalid9111`) | Approves tasks (`status:ready`), decides, merges, runs SQL in the Supabase editor | — |
| **ChatGPT** — strategy | Architecture, technical task texts (goal, acceptance criteria, files likely touched, risk), decision proposals (ADR drafts) | Writes to the repository (it has no write access; the owner or Claude turns its text into an Issue) |
| **Claude** — main coding | Code, tests, branches, commits, pull requests; owns `docs/agents/STATUS.md` and `docs/agents/TASKS.md` | Pushes to `main`, merges, deploys, touches the live Supabase, runs SQL, approves for the owner |
| **Codex** — local test lab (ASUS ROG) | Local runs: `flutter analyze / test / build`, Android Studio, emulator `TirLink_API36`, local Supabase, browser and performance measurements; posts **TEST_REPORT** on the PR | Writes code into another agent's PR branch (it reports instead; a fix becomes its own task), touches the live Supabase |
| **Copilot** — independent audit | Code review, security and quality checks against `.github/copilot-instructions.md`; posts **AUDIT_REPORT** | Writes code, approves for the owner, merges |
| **New agent** | Gets a row in this table through an owner-approved PR before its first task | Anything before that |

Shared bans (all agents, from `CLAUDE.md` §3/§6 and the owner's decisions
of 29.11.2026): no change to the live Supabase or the live site by hand; no
`supabase db push`; no secret, API key, token or password in any file,
comment, Issue or PR (the repository is **public**); no deleting users'
data; no deleting another agent's or the owner's local changes; no
automatic merge or deploy; no self-hosted runner on the owner's PC while the
repository is public; no package or design change unless the task says so.

## 2. One task = one Issue = one branch = one PR

| Item | Rule | Example |
|---|---|---|
| Task id | the GitHub Issue number | `#272` |
| Branch | `<agent>/<issue>-<short-name>` from the **latest** `origin/main` | `claude/272-market-retry` |
| Commit | normal message + trailers `Task: #272` and `Agent: claude` | |
| PR title | `[#272] <what changes>` | `[#272] TIR Bazarı: retry after a hang` |
| PR body | the template `.github/pull_request_template.md`, with `Closes #272` | |

A PR without an Issue is allowed only for an owner request given directly
in chat; the PR then says so in its first line.

## 3. The flow (labels are the state machine)

```
status:draft ─► status:ready ─► status:in-progress ─► status:needs-test
  (ChatGPT /     (owner)          (Claude)              (PR open, CI green)
   owner)
      ─► status:needs-audit ─► status:awaiting-owner ─► merged (owner)
           (Codex PASS)          (Copilot PASS)
any step ─► status:changes-requested (back to the author) / status:blocked
```

Who moves a label: the agent that finished the step moves it to the next
one and writes a **HANDOFF** comment (`docs/agents/HANDOFF.md`). Only the
owner sets `status:ready` and merges. Other labels: `agent:<name>` (who has
the ball), `risk:low|medium|high`, `sql:required`, `area:<cargo|market|
chat|tirpark|services|profile|admin|adbiz|fleet|ci|docs>`, `type:<feature|
bug|audit|test|docs|chore>`. The full list: `docs/agents/LABELS.md`.

## 4. No two writers, no stale code

1. **One folder per agent** (stage 3, planned): `D:\TirLink-claude`,
   `D:\TirLink-codex`, `D:\TirLink-copilot`, each a `git worktree`. Two
   agents never work in the same folder. Existing folders (`D:\TirLink`,
   `D:\TirLink-stability`) and their unsaved changes are kept untouched.
2. **One writer per branch.** Only the PR's author agent pushes to it.
3. **File claim.** Every task Issue lists the files it expects to touch.
   Before starting, the agent checks the open PRs' files; an overlap →
   `status:blocked` and the owner is told. Never "quickly" edit a file
   another open PR changes.
4. **Fresh base.** Start from `git fetch` + `origin/main`; before asking for
   test / audit, rebase or merge the latest `main`. Never restart work from
   an old local branch or an old patch file without re-checking it against
   `main` (`git apply --check`).
5. **One owner per shared document** (table in §6). Per-task records live in
   PR / Issue comments, not in shared files, so they never conflict.

## 5. Proof is tied to the commit (SHA)

- Every TEST_REPORT and AUDIT_REPORT names the **full 40-character head
  SHA** it checked.
- A new commit on the PR makes **every earlier test, audit and owner
  approval void** — the step is done again on the new SHA.
- CI (`AutoFix CI`, job `check`) must be green on the same SHA.

### Identity — what is trusted today, and what is not

All agents currently push and comment through the **owner's own GitHub
account**. GitHub therefore cannot tell who wrote a comment, label or
review. Until each agent has its own identity (stage 4):

- the **only** valid owner approval is the owner's own **merge click** in
  the GitHub interface;
- an agent never writes "approved", never sets `owner-approved`, never
  merges, never presses Approve, and never claims to speak for the owner;
- TEST / AUDIT comments are useful evidence, not proof of identity.

The planned gate (stage 4, `docs/agents/ROADMAP.md`) trusts only what
GitHub itself records and nobody can type: the account / app that created a
commit status or review, and the SHA it was created on — never the text of
a comment.

## 6. Documents and their single owner

| File | Owner (only writer) | What it holds |
|---|---|---|
| `CLAUDE.md` | Owner | Project rules and owner decisions (unchanged by this system) |
| `AGENTS.md` | Owner approves, Claude drafts | This protocol |
| `.github/copilot-instructions.md` | Claude drafts, owner approves | Copilot's audit checklist |
| `.github/pull_request_template.md`, `.github/ISSUE_TEMPLATE/*` | Claude | Forms |
| `docs/agents/TASKS.md` | Claude | Index of open tasks (Issues are the source of truth) |
| `docs/agents/STATUS.md` | Claude | What runs now, where, what is blocked |
| `docs/agents/HANDOFF.md` | Claude | Format of a hand-off comment |
| `docs/agents/TEST_REPORT.md` | Codex | Format of a test report comment |
| `docs/agents/AUDIT_REPORT.md` | Copilot | Format of an audit report comment |
| `docs/agents/DECISIONS.md` + `docs/agents/decisions/ADR-NNNN-*.md` | Owner approves; author of the ADR drafts | One file per decision, never edited after acceptance (a new ADR supersedes) |
| `docs/agents/LABELS.md` | Claude | Label list and meaning |
| `docs/agents/ROADMAP.md` | Claude drafts, owner approves | Stages 2–6, identity, gate, automation |
| `docs/agents/AGENT_GATE.md` | Claude drafts, owner approves | The gate's rules, states, security analysis, planned limits |

## 7. Merge rule

A PR may be merged by the owner only when **all** hold on the PR's current
head SHA: CI `check` green · TEST_REPORT `PASS` (or a written reason why a
test was not possible) · AUDIT_REPORT `PASS` (no open critical / high
finding) · `sql:required` → the SQL file was sent separately and the owner
ran it (or chose to run it after the merge) · `CLAUDE.md` §2.6 manual list
for the owner on iPhone. Red anywhere = stop (`CLAUDE.md` §2.7).

## 8. Adding an agent

1. ADR in `docs/agents/decisions/` (role, access, limits, identity).
2. Row in §1, owner of any document it writes in §6, its folder in §4.
3. Its instruction file (if its tool reads one) points here first.
