# TEST_REPORT — local test lab results (Codex)

> Owner of this format: **Codex**. A test report is a **PR comment**, not an
> edit of this file. It is valid only for the SHA it names; a new commit on
> the PR makes it void.

## Environment (ASUS ROG)

Flutter 3.35.4 / Dart 3.9.2 · JDK 17 (`D:\Development\jdk-17`) · Android SDK
36 · emulator `TirLink_API36` · local Supabase (`supabase start`, never the
live project) · release web build served like GitHub Pages (unknown path →
`404.html`). Windows checkout: line endings LF (`.gitattributes`).

## Minimum per PR

1. `git fetch` and check out exactly the PR's head SHA.
2. `flutter analyze` — 0 errors (warnings listed only if new).
3. `flutter test` — the files of the changed area + the guards it touches;
   the whole suite when the change is wide.
4. Web release build; for UI changes the critical paths of `CLAUDE.md` §2.6
   in the browser and / or the emulator.
5. Performance numbers only when the task asks (same device, same build
   mode, before vs after).

## Comment format

```markdown
<!-- tirlink:test-report v1 -->
### TEST_REPORT
- Task: #<issue> · PR: #<pr>
- Head SHA: `<full 40-character SHA>`
- Result: PASS | FAIL | PARTIAL
- Environment: <Flutter, device / emulator, browser, local Supabase yes/no>
- Commands:
  - `flutter analyze` → <0 errors / n errors>
  - `flutter test <files>` → <passed / failed counts>
  - `flutter build web --release` → <ok / failed>
- Manual / browser / emulator checks: <scenario → result, one per line>
- Performance (if asked): <metric, before → after, how measured>
- Failures: <file:line, message> (none if PASS)
- Not tested: <e.g. real iPhone Safari / PWA>
```

PASS = everything required passed; PARTIAL = something could not be run
(say why); FAIL = any failure → `status:changes-requested`.
