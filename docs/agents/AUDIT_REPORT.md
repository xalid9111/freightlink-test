# AUDIT_REPORT — independent code audit (Copilot)

> Owner of this format: **Copilot**. An audit is a **PR review or comment**,
> not an edit of this file. It is valid only for the SHA it names. The
> checklist lives in `.github/copilot-instructions.md`.

## Severity

| Level | Meaning | Blocks merge |
|---|---|---|
| critical | data loss, secret exposed, auth / RLS bypass, live site broken | yes |
| high | a working feature broken, `CLAUDE.md` rule broken, missing server check | yes |
| medium | bug in an edge case, missing test for changed behaviour | owner decides |
| low / nit | style, naming, small cleanup | no |

## Comment format

```markdown
<!-- tirlink:audit-report v1 -->
### AUDIT_REPORT
- Task: #<issue> · PR: #<pr>
- Head SHA: `<full 40-character SHA>`
- Result: PASS | FAIL
- Scope read: <files / whole diff>
- Checklist: secrets ✓/✗ · server checks & RLS ✓/✗ · migrations forward-only ✓/✗ ·
  i18n 6 languages ✓/✗ · colours via AppColors ✓/✗ · scope (only the task) ✓/✗ ·
  owner decisions (`CLAUDE.md` §5) kept ✓/✗ · tests added / updated ✓/✗
- Findings:
  1. [critical|high|medium|low] `path:line` — what is wrong → concrete failure
- Not checked: <what and why>
```

PASS = no open critical or high finding.
