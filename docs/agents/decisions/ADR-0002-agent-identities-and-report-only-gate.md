# ADR-0002: GitHub Apps for agent identities; report-only agent gate first

- Status: accepted (stage 4A only)
- Date: 29.11.2026 · Proposed by: Claude, analysed by ChatGPT · Accepted by: owner

## Context

All agents act through the owner's GitHub account, so GitHub cannot tell
who wrote a commit, comment, label or review, and the owner cannot approve
an agent's PR (GitHub forbids approving one's own PR). The owner wants
hand-offs through GitHub with as little manual copying as possible, without
new costs.

## Decision

1. Agent identities will be **GitHub Apps** (`tirlink-claude`,
   `tirlink-codex`; Copilot keeps GitHub's own reviewer identity) — stage 4B,
   only after the owner's approval.
2. Stage 4A ships the **agent gate in report-only mode**: a neutral check per
   PR head SHA; not required; runs from `main`; read-only + `checks: write`.
3. Evidence counts only for the head SHA and only from identities GitHub
   records; comments are never PASS; a Copilot review alone is not an audit
   PASS; owner approval is UNVERIFIED until identities are separated.
4. Budget for extra automation: **0 USD**; existing subscriptions only; no
   new paid API service.
5. The owner's GitHub login stays on the PC for now (owner, 29.11.2026).
6. No local Codex poller and no self-hosted runner yet.

## Consequences

- Good: the owner sees in every PR what is proven and what is not, without
  blocking anything; the rules are tested in CI.
- Limit: until 4B nothing can be PASS for the owner approval, so the gate
  cannot become required before 4B.
- Risk: the shared Windows user lets agents read each other's files and
  logins (see `AGENT_GATE.md`).

## Alternatives considered

- Bot (machine) user accounts — rejected for now: a second human-like account,
  long-lived tokens, less fine-grained than an App.
- Making the gate required at once — rejected: it would block every PR, since
  owner approval cannot be verified yet.
