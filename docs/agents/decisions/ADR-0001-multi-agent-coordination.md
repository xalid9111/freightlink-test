# ADR-0001: Multi-agent coordination system

- Status: accepted (stage 1 only)
- Date: 29.11.2026 · Proposed by: Claude, reviewed by ChatGPT · Accepted by: owner

## Context

Four AI agents (ChatGPT, Claude, Codex, Copilot) help one owner build
TırLink. In PR #270 two agents edited the same file in the same folder at
the same time. `main` has no branch protection, all agents use the owner's
GitHub account, and the owner carries texts between agents by hand.

## Decision

1. Roles: ChatGPT strategy and task texts · Claude main coding and PRs ·
   Codex local tests, Android, emulator, performance · Copilot independent
   audit · owner final decision and merge.
2. One task = one Issue = one branch = one PR; labels are the state machine.
3. One folder per agent (`D:\TirLink-claude`, `D:\TirLink-codex`,
   `D:\TirLink-copilot`, stage 3); one writer per branch and per shared doc.
4. Test and audit results are tied to the PR's head SHA; a new commit voids
   earlier tests, audits and owner approval.
5. Until agents have their own identities, only the owner's merge click is
   an approval; the future gate trusts GitHub-recorded identity + SHA, never
   comment text.
6. Repository stays public for now; no self-hosted runner on the owner's PC.
7. Goal: hand-offs through GitHub with as little manual copying as possible
   (`docs/agents/ROADMAP.md`).

## Consequences

- Good: no two writers, traceable proof per commit, the owner sees each
  task's state in GitHub.
- Cost: more steps per change; meaningful automation needs separate agent
  identities and paid plans / API keys (kept only in GitHub Secrets).
- Risk: rules are only documents until stage 2 (ruleset) and stage 4 (gate).

## Alternatives considered

- Shared STATUS / report files edited by every agent — rejected: merge
  conflicts; reports live in PR comments instead.
- Text-only gate ("TEST: PASS" comments) — rejected: anyone with the shared
  account could type it.
