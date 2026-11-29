# LABELS — GitHub labels for agent tasks

> Owner: **Claude**. The labels are created in stage 2 (owner approves).
> Colours are only a suggestion.

| Label | Meaning | Set by |
|---|---|---|
| `status:draft` | Idea / task text being written | ChatGPT (via owner), owner, Claude |
| `status:ready` | Owner approved, may start | **owner only** |
| `status:in-progress` | Author agent works on it | author agent |
| `status:needs-test` | PR open, CI green, waiting for Codex | author agent |
| `status:needs-audit` | Test PASS, waiting for Copilot | Codex |
| `status:awaiting-owner` | Audit PASS, waiting for the owner | Copilot / Claude |
| `status:changes-requested` | A test or audit failed | Codex / Copilot |
| `status:blocked` | Needs an owner decision or waits for another PR | anyone |
| `agent:chatgpt` · `agent:claude` · `agent:codex` · `agent:copilot` | Who has the ball now | whoever hands off |
| `risk:low` · `risk:medium` · `risk:high` | Impact if it goes wrong | author, owner may change |
| `sql:required` | A migration must be run by hand by the owner | author |
| `area:cargo` · `area:market` · `area:chat` · `area:tirpark` · `area:services` · `area:profile` · `area:admin` · `area:adbiz` · `area:fleet` · `area:ci` · `area:docs` | Part of the app | author |
| `type:feature` · `type:bug` · `type:audit` · `type:test` · `type:docs` · `type:chore` | Kind of work | author |
| `owner-approved` | Reserved for stage 4; until then **never set by an agent** | owner only |

Existing default labels (`bug`, `documentation`, `enhancement`, …) stay.
