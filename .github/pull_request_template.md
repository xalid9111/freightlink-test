<!-- TırLink PR. Rules: AGENTS.md and CLAUDE.md. No secrets in this text (public repo). -->

Closes #<!-- issue number; or "Owner request in chat (no Issue)" -->

## What changes and why
<!-- Short. In Azerbaijani for the owner, technical names may stay in English. -->

## Files
<!-- Every changed file with one line "why". Files outside the task's scope must be explained. -->

## SQL
- [ ] No SQL
- [ ] SQL to run by hand by the owner: `supabase/migrations/NNNN_*.sql` (label `sql:required`)

## Proof (for the head SHA of this PR)
| Step | Who | Result | Link |
|---|---|---|---|
| CI `check` (AutoFix CI) | GitHub | ⏳ | |
| TEST_REPORT | Codex | ⏳ | |
| AUDIT_REPORT | Copilot | ⏳ | |
| Owner merge | owner | ⏳ | |

<!-- A new commit voids earlier test, audit and approval: repeat them on the new SHA. -->

## Tested
- Ran here (agent's machine):
- Ran in GitHub:
- Not tested (manual for the owner, e.g. iPhone Safari / PWA):

## Risk and rollback
- Risk: low / medium / high — why
- Rollback: Revert this PR (deploy rebuilds the previous version); migrations are additive.

## Agent
- Author agent: <!-- claude / codex / … -->
- Branch: `<agent>/<issue>-<short-name>`
