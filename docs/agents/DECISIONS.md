# DECISIONS — architecture and process decisions (ADR)

> One file per decision in `docs/agents/decisions/ADR-NNNN-<short-name>.md`
> (unique file names → no merge conflicts). An accepted ADR is never edited;
> a later ADR supersedes it. Product decisions (what the app does / looks
> like) stay in `CLAUDE.md` §5 as before; ADRs are for how we build.

| ADR | Title | Status | Date |
|---|---|---|---|
| [0001](decisions/ADR-0001-multi-agent-coordination.md) | Multi-agent coordination system | accepted (owner, 29.11.2026) | 29.11.2026 |
| [0002](decisions/ADR-0002-agent-identities-and-report-only-gate.md) | GitHub Apps for agent identities; report-only agent gate first | accepted, stage 4A (owner, 29.11.2026) | 29.11.2026 |

## ADR template

```markdown
# ADR-NNNN: <title>
- Status: proposed | accepted | superseded by ADR-MMMM
- Date: DD.MM.YYYY · Proposed by: <agent / owner> · Accepted by: owner
## Context
## Decision
## Consequences (good / bad / risks)
## Alternatives considered
```
