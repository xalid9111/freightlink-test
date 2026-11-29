// GitHub workflows: Pages deploy only on push to main; Edge Functions are
// deployed only by hand, with the token from a secret.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Pages deploy still runs on push to main only', () {
    final d = File('.github/workflows/deploy.yml').readAsStringSync();
    expect(RegExp(r'on:\s*\n\s*push:\s*\n\s*branches:\s*\[main\]').hasMatch(d), isTrue);
  });

  test('Edge Functions workflow: manual only, no Pages, token only from the secret', () {
    final f = File('.github/workflows/supabase-functions.yml').readAsStringSync();
    expect(f.contains('workflow_dispatch:'), isTrue);
    expect(RegExp(r'^\s*(push|pull_request|schedule):', multiLine: true).hasMatch(f), isFalse);
    expect(f.contains('pages'), isFalse);
    expect(f.contains(r'${{ secrets.SUPABASE_ACCESS_TOKEN }}'), isTrue);
    expect(RegExp(r'sbp_[A-Za-z0-9]{10,}').hasMatch(f), isFalse);
    expect(f.contains('supabase functions deploy "\${{ inputs.function }}" --project-ref jqdqtfmxnqezlsetelpi'), isTrue);
    // Newer Supabase CLIs ask before deploying; a GitHub run cannot answer (05.11.2026).
    expect(RegExp(r'functions deploy .* --yes\s*$', multiLine: true).hasMatch(f), isTrue);
  });

  test('OSM truck parks: monthly + by hand, no Pages, no push, token only from the secret, never AZ', () {
    final f = File('.github/workflows/osm-truck-parks.yml').readAsStringSync();
    expect(f.contains('workflow_dispatch:'), isTrue);
    expect(RegExp(r"schedule:\s*\n\s*- cron: '23 2 5 \* \*'").hasMatch(f), isTrue, reason: 'once a month');
    expect(RegExp(r'^\s*(push|pull_request):', multiLine: true).hasMatch(f), isFalse);
    expect(RegExp(r'pages|deploy-pages|upload-pages', caseSensitive: false).hasMatch(f), isFalse);
    expect(f.contains(r'${{ secrets.SUPABASE_ACCESS_TOKEN }}'), isTrue);
    expect(RegExp(r'sbp_[A-Za-z0-9]{10,}').hasMatch(f), isFalse);
    expect(f.contains('max-parallel: 2'), isTrue, reason: 'polite to Geofabrik');
    expect(f.toLowerCase().contains('overpass-api'), isFalse, reason: 'no public Overpass in production');
    final py = File('scripts/osm_truck_parks/import_parks.py').readAsStringSync();
    expect(py.contains("GEOFABRIK = 'https://download.geofabrik.de'"), isTrue);
    expect(py.contains('asia/azerbaijan-latest'), isFalse);
    expect(py.toLowerCase().contains('overpass-api'), isFalse);
    // Only these workflows exist (CLAUDE.md §1): one Pages deploy, the gate, two manual / scheduled data jobs.
    final names = Directory('.github/workflows').listSync().map((e) => e.uri.pathSegments.last).toSet();
    expect(names, {'deploy.yml', 'autofix-ci.yml', 'supabase-functions.yml', 'osm-truck-parks.yml', 'supabase-auth-email.yml', 'agent-gate.yml'});
  });

  test('Agent gate (owner, 29.11.2026, stage 4A): report only, runs code from main, least privilege', () {
    final f = File('.github/workflows/agent-gate.yml').readAsStringSync();
    // Never the PR's code: no pull_request trigger (that would run the PR's
    // version of this file), checkout of the default branch only, no build.
    expect(RegExp(r'^\s*pull_request:', multiLine: true).hasMatch(f), isFalse);
    expect(f.contains('pull_request_target:'), isTrue);
    expect(f.contains(r'ref: ${{ github.event.repository.default_branch }}'), isTrue);
    expect(RegExp(r'github\.event\.pull_request\.head|head\.sha|head_ref|refs/pull', caseSensitive: false).hasMatch(f), isFalse);
    expect(RegExp(r'flutter|pub get|npm|pip install', caseSensitive: false).hasMatch(f), isFalse);
    expect(f.contains('persist-credentials: false'), isTrue);
    // Least privilege: nothing at the top, the job reads + writes only checks.
    expect(f.contains('permissions: {}'), isTrue);
    expect(RegExp(r'^\s+(contents|pull-requests|issues|actions): write', multiLine: true).hasMatch(f), isFalse);
    expect(f.contains('actions: read'), isTrue, reason: 'AutoFix CI runs are read to verify the CI identity');
    expect(f.contains('checks: write'), isTrue);
    expect(RegExp(r'secrets\.').hasMatch(f), isFalse, reason: 'only the built-in token');
    // Actions pinned to a commit SHA.
    for (final m in RegExp(r'uses:\s*(\S+)').allMatches(f)) {
      expect(RegExp(r'@[0-9a-f]{40}$').hasMatch(m.group(1)!), isTrue, reason: m.group(1));
    }
    // Report only: the check is always neutral; no merge, no deploy.
    final dart = File('scripts/agent_gate/agent_gate.dart').readAsStringSync();
    expect(dart.contains("'conclusion': 'neutral'"), isTrue);
    expect(RegExp(r"'conclusion':\s*'(success|failure)'").hasMatch(dart), isFalse);
    expect(RegExp(r'/merge|/merges|deployments|pages', caseSensitive: false).hasMatch(dart), isFalse);
    expect(RegExp(r"import 'package:").hasMatch(dart), isFalse, reason: 'dart: libraries only, no pub get');
  });

  test('Agent gate hotfix (Copilot audit, HIGH): only default-branch triggers, trusted context, stop switch', () {
    final f = File('.github/workflows/agent-gate.yml').readAsStringSync();
    final on = RegExp(r'^on:\s*\n((?:[ \t]+.*\n|\s*\n)+)', multiLine: true).firstMatch(f)!.group(1)!;
    final triggers = RegExp(r'^  ([a-z_]+):', multiLine: true).allMatches(on).map((m) => m.group(1)).toSet();
    // workflow_dispatch can run another branch's YAML with checks: write; push /
    // pull_request run the branch's or PR's own version of this file.
    expect(triggers, {'pull_request_target', 'check_run', 'schedule'});
    expect(f.contains('workflow_dispatch'), isFalse);
    expect(f.contains('inputs.'), isFalse);
    expect(f.contains('GATE_PR'), isFalse, reason: 'the one-PR override is for local dry runs only');
    // The job runs only in the default branch's context, for PRs into it.
    expect(f.contains("github.ref == format('refs/heads/{0}', github.event.repository.default_branch)"), isTrue);
    expect(f.contains('github.event.pull_request.base.ref == github.event.repository.default_branch'), isTrue);
    expect(f.contains("vars.AGENT_GATE_DISABLED != 'true'"), isTrue, reason: 'emergency stop without a code change');
    final dart = File('scripts/agent_gate/agent_gate.dart').readAsStringSync();
    expect(dart.contains("if (uri.host != 'api.github.com')"), isTrue, reason: 'the token goes only to the GitHub API');
    expect(dart.contains('readEveryPage('), isTrue, reason: 'every evidence list is read page by page');
    expect(RegExp(r"_api\('GET', '/repos/\$_repo/(actions/workflows/\$workflowId/runs|commits/|pulls/\$number/(reviews|commits|files)|issues/)").hasMatch(dart),
        isFalse, reason: 'no single-page evidence reads left');
  });

  test('Supabase auth email (owner, 21.11.2026): manual only, recovery subject + body only, token from the secret', () {
    final f = File('.github/workflows/supabase-auth-email.yml').readAsStringSync();
    expect(f.contains('workflow_dispatch:'), isTrue);
    expect(RegExp(r'^\s*(push|pull_request|schedule):', multiLine: true).hasMatch(f), isFalse);
    expect(RegExp(r'pages|deploy-pages|upload-pages', caseSensitive: false).hasMatch(f), isFalse);
    expect(f.contains(r'${{ secrets.SUPABASE_ACCESS_TOKEN }}'), isTrue);
    expect(RegExp(r'sbp_[A-Za-z0-9]{10,}').hasMatch(f), isFalse);
    expect(f.contains('REF: jqdqtfmxnqezlsetelpi'), isTrue);
    // Only the recovery e-mail's two fields are sent — nothing else in Auth changes.
    expect(f.contains("'{mailer_subjects_recovery: (\$s | rtrimstr(\"\\n\")), mailer_templates_recovery_content: \$b}'"), isTrue);
    expect(RegExp(r'-X (DELETE|POST)').hasMatch(f), isFalse);
    final body = File('supabase/auth/recovery_email.html').readAsStringSync();
    expect(body.contains('https://tirlink.app/#/reset-password?token_hash={{ .TokenHash }}&type=recovery'), isTrue);
    expect(body.contains('ConfirmationURL'), isFalse, reason: 'the default link is what mail scanners use up');
    expect(File('supabase/auth/recovery_subject.txt').readAsStringSync().trim(), 'TırLink — şifrənin yenilənməsi');
  });

  test('the site lives at the root of tirlink.app: base href "/" (owner, 13.11.2026)', () {
    final d = File('.github/workflows/deploy.yml').readAsStringSync();
    expect(d.contains('--base-href "/"'), isTrue, reason: 'a sub-folder base href opens tirlink.app on a black screen');
    expect(d.contains('github.event.repository.name'), isFalse);
    expect(File('web/index.html').readAsStringSync().contains(r'<base href="$FLUTTER_BASE_HREF">'), isTrue);
  });
}
