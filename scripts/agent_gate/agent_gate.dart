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
    // 403 / 429 (rate limit), 5xx …: never turned into data.
    throw GitHubHttpError(res.statusCode, '$method ${uri.path}: ${text.length > 200 ? text.substring(0, 200) : text}');
  }
  return (body: text.isEmpty ? null : jsonDecode(text), link: res.headers.value('link'));
}

Future<Object?> _api(String method, String path, [Map<String, dynamic>? body]) async => (await _call(method, path, body)).body;

Future<PagedList> _all(String path, {required RecordId idOf, String? key, int? expectedCount, int pageLimit = 20}) =>
    readEveryPage((url) => _call('GET', url), path, idOf: idOf, key: key, expectedCount: expectedCount, pageLimit: pageLimit);

Future<PagedList> _checkRuns(String sha, {String? name}) {
  final q = name == null ? '' : '&check_name=${Uri.encodeQueryComponent(name)}';
  return _all('/repos/$_repo/commits/$sha/check-runs?per_page=100$q', idOf: numericId, key: 'check_runs');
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
      final open = await _all('/repos/$_repo/pulls?state=open&per_page=100', idOf: numericId, pageLimit: 3);
      if (!open.complete) stdout.writeln('::warning::open PR list incomplete (${open.reason}); reports of the others expire');
      final numbers = [for (final p in open.items) p['number']].whereType<int>().toList();
      if (numbers.length > maxPrsPerRun) {
        stdout.writeln('::warning::${numbers.length} open PRs; the first $maxPrsPerRun are reported, the rest expire');
      }
      return numbers.take(maxPrsPerRun).toSet();
  }
}

/// The review total from GitHub's GraphQL API (REST gives none), or null.
Future<int?> _reviewTotal(int number) async {
  final parts = _repo.split('/');
  try {
    final res = await _api('POST', '/graphql', {
      'query': r'query($o:String!,$n:String!,$p:Int!){repository(owner:$o,name:$n){pullRequest(number:$p){reviews{totalCount}}}}',
      'variables': {'o': parts.first, 'n': parts.last, 'p': number},
    }) as Map;
    final total = ((((res['data'] as Map?)?['repository'] as Map?)?['pullRequest'] as Map?)?['reviews'] as Map?)?['totalCount'];
    if (res['errors'] == null && total is int && total >= 0) return total;
    stdout.writeln('::warning::PR #$number: review total not available (${res['errors']})');
  } catch (e) {
    stdout.writeln('::warning::PR #$number: review total not available ($e)');
  }
  return null;
}

/// The PR fields that must not change while the evidence is read.
String _snapshot(Map<String, dynamic> pr) => [
      (pr['head'] as Map?)?['sha'],
      pr['updated_at'],
      pr['commits'],
      pr['changed_files'],
      pr['comments'],
      pr['state'],
    ].join('|');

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

/// The open PR into the default branch and its head SHA, or null to skip.
Future<({Map<String, dynamic> pr, String head})?> _openPr(int number) async {
  final pr = await _api('GET', '/repos/$_repo/pulls/$number') as Map<String, dynamic>;
  if (pr['state'] != 'open') return null;
  final base = pr['base'] as Map?;
  if (base?['ref'] != (base?['repo'] as Map?)?['default_branch']) return null; // only PRs into main
  final head = (pr['head'] as Map?)?['sha'];
  if (head is! String || commitSha({'sha': head}) == null) {
    throw const GitHubHttpError(0, 'the PR head SHA is missing or malformed');
  }
  return (pr: pr, head: head);
}

Future<GateReport> _evaluatePr(int number, Map<String, dynamic> pr, String head) async {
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
    final r = await _all('/repos/$_repo/actions/workflows/$workflowId/runs?head_sha=$head&per_page=100',
        idOf: numericId, key: 'workflow_runs');
    track(r, 'ciRuns');
    ciRuns = r.items;
  }
  final headRuns = await _checkRuns(head);
  track(headRuns, 'checkRuns');
  // Plain array, no total_count: complete = every page + exactly the PR's own
  // commit count (the endpoint stops at 250 entries).
  final commits = await _all('/repos/$_repo/pulls/$number/commits?per_page=100',
      idOf: commitSha, expectedCount: pr['commits'] is int ? pr['commits'] as int : -1);
  track(commits, 'commits');
  final older = [for (final c in commits.items) c['sha'] as String].where((s) => s != head).toList();
  final recent = older.length > maxOlderCommits ? older.sublist(older.length - maxOlderCommits) : older;
  final olderTestRuns = <Map<String, dynamic>>[];
  for (final sha in recent) {
    final r = await _checkRuns(sha, name: const GateConfig().testCheckName);
    track(r, 'olderTestRuns');
    olderTestRuns.addAll(r.items);
  }
  // Reviews: REST gives no total → GraphQL totalCount; unknown → incomplete.
  final reviewTotal = await _reviewTotal(number);
  final reviews = await _all('/repos/$_repo/pulls/$number/reviews?per_page=100',
      idOf: numericId, expectedCount: reviewTotal ?? -1);
  track(reviews, 'reviews');
  // Issue comments: the PR's own `comments` count.
  final comments = await _all('/repos/$_repo/issues/$number/comments?per_page=100',
      idOf: numericId, expectedCount: pr['comments'] is int ? pr['comments'] as int : -1);
  track(comments, 'comments');
  // Plain array: complete = every page + exactly the PR's changed_files.
  final files = await _all('/repos/$_repo/pulls/$number/files?per_page=100',
      idOf: filePath, expectedCount: pr['changed_files'] is int ? pr['changed_files'] as int : -1);
  track(files, 'files');
  final prFiles = files.complete ? [for (final f in files.items) f['filename'] as String] : null;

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
  Future<void> publish(GateReport report) async {
    stdout
      ..writeln('PR #${report.prNumber}: ${report.title}')
      ..writeln(report.markdown);
    if (summaryPath != null) File(summaryPath).writeAsStringSync('${report.markdown}\n', mode: FileMode.append);
    if (dryRun) return;
    await _api('POST', '/repos/$_repo/check-runs', {
      'name': gateCheckName,
      'head_sha': report.headSha,
      'status': 'completed',
      // Report only (stage 4A): never success / failure, never blocks.
      'conclusion': 'neutral',
      'output': {'title': report.title, 'summary': report.markdown},
    });
  }

  for (final number in await _targetPrs()) {
    String? head;
    try {
      final open = await _openPr(number);
      if (open == null) continue;
      var sha = open.head;
      head = sha;
      // Read the evidence, then read the PR again: if it changed meanwhile
      // (new commit, comment, file …) read once more; changed twice → UNVERIFIED.
      var pr = open.pr;
      GateReport? report;
      var closed = false;
      for (var attempt = 1; attempt <= 2 && report == null; attempt++) {
        final r = await _evaluatePr(number, pr, sha);
        final after = await _openPr(number);
        if (after == null) {
          closed = true;
          break;
        }
        if (_snapshot(after.pr) == _snapshot(pr)) {
          report = r;
        } else {
          stdout.writeln('::warning::PR #$number changed while it was read (attempt $attempt)');
          pr = after.pr;
          sha = after.head;
          head = sha;
        }
      }
      if (closed) continue;
      await publish(report ?? unreadableReport(number, sha, 'the PR changed while its evidence was read, twice'));
    } catch (e) {
      failures++;
      stdout.writeln('::warning::agent-gate could not report PR #$number: $e');
      // Fail closed: an older (maybe green) report on the same SHA must not
      // look current. GitHub shows the newest check run of a name, so write
      // an all-UNVERIFIED report now (best effort — if this POST fails too,
      // the run's warning above is the only trace).
      if (head != null) {
        try {
          await publish(unreadableReport(number, head, e is GitHubHttpError ? 'HTTP ${e.status}' : e.runtimeType.toString()));
        } catch (e2) {
          stdout.writeln('::warning::agent-gate could not write the UNVERIFIED report for PR #$number: $e2');
        }
      }
    }
  }
  _client.close(force: true);
  // A report-only gate must not turn red on an API hiccup; the warning above
  // shows in the run. Configuration errors (missing env) exit 2 above.
  if (failures > 0) stdout.writeln('$failures PR(s) not reported.');
}
