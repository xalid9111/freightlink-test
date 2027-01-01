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
    // Only these workflows exist (CLAUDE.md §1): one Pages deploy, CI, two manual / scheduled data jobs, the auth e-mail job.
    final names = Directory('.github/workflows').listSync().map((e) => e.uri.pathSegments.last).toSet();
    expect(names, {'deploy.yml', 'autofix-ci.yml', 'supabase-functions.yml', 'osm-truck-parks.yml', 'supabase-auth-email.yml', 'android-build.yml', 'ios-build.yml'});
  });

  test('Android test app (owner, 31.12.2026): manual only, reads only, no Pages, no Google Play, no key in the repository', () {
    final f = File('.github/workflows/android-build.yml').readAsStringSync();
    expect(RegExp(r'on:\s*\n\s*workflow_dispatch:\s*\n').hasMatch(f), isTrue);
    expect(RegExp(r'^\s*(push|pull_request|schedule):', multiLine: true).hasMatch(f), isFalse);
    expect(RegExp(r'permissions:\s*\n\s*contents: read\s*\n\s*\n').hasMatch(f), isTrue);
    expect(RegExp(r'deploy-pages|upload-pages|upload-google-play|SUPABASE_ACCESS_TOKEN|supabase db').hasMatch(f), isFalse);
  });

  test('iPhone test app (owner, 31.12.2026): manual only, reads only, unsigned, no Pages, no App Store, no key in the repository', () {
    final f = File('.github/workflows/ios-build.yml').readAsStringSync();
    expect(RegExp(r'on:\s*\n\s*workflow_dispatch:\s*\n').hasMatch(f), isTrue);
    expect(RegExp(r'^\s*(push|pull_request|schedule):', multiLine: true).hasMatch(f), isFalse);
    expect(RegExp(r'permissions:\s*\n\s*contents: read\s*\n\s*\n').hasMatch(f), isTrue);
    expect(f.contains('--no-codesign'), isTrue);
    expect('--dart-define=STORE_APP=true'.allMatches(f).length, 2);
    expect(RegExp(r'deploy-pages|upload-pages|altool|testflight|P12|SUPABASE_ACCESS_TOKEN|supabase db', caseSensitive: false).hasMatch(f), isFalse);
  });

  test('Agent gate workflow removed (owner, 29.11.2026, option A): only the owner brings it back', () {
    // It ran with checks: write and accepted a manual run on any branch
    // (Copilot audit, HIGH). The work is kept in PR #274 (draft); manual
    // TEST_REPORT / AUDIT_REPORT comments stay (docs/agents/).
    expect(File('.github/workflows/agent-gate.yml').existsSync(), isFalse);
    for (final f in Directory('.github/workflows').listSync().whereType<File>()) {
      expect(f.readAsStringSync().contains('scripts/agent_gate'), isFalse, reason: '${f.path} must not run the gate script');
    }
    // The script stays in the repository only as code + unit tests; if it is
    // ever run again it must stay report only: neutral, no merge, no deploy.
    final dart = File('scripts/agent_gate/agent_gate.dart').readAsStringSync();
    expect(dart.contains("'conclusion': 'neutral'"), isTrue);
    expect(RegExp(r"'conclusion':\s*'(success|failure)'").hasMatch(dart), isFalse);
    expect(RegExp(r'/merge|/merges|deployments|pages', caseSensitive: false).hasMatch(dart), isFalse);
    expect(RegExp(r"import 'package:").hasMatch(dart), isFalse, reason: 'dart: libraries only, no pub get');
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
