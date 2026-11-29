// Agent gate — GitHub runner (stage 4A, report only).
//
// Run by .github/workflows/agent-gate.yml from the code on `main` (never the
// PR's code). Reads the GitHub API, evaluates each PR with gate_logic.dart
// and writes ONE check run "agent-gate (report-only)" on the PR's head SHA
// with conclusion "neutral" — it never blocks a merge.
//
// Only dart: libraries (no packages, no pub get).
// Env: GITHUB_TOKEN, GITHUB_REPOSITORY, GITHUB_EVENT_NAME, GITHUB_EVENT_PATH,
//      GATE_PR (optional PR number), GITHUB_STEP_SUMMARY (optional),
//      GATE_DRY_RUN=1 (print only, write nothing — for local checks).

import 'dart:convert';
import 'dart:io';

import 'gate_logic.dart';

const gateCheckName = 'agent-gate (report-only)';
const maxPrsPerRun = 30;
const maxOlderCommits = 10;

late final String _repo;
late final String _token;
final _client = HttpClient()..connectionTimeout = const Duration(seconds: 20);

Future<Object?> _api(String method, String path, [Map<String, dynamic>? body]) async {
  final uri = Uri.parse(path.startsWith('http') ? path : 'https://api.github.com$path');
  final req = await _client.openUrl(method, uri);
  req.headers
    ..set('Authorization', 'Bearer $_token')
    ..set('Accept', 'application/vnd.github+json')
    ..set('X-GitHub-Api-Version', '2022-11-28')
    ..set('User-Agent', 'tirlink-agent-gate');
  if (body != null) {
    req.headers.contentType = ContentType.json;
    req.write(jsonEncode(body));
  }
  final res = await req.close().timeout(const Duration(seconds: 30));
  final text = await res.transform(utf8.decoder).join();
  if (res.statusCode >= 300) {
    throw HttpException('$method $path → ${res.statusCode}: ${text.length > 300 ? text.substring(0, 300) : text}');
  }
  return text.isEmpty ? null : jsonDecode(text);
}

Future<List<Map<String, dynamic>>> _list(String path) async =>
    [for (final e in (await _api('GET', path) as List)) e as Map<String, dynamic>];

Future<List<Map<String, dynamic>>> _checkRuns(String sha, {String? name}) async {
  final q = name == null ? '' : '&check_name=${Uri.encodeQueryComponent(name)}';
  final res = await _api('GET', '/repos/$_repo/commits/$sha/check-runs?per_page=100$q') as Map;
  return [for (final e in res['check_runs'] as List) e as Map<String, dynamic>];
}

Future<Set<int>> _targetPrs() async {
  final event = Platform.environment['GITHUB_EVENT_NAME'] ?? 'workflow_dispatch';
  final input = (Platform.environment['GATE_PR'] ?? '').trim();
  if (input.isNotEmpty) return {int.parse(input)};
  Map<String, dynamic> payload = {};
  final path = Platform.environment['GITHUB_EVENT_PATH'];
  if (path != null && File(path).existsSync()) {
    payload = jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  }
  switch (event) {
    case 'pull_request_target':
    case 'pull_request':
      return {(payload['pull_request'] as Map)['number'] as int};
    case 'check_run':
      final run = payload['check_run'] as Map;
      if (run['name'] == gateCheckName) return {};
      return {for (final p in run['pull_requests'] as List? ?? const []) (p as Map)['number'] as int};
    default: // schedule, workflow_dispatch without a number
      final open = await _list('/repos/$_repo/pulls?state=open&per_page=$maxPrsPerRun');
      return {for (final p in open) p['number'] as int};
  }
}

Future<GateReport?> _evaluatePr(int number) async {
  final pr = await _api('GET', '/repos/$_repo/pulls/$number') as Map<String, dynamic>;
  if (pr['state'] != 'open') return null;
  final head = (pr['head'] as Map)['sha'] as String;
  final commits = await _list('/repos/$_repo/pulls/$number/commits?per_page=100');
  final older = [for (final c in commits) c['sha'] as String].where((s) => s != head).toList();
  final recent = older.length > maxOlderCommits ? older.sublist(older.length - maxOlderCommits) : older;
  final olderTestRuns = <Map<String, dynamic>>[
    for (final sha in recent) ...await _checkRuns(sha, name: const GateConfig().testCheckName),
  ];
  return evaluate(
    pr: pr,
    headCheckRuns: await _checkRuns(head),
    olderTestRuns: olderTestRuns,
    reviews: await _list('/repos/$_repo/pulls/$number/reviews?per_page=100'),
    comments: await _list('/repos/$_repo/issues/$number/comments?per_page=100'),
  );
}

Future<void> main() async {
  _repo = Platform.environment['GITHUB_REPOSITORY'] ?? '';
  _token = Platform.environment['GITHUB_TOKEN'] ?? '';
  final dryRun = Platform.environment['GATE_DRY_RUN'] == '1';
  if (_repo.isEmpty || _token.isEmpty) {
    stderr.writeln('GITHUB_REPOSITORY and GITHUB_TOKEN are required.');
    exitCode = 2;
    return;
  }
  final summaryPath = Platform.environment['GITHUB_STEP_SUMMARY'];
  var failures = 0;
  for (final number in await _targetPrs()) {
    try {
      final report = await _evaluatePr(number);
      if (report == null) continue;
      stdout
        ..writeln('PR #$number: ${report.title}')
        ..writeln(report.markdown);
      if (summaryPath != null) File(summaryPath).writeAsStringSync('${report.markdown}\n', mode: FileMode.append);
      if (dryRun) continue;
      await _api('POST', '/repos/$_repo/check-runs', {
        'name': gateCheckName,
        'head_sha': report.headSha,
        'status': 'completed',
        // Report only (stage 4A): never success / failure, never blocks.
        'conclusion': 'neutral',
        'output': {'title': report.title, 'summary': report.markdown},
      });
    } catch (e) {
      failures++;
      stdout.writeln('::warning::agent-gate could not report PR #$number: $e');
    }
  }
  _client.close(force: true);
  // A report-only gate must not turn red on an API hiccup; the warning above
  // shows in the run. Configuration errors (missing env) exit 2 above.
  if (failures > 0) stdout.writeln('$failures PR(s) not reported.');
}
