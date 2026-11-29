# HANDOFF — passing a task to the next agent

> Owner of this format: **Claude**. A hand-off is a **comment on the Issue
> or PR**, not an edit of this file. Copy the block, fill it in, post it,
> then move the labels (`status:*`, `agent:*`).

## When

- Claude → Codex: PR open, CI green → `status:needs-test`, `agent:codex`.
- Codex → Copilot: TEST_REPORT `PASS` → `status:needs-audit`, `agent:copilot`.
- Copilot → owner: AUDIT_REPORT `PASS` → `status:awaiting-owner`.
- Anyone → author: `FAIL` → `status:changes-requested`, `agent:<author>`.
- Anyone → owner: a decision is needed → `status:blocked`.

## Comment format

```markdown
<!-- tirlink:handoff v1 -->
### HANDOFF
- Task: #<issue>
- From: <agent> → To: <agent | owner>
- PR: #<pr> · Branch: `<branch>`
- Head SHA: `<full 40-character SHA>`
- CI (`check`) on this SHA: green | red | running — <link>
- Done: <what is finished, 1–3 lines>
- Asked of the next agent: <exactly what to check / do>
- Files touched: <list>
- SQL: none | `supabase/migrations/NNNN_*.sql` (owner runs it by hand)
- Not tested here: <list, or "nothing">
- Risks / notes: <short>
```

Rules: one hand-off per step; the SHA must be the PR's head at the moment
of writing; no secrets, tokens or personal data; Azerbaijani summary line at
the end when the owner is the receiver.
