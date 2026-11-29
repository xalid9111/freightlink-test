// Agent gate — GitHub runner (stage 4A, report only).
//
// Run by .github/workflows/agent-gate.yml from the code on `main` (never the
// PR's code). Reads the GitHub API, evaluates each PR with gate_logic.dart
// and writes ONE check run "agent-gate (report-only)" on the PR's head SHA
// with conclusion "neutral" — it never blocks a merge.
//
// Every evidence list is read page by page (paging.dart); an incomplete list
// makes the affected proof UNVERIFIED, an API error skips the PR's report —
// never a PASS from partial data (Copilot audit, 29.11.2026).
//
// Only dart: libraries (no packages, no pub get).
// Env: GITHUB_TOKEN, GITHUB_REPOSITORY, GITHUB_EVENT_NAME, GITHUB_EVENT_PATH,
//      GITHUB_STEP_SUMMARY (optional). Local checks only (never set by the
//      workflow): GATE_PR (one PR number), GATE_DRY_RUN=1 (write nothing).

import 'dart:convert';
import 'dart:io';

import 'gate_logic.dart';
import 'paging.dart';

const gateCheckName = 'agent-gate (report-only)';
const maxPrsPerRun = 30;
const maxOlderCommits = 10;

late final String _repo;
late final String _token;
final _client = HttpClient()..connectionTimeout = const Duration(seconds: 20);

Future<({Object? body, String? link})> _call(String method, String path, [Map<String, dynamic>? body]) async {
  final uri = Uri.parse(path.startsWith('http') ? path : 'https://api.github.com$path');
  if (uri.host != 'api.github.com') throw HttpException('refusing to call $uri');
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
    throw HttpException('$method ${uri.path} → ${res.statusCode}: ${text.length > 300 ? text.substring(0, 300) : text}');
  }
  return (body: text.isEmpty ? null : jsonDecode(text), link: res.headers.value('link'));
}

Future<Object?> _api(String method, String path, [Map<String, dynamic>? body]) async => (await _call(method, path, body)).body;

Future<PagedList> _all(String path, {String? key}) => readEveryPage((url) => _call('GET', url), path, key: key);

Future<PagedList> _checkRuns(String sha, {String? name}) {
  final q = name == null ? '' : '&check_name=${Uri.encodeQueryComponent(name)}';
  return _all('/repos/$_repo/commits/$sha/check-runs?per_page=100$q', key: 'check_runs');
}

Future<Set<int>> _targetPrs() async {
  final event = Platform.environment['GITHUB_EVENT_NAME'] ?? 'schedule';
  final input = (Platform.environment['GATE_PR'] ?? '').trim();
  if (input.isNotEmpty) return {int.parse(input)};
  Map<String, dynamic> payload = {};
  final path = Platform.environment['GITHUB_EVENT_PATH'];
  if (path != null && File(path).existsSync()) {
    payload = jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  }
  switch (event) {
    case 'pull_request_target':
      return {(payload['pull_request'] as Map)['number'] as int};
    case 'check_run':
      final run = payload['check_run'] as Map;
      if (run['name'] == gateCheckName) return {};
      return {for (final p in run['pull_requests'] as List? ?? const []) (p as Map)['number'] as int};
    default: // schedule
      final open = await _api('GET', '/repos/$_repo/pulls?state=open&per_page=$maxPrsPerRun') as List;
      return {for (final p in open) (p as Map)['number'] as int};
  }
}

/// The AutoFix CI workflow's numeric id, registered from the default branch
/// at [GateConfig.ciWorkflowPath]; null when it cannot be confirmed.
Future<int?> _ciWorkflowId() async {
  const config = GateConfig();
  final file = config.ciWorkflowPath.split('/').last;
  try {
    final w = await _api('GET', '/repos/$_repo/actions/workflows/$file') as Map;
    if (w['path'] == config.ciWorkflowPath && w['state'] == 'active') return w['id'] as int;
  } catch (e) {
    stdout.writeln('::warning::AutoFix CI workflow not resolved: $e');
  }
  return null;
}

int? _workflowIdCache;
var _workflowIdResolved = false;

Future<GateReport?> _evaluatePr(int number) async {
  final pr = await _api('GET', '/repos/$_repo/pulls/$number') as Map<String, dynamic>;
  if (pr['state'] != 'open') return null;
  final base = pr['base'] as Map?;
  if (base?['ref'] != (base?['repo'] as Map?)?['default_branch']) return null; // only PRs into main
  final head = (pr['head'] as Map)['sha'] as String;
  if (!_workflowIdResolved) {
    _workflowIdCache = await _ciWorkflowId();
    _workflowIdResolved = true;
  }
  final workflowId = _workflowIdCache;
  final incomplete = <String>{};
  void track(PagedList l, String what) {
    if (!l.complete) {
      incomplete.add(what);
      stdout.writeln('::warning::PR #$number: $what incomplete (${l.reason})');
    }
  }

  var ciRuns = <Map<String, dynamic>>[];
  if (workflowId != null) {
    final r = await _all('/repos/$_repo/actions/workflows/$workflowId/runs?head_sha=$head&per_page=100', key: 'workflow_runs');
    track(r, 'ciRuns');
    ciRuns = r.items;
  }
  final headRuns = await _checkRuns(head);
  track(headRuns, 'checkRuns');
  final commits = await _all('/repos/$_repo/pulls/$number/commits?per_page=100');
  // The commits list stops at 250 entries: compare with the PR's own count.
  if (!commits.complete || commits.items.length < (pr['commits'] as int? ?? 0)) incomplete.add('commits');
  final older = [for (final c in commits.items) c['sha'] as String].where((s) => s != head).toList();
  final recent = older.length > maxOlderCommits ? older.sublist(older.length - maxOlderCommits) : older;
  final olderTestRuns = <Map<String, dynamic>>[];
  for (final sha in recent) {
    final r = await _checkRuns(sha, name: const GateConfig().testCheckName);
    track(r, 'olderTestRuns');
    olderTestRuns.addAll(r.items);
  }
  final reviews = await _all('/repos/$_repo/pulls/$number/reviews?per_page=100');
  track(reviews, 'reviews');
  final comments = await _all('/repos/$_repo/issues/$number/comments?per_page=100');
  track(comments, 'comments');
  final files = await _all('/repos/$_repo/pulls/$number/files?per_page=100');
  final fileNames = [for (final f in files.items) f['filename'] as String];
  final prFiles = files.complete && fileNames.length >= (pr['changed_files'] as int? ?? 0) ? fileNames : null;

  return evaluate(
    pr: pr,
    headCheckRuns: headRuns.items,
    olderTestRuns: olderTestRuns,
    reviews: reviews.items,
    comments: comments.items,
    ciWorkflowId: workflowId,
    ciRuns: ciRuns,
    prFiles: prFiles,
    incomplete: incomplete,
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
      // No report for this PR rather than a report built on partial data.
      failures++;
      stdout.writeln('::warning::agent-gate could not report PR #$number: $e');
    }
  }
  _client.close(force: true);
  // A report-only gate must not turn red on an API hiccup; the warning above
  // shows in the run. Configuration errors (missing env) exit 2 above.
  if (failures > 0) stdout.writeln('$failures PR(s) not reported.');
}
