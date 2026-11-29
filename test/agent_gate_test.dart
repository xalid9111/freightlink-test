// Agent gate (stage 4A, report only): the rules of scripts/agent_gate/gate_logic.dart.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import '../scripts/agent_gate/gate_logic.dart';
import '../scripts/agent_gate/paging.dart';

/// Fake GitHub pages: url → (body, link header).
PageFetch pages(Map<String, ({Object? body, String? link})> byUrl, {Set<String> fail = const {}}) => (url) async {
      if (fail.contains(url)) throw Exception('HTTP 502');
      return byUrl[url] ?? (body: null, link: null);
    };

/// A GitHub list URL (per_page = 100) for page [page] of endpoint [path].
String gh(String path, int page) => 'https://api.github.com/$path?per_page=100&page=$page';

/// The Link header GitHub sends on page [p] of [total] (page-number pagination).
String? ghLink(String path, int p, int total) {
  if (total <= 1) return null;
  return [
    if (p < total) ...['<${gh(path, p + 1)}>; rel="next"', '<${gh(path, total)}>; rel="last"'],
    if (p > 1) ...['<${gh(path, p - 1)}>; rel="prev"', '<${gh(path, 1)}>; rel="first"'],
  ].join(', ');
}

/// [n] records with numeric ids, 100 per page, GitHub-like Link headers;
/// wrapped ({"total_count", "workflow_runs"}) or a plain array.
PageFetch book(int n, {bool wrapped = true, int? total, String path = 'list'}) {
  final map = <String, ({Object? body, String? link})>{};
  final pagesCount = n == 0 ? 1 : (n + 99) ~/ 100;
  for (var p = 1; p <= pagesCount; p++) {
    final rows = [
      for (var i = (p - 1) * 100; i < n && i < p * 100; i++) <String, dynamic>{'id': 1 + i},
    ];
    map[gh(path, p)] = (body: wrapped ? {'total_count': total ?? n, 'workflow_runs': rows} : rows, link: ghLink(path, p, pagesCount));
  }
  return pages(map);
}

const head = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const old = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
const repo = 'xalid9111/freightlink-test';
const wf = 382971589; // AutoFix CI's workflow id
const ciPath = '.github/workflows/autofix-ci.yml';

Map<String, dynamic> pr({String author = 'xalid9111', List<String> labels = const []}) => {
      'number': 300,
      'head': {'sha': head},
      'base': {'repo': {'full_name': repo}},
      'user': {'login': author},
      'labels': [for (final l in labels) {'name': l}],
    };

Map<String, dynamic> run(String name, String app, {String status = 'completed', String? conclusion = 'success', int? suite}) => {
      'name': name,
      'app': {'slug': app},
      'status': status,
      'conclusion': conclusion,
      if (suite != null) 'check_suite': {'id': suite},
    };

/// A GitHub Actions workflow run (actions/runs API shape).
Map<String, dynamic> wfRun({
  int workflowId = wf,
  String path = ciPath,
  String sha = head,
  String event = 'pull_request',
  int number = 10,
  int attempt = 1,
  String status = 'completed',
  String? conclusion = 'success',
  int suite = 900,
  String repository = repo,
  String headRepository = repo,
  int? id,
}) =>
    {
      'id': id ?? number * 100 + attempt,
      'workflow_id': workflowId,
      'path': path,
      'head_sha': sha,
      'event': event,
      'run_number': number,
      'run_attempt': attempt,
      'status': status,
      'conclusion': conclusion,
      'check_suite_id': suite,
      'repository': {'full_name': repository},
      'head_repository': {'full_name': headRepository},
    };

/// The job "check" of AutoFix CI in check suite [suite].
Map<String, dynamic> job(int suite, {String? conclusion = 'success', String status = 'completed'}) =>
    run('check', 'github-actions', suite: suite, conclusion: conclusion, status: status);

GateItem ci({
  List<Map<String, dynamic>> runs = const [],
  List<Map<String, dynamic>> jobs = const [],
  int? workflowId = wf,
  List<String>? files = const ['lib/x.dart'],
}) =>
    evaluateCi(head: head, repo: repo, ciWorkflowId: workflowId, ciRuns: runs, headCheckRuns: jobs, prFiles: files);

Map<String, dynamic> review(String login, String state, String sha) =>
    {'user': {'login': login}, 'state': state, 'commit_id': sha};

Map<String, dynamic> comment(String kind, String sha, String result) => {
      'user': {'login': 'xalid9111'},
      'body': '<!-- tirlink:$kind v1 -->\n### REPORT\n- Head SHA: `$sha`\n- Result: $result\n',
    };

GateReport eval({
  Map<String, dynamic>? p,
  List<Map<String, dynamic>> runs = const [],
  List<Map<String, dynamic>> olderTest = const [],
  List<Map<String, dynamic>> reviews = const [],
  List<Map<String, dynamic>> comments = const [],
  List<Map<String, dynamic>> ciRuns = const [],
  GateConfig config = const GateConfig(),
  DateTime? now,
}) =>
    evaluate(
      pr: p ?? pr(),
      headCheckRuns: runs,
      olderTestRuns: olderTest,
      reviews: reviews,
      comments: comments,
      ciWorkflowId: wf,
      ciRuns: ciRuns,
      prFiles: const ['lib/x.dart'],
      config: config,
      now: now,
    );

void main() {
  test('nothing yet = PENDING everywhere, owner UNVERIFIED (shared account), never ready', () {
    final r = eval();
    expect(r.item('ci').verdict, Verdict.pending);
    expect(r.item('test').verdict, Verdict.pending);
    expect(r.item('audit').verdict, Verdict.pending);
    expect(r.item('owner').verdict, Verdict.unverified);
    expect(r.ready, isFalse);
    expect(r.markdown.contains('`$head`'), isTrue);
  });

  group('CI: only the AutoFix CI workflow, bound run → job → SHA → repo (audit PR #273)', () {
    test('green AutoFix CI runs with their own "check" jobs = PASS', () {
      final r = ci(
        runs: [wfRun(event: 'push', suite: 1), wfRun(event: 'pull_request', suite: 2)],
        jobs: [job(1), job(2)],
      );
      expect(r.verdict, Verdict.pass);
      expect(eval(ciRuns: [wfRun(suite: 3)], runs: [job(3)]).item('ci').verdict, Verdict.pass);
    });

    test('a job named "check" from ANOTHER workflow is never PASS', () {
      // Only the look-alike job exists — no AutoFix CI run.
      expect(ci(jobs: [job(7)]).verdict, Verdict.unverified);
      // Another workflow file, or another workflow id, with a green run.
      expect(ci(runs: [wfRun(path: '.github/workflows/fake.yml', suite: 7)], jobs: [job(7)]).verdict, Verdict.unverified);
      expect(ci(runs: [wfRun(workflowId: 111, suite: 7)], jobs: [job(7)]).verdict, Verdict.unverified);
      // Same name, other app: ignored (nothing from AutoFix CI yet).
      expect(ci(jobs: [run('check', 'some-other-app')]).verdict, Verdict.pending);
    });

    test('the green run must own a green "check" job in the same check suite', () {
      expect(ci(runs: [wfRun(suite: 1)], jobs: [job(2)]).verdict, Verdict.unverified, reason: 'job from another suite');
      expect(ci(runs: [wfRun(suite: 1)]).verdict, Verdict.unverified, reason: 'no job at all');
    });

    test('older commit, unknown workflow id, fork and a PR that edits the CI file are not PASS', () {
      // A run of an older commit: its job is not among the head SHA's checks.
      expect(ci(runs: [wfRun(sha: old, suite: 1)]).verdict, Verdict.pending, reason: 'run of an older commit');
      expect(ci(runs: [wfRun(suite: 1)], jobs: [job(1)], workflowId: null).verdict, Verdict.unverified);
      expect(ci(runs: [wfRun(suite: 1, headRepository: 'someone/fork')], jobs: [job(1)]).verdict, Verdict.unverified);
      expect(ci(runs: [wfRun(suite: 1, repository: 'someone/other')]).verdict, Verdict.pending,
          reason: 'a run of another repository is ignored');
      expect(ci(runs: [wfRun(suite: 1, repository: 'someone/other')], jobs: [job(1)]).verdict, Verdict.unverified,
          reason: '…and its job "check" on this SHA is only a look-alike');
      expect(ci(runs: [wfRun(suite: 1)], jobs: [job(1)], files: const [ciPath]).verdict, Verdict.unverified);
      expect(ci(runs: [wfRun(suite: 1)], jobs: [job(1)], files: null).verdict, Verdict.unverified, reason: 'file list incomplete');
    });

    test('failures, running and re-runs', () {
      // One event red = FAIL even if the other is green.
      expect(ci(runs: [wfRun(event: 'push', suite: 1), wfRun(event: 'pull_request', conclusion: 'failure', suite: 2)], jobs: [job(1)])
          .verdict, Verdict.fail);
      expect(ci(runs: [wfRun(status: 'in_progress', conclusion: null, suite: 1)], jobs: [job(1, status: 'in_progress', conclusion: null)])
          .verdict, Verdict.pending);
      // A newer run of the same event replaces an older red one.
      expect(ci(runs: [wfRun(number: 10, conclusion: 'failure', suite: 1), wfRun(number: 11, suite: 2)], jobs: [job(2)]).verdict,
          Verdict.pass);
      // A re-run (same run number, higher attempt) replaces its red attempt.
      expect(ci(runs: [wfRun(attempt: 1, conclusion: 'failure', suite: 1), wfRun(attempt: 2, suite: 2)], jobs: [job(2)]).verdict,
          Verdict.pass);
      // …but a newer red run beats an older green one.
      expect(ci(runs: [wfRun(number: 10, suite: 1), wfRun(number: 11, conclusion: 'failure', suite: 2)], jobs: [job(1)]).verdict,
          Verdict.fail);
      // Cancelled / skipped are not green.
      expect(ci(runs: [wfRun(conclusion: 'cancelled', suite: 1)], jobs: [job(1)]).verdict, Verdict.fail);
      expect(ci(runs: [wfRun(conclusion: 'skipped', suite: 1)], jobs: [job(1)]).verdict, Verdict.unverified);
    });
  });

  test('Codex test: PASS only from the tirlink-codex app on the head SHA', () {
    expect(eval(runs: [run('tirlink/test', 'tirlink-codex')]).item('test').verdict, Verdict.pass);
    expect(eval(runs: [run('tirlink/test', 'tirlink-codex', conclusion: 'failure')]).item('test').verdict, Verdict.fail);
    expect(eval(runs: [run('tirlink/test', 'github-actions')]).item('test').verdict, Verdict.unverified,
        reason: 'a check with the right name from the wrong identity');
  });

  test('a comment is never PASS; a FAIL claim is respected; an older SHA is STALE', () {
    expect(eval(comments: [comment('test-report', head, 'PASS')]).item('test').verdict, Verdict.unverified);
    expect(eval(comments: [comment('test-report', head, 'FAIL')]).item('test').verdict, Verdict.fail);
    // Found by the fuzz test: a FAIL claim on the head SHA wins over a green
    // trusted check too (unverified evidence only makes the result worse).
    expect(eval(runs: [run('tirlink/test', 'tirlink-codex')], comments: [comment('test-report', head, 'FAIL')]).item('test').verdict,
        Verdict.fail);
    expect(eval(comments: [comment('test-report', old, 'PASS')]).item('test').verdict, Verdict.stale);
    expect(eval(olderTest: [run('tirlink/test', 'tirlink-codex')]).item('test').verdict, Verdict.stale,
        reason: 'a new commit voids the old test');
  });

  test('audit: a Copilot review alone is not PASS; old review STALE; changes requested FAIL', () {
    final onHead = review('copilot-pull-request-reviewer[bot]', 'COMMENTED', head);
    expect(eval(reviews: [onHead]).item('audit').verdict, Verdict.unverified);
    expect(eval(reviews: [review('copilot-pull-request-reviewer[bot]', 'COMMENTED', old)]).item('audit').verdict, Verdict.stale);
    expect(eval(reviews: [review('Copilot', 'CHANGES_REQUESTED', head)]).item('audit').verdict, Verdict.fail);
    expect(eval(comments: [comment('audit-report', head, 'PASS')]).item('audit').verdict, Verdict.unverified);
    expect(eval(comments: [comment('audit-report', head, 'FAIL')]).item('audit').verdict, Verdict.fail);
  });

  test('owner approval: UNVERIFIED while identities are shared, even with an Approve', () {
    final r = eval(reviews: [review('xalid9111', 'APPROVED', head)]);
    expect(r.item('owner').verdict, Verdict.unverified);
    expect(r.item('owner').detail.contains('4B'), isTrue);
  });

  test('owner approval after stage 4B: only xalid9111 on the head SHA; new commit voids it', () {
    const sep = GateConfig(identitiesSeparated: true);
    final botPr = pr(author: 'tirlink-claude[bot]');
    expect(eval(p: botPr, config: sep, reviews: [review('xalid9111', 'APPROVED', head)]).item('owner').verdict, Verdict.pass);
    expect(eval(p: botPr, config: sep, reviews: [review('xalid9111', 'APPROVED', old)]).item('owner').verdict, Verdict.stale);
    expect(eval(p: botPr, config: sep, reviews: [review('tirlink-claude[bot]', 'APPROVED', head)]).item('owner').verdict,
        Verdict.pending, reason: 'an agent cannot approve for the owner');
    expect(eval(config: sep, reviews: [review('xalid9111', 'APPROVED', head)]).item('owner').verdict, Verdict.unverified,
        reason: 'the owner cannot approve a PR opened with his own account');
  });

  test('ready only when all four PASS and not blocked; fix rounds are counted', () {
    const sep = GateConfig(identitiesSeparated: true);
    final runs = [run('check', 'github-actions'), run('tirlink/test', 'tirlink-codex')];
    final reviews = [review('xalid9111', 'APPROVED', head), review('Copilot', 'COMMENTED', head)];
    final r = eval(p: pr(author: 'tirlink-claude[bot]'), config: sep, runs: runs, reviews: reviews);
    expect(r.ready, isFalse, reason: 'audit has no trusted verdict yet');
    final blocked = eval(p: pr(labels: ['status:blocked']));
    expect(blocked.blocked, isTrue);
    expect(blocked.title.contains('status:blocked'), isTrue);
    final rounds = eval(olderTest: [run('tirlink/test', 'tirlink-codex', conclusion: 'failure')]);
    expect(rounds.notes.any((n) => n.contains('1 of 3')), isTrue);
  });

  group('pagination (Copilot audit, MEDIUM: only the first 100 results were read)', () {
    final p1 = gh('runs', 1);
    final p2 = gh('runs', 2);

    test('Link header: rel="next" is followed; a malformed header is not "the end"', () {
      expect(nextLink(ghLink('runs', 1, 2)), p2);
      expect(nextLink('<https://api.github.com/x?page=1>; rel="prev"'), isNull);
      expect(nextLink(null), isNull);
      expect(parseLinks(null), isEmpty);
      expect(parseLinks('garbage'), isNull);
      expect(parseLinks('<${gh('runs', 2)}>; rel=next'), isNull, reason: 'rel without quotes');
      expect(parseLinks('<${gh('runs', 2)}>; rel="next", <${gh('runs', 3)}>; rel="next"'), isNull, reason: 'two different next');
    });

    test('150 workflow runs on two pages are all read; the newest red run on page 2 makes CI FAIL', () async {
      // Page 1: 100 old green runs; page 2: 49 more + the newest, red.
      final older = [for (var i = 1; i <= 149; i++) wfRun(number: i, suite: i)];
      final newestRed = wfRun(number: 150, conclusion: 'failure', suite: 150);
      final fetch = pages({
        p1: (body: {'total_count': 150, 'workflow_runs': older.sublist(0, 100)}, link: ghLink('runs', 1, 2)),
        p2: (body: {'total_count': 150, 'workflow_runs': [...older.sublist(100), newestRed]}, link: ghLink('runs', 2, 2)),
      });
      final all = await readEveryPage(fetch, p1, idOf: numericId, key: 'workflow_runs');
      expect(all.complete, isTrue, reason: all.reason);
      expect(all.items.length, 150);
      expect(ci(runs: all.items, jobs: [job(149)]).verdict, Verdict.fail);
      // What the old single-page read saw: only green runs → it would have said PASS.
      expect(ci(runs: older.sublist(0, 100), jobs: [job(100)]).verdict, Verdict.pass);
    });

    test('a short read (total_count larger), a self-loop or a wrong shape is incomplete', () async {
      final short = await readEveryPage(
          pages({p1: (body: {'total_count': 150, 'workflow_runs': [wfRun()]}, link: null)}), p1,
          idOf: numericId, key: 'workflow_runs');
      expect(short.complete, isFalse);
      // A next link back to itself (also with valid ids) is not more data.
      final self = '<$p1>; rel="next", <${gh('runs', 2)}>; rel="last"';
      final endless = await readEveryPage(pages({p1: (body: [for (var i = 1; i <= 100; i++) <String, dynamic>{'id': i}], link: self)}),
          p1, idOf: numericId, pageLimit: 3);
      expect(endless.complete, isFalse);
      final wrong = await readEveryPage(pages({p1: (body: {'message': 'x'}, link: null)}), p1, idOf: numericId);
      expect(wrong.complete, isFalse);
    });

    test('an API error is thrown (that PR gets no report), never turned into data', () async {
      expect(readEveryPage(pages({}, fail: {p1}), p1, idOf: numericId), throwsException);
    });

    test('a PASS on an incomplete evidence list becomes UNVERIFIED; FAIL / PENDING stay', () {
      GateReport withGaps(Set<String> gaps, {List<Map<String, dynamic>> ciRuns = const [], List<Map<String, dynamic>> runs = const []}) =>
          evaluate(
            pr: pr(),
            headCheckRuns: runs,
            olderTestRuns: const [],
            reviews: const [],
            comments: const [],
            ciWorkflowId: wf,
            ciRuns: ciRuns,
            prFiles: const ['lib/x.dart'],
            incomplete: gaps,
          );
      final green = [wfRun(suite: 1)];
      final jobs = [job(1), run('tirlink/test', 'tirlink-codex')];
      expect(withGaps({}, ciRuns: green, runs: jobs).item('ci').verdict, Verdict.pass);
      expect(withGaps({'ciRuns'}, ciRuns: green, runs: jobs).item('ci').verdict, Verdict.unverified);
      expect(withGaps({'checkRuns'}, ciRuns: green, runs: jobs).item('ci').verdict, Verdict.unverified);
      expect(withGaps({}, ciRuns: green, runs: jobs).item('test').verdict, Verdict.pass);
      expect(withGaps({'comments'}, ciRuns: green, runs: jobs).item('test').verdict, Verdict.unverified,
          reason: 'a FAIL report may be on the unread page');
      expect(withGaps({'ciRuns'}, ciRuns: [wfRun(conclusion: 'failure', suite: 1)], runs: jobs).item('ci').verdict, Verdict.fail);
      expect(withGaps({'ciRuns'}).item('ci').verdict, Verdict.pending);
      expect(withGaps({'commits'}).notes.any((n) => n.contains('Older commits')), isTrue);
      expect(withGaps({'files'}, ciRuns: green, runs: jobs).item('ci').verdict, Verdict.unverified);
    });
  });

  group('pagination hardening (Codex tests of PR #274)', () {
    String url(int page) => gh('list', page);

    Future<PagedList> read(PageFetch f, {bool wrapped = true, int? expected}) =>
        readEveryPage(f, url(1), idOf: numericId, key: wrapped ? 'workflow_runs' : null, expectedCount: expected);

    test('100, 101, 200, 201 and 2000 records are complete; 2001 (more than 20 pages) is not', () async {
      for (final n in [100, 101, 200, 201, 2000]) {
        final w = await read(book(n));
        expect(w.complete, isTrue, reason: 'wrapped $n: ${w.reason}');
        expect(w.items.length, n);
        final a = await read(book(n, wrapped: false), wrapped: false, expected: n);
        expect(a.complete, isTrue, reason: 'array $n: ${a.reason}');
      }
      final tooMany = await read(book(2001));
      expect(tooMany.complete, isFalse);
      expect(tooMany.reason, contains('more than 20 pages'));
      expect((await read(book(2001, wrapped: false), wrapped: false, expected: 2001)).complete, isFalse);
    });

    test('the same 100 records twice with total_count 200 is NOT complete (duplicates)', () async {
      final rows = [for (var i = 1; i <= 100; i++) <String, dynamic>{'id': i}];
      final f = pages({
        url(1): (body: {'total_count': 200, 'workflow_runs': rows}, link: ghLink('list', 1, 2)),
        url(2): (body: {'total_count': 200, 'workflow_runs': rows}, link: ghLink('list', 2, 2)),
      });
      final r = await read(f);
      expect(r.complete, isFalse);
      expect(r.reason, contains('duplicate'));
    });

    test('a wrapped answer without total_count, or with a total_count that changes, is not complete', () async {
      final noTotal = pages({url(1): (body: {'workflow_runs': [<String, dynamic>{'id': 1}]}, link: null)});
      expect((await read(noTotal)).complete, isFalse);
      final r100 = [for (var i = 1; i <= 100; i++) <String, dynamic>{'id': i}];
      final secondPageWithout = pages({
        url(1): (body: {'total_count': 101, 'workflow_runs': r100}, link: ghLink('list', 1, 2)),
        url(2): (body: {'workflow_runs': [<String, dynamic>{'id': 101}]}, link: ghLink('list', 2, 2)),
      });
      expect((await read(secondPageWithout)).complete, isFalse);
      final changing = pages({
        url(1): (body: {'total_count': 101, 'workflow_runs': r100}, link: ghLink('list', 1, 2)),
        url(2): (body: {'total_count': 102, 'workflow_runs': [<String, dynamic>{'id': 101}]}, link: ghLink('list', 2, 2)),
      });
      final c = await read(changing);
      expect(c.complete, isFalse);
      expect(c.reason, contains('changed'));
      // More unique records than total_count is not trusted either.
      expect((await read(book(5, total: 4))).complete, isFalse);
    });

    test('missing, invalid and repeated ids; malformed records', () async {
      Future<PagedList> one(List<Object?> rows, RecordId idOf) =>
          readEveryPage(pages({url(1): (body: rows, link: null)}), url(1), idOf: idOf);
      expect((await one([<String, dynamic>{'name': 'x'}], numericId)).complete, isFalse, reason: 'no id');
      expect((await one([<String, dynamic>{'id': '7'}], numericId)).complete, isFalse, reason: 'id not a number');
      expect((await one([<String, dynamic>{'id': 0}], numericId)).complete, isFalse, reason: 'id not positive');
      expect((await one([<String, dynamic>{'id': 1}, <String, dynamic>{'id': 1}], numericId)).complete, isFalse,
          reason: 'repeated id on one page');
      expect((await one(['not an object'], numericId)).complete, isFalse, reason: 'malformed record');
      expect((await one([<String, dynamic>{'sha': 'abc'}], commitSha)).complete, isFalse, reason: 'bad SHA');
      expect((await one([<String, dynamic>{'sha': head}], commitSha)).complete, isTrue);
      expect((await one([<String, dynamic>{'filename': ' '}], filePath)).complete, isFalse, reason: 'empty path');
      expect((await one([<String, dynamic>{'filename': 'a.dart'}, <String, dynamic>{'filename': 'a.dart'}], filePath)).complete,
          isFalse, reason: 'same file twice');
    });

    test('a repeated next URL (loop) is not complete', () async {
      final r100 = [for (var i = 1; i <= 100; i++) <String, dynamic>{'id': i}];
      final loop = pages({
        url(1): (body: r100, link: ghLink('list', 1, 3)),
        url(2): (body: [for (var i = 101; i <= 200; i++) <String, dynamic>{'id': i}], link: '<${url(1)}>; rel="next", <${url(3)}>; rel="last"'),
      });
      expect((await read(loop, wrapped: false)).complete, isFalse);
    });

    test('Link header: malformed, contradictory or pointing elsewhere is never "the last page"', () async {
      final r100 = [for (var i = 1; i <= 100; i++) <String, dynamic>{'id': i}];
      final r2 = [for (var i = 101; i <= 150; i++) <String, dynamic>{'id': i}];
      Future<PagedList> two(String? link1, String? link2) => read(
          pages({
            url(1): (body: r100, link: link1),
            url(2): (body: r2, link: link2),
          }),
          wrapped: false);
      // The normal GitHub shape passes.
      expect((await two(ghLink('list', 1, 2), ghLink('list', 2, 2))).complete, isTrue);
      // Malformed header on page 1 — before: read as "no next page" = the end.
      expect((await two('<${url(2)}>; rel=next', null)).complete, isFalse);
      expect((await two('nonsense', null)).complete, isFalse);
      // next without last; last before next; announced more pages; next skips a page.
      expect((await two('<${url(2)}>; rel="next"', ghLink('list', 2, 2))).complete, isFalse);
      expect((await two('<${url(2)}>; rel="next", <${url(1)}>; rel="last"', ghLink('list', 2, 2))).complete, isFalse);
      expect((await two(ghLink('list', 1, 3), ghLink('list', 2, 2))).complete, isFalse, reason: 'announced 3 pages, ended on 2');
      expect((await two('<${url(3)}>; rel="next", <${url(3)}>; rel="last"', null)).complete, isFalse);
      // Points to another host / endpoint.
      expect((await two('<https://evil.example/list?per_page=100&page=2>; rel="next", <${url(2)}>; rel="last"', null)).complete,
          isFalse);
      expect((await two('<${gh('other', 2)}>; rel="next", <${gh('other', 2)}>; rel="last"', null)).complete, isFalse);
      // A later page without any Link header; page 1 not full while page 2 follows.
      expect((await two(ghLink('list', 1, 2), null)).complete, isFalse);
      final notFull = await read(pages({
        url(1): (body: r100.sublist(0, 99), link: ghLink('list', 1, 2)),
        url(2): (body: r2, link: ghLink('list', 2, 2)),
      }), wrapped: false);
      expect(notFull.complete, isFalse);
    });

    test('a full single page without any Link header: only trusted with a known count', () async {
      final full = pages({url(1): (body: [for (var i = 1; i <= 100; i++) <String, dynamic>{'id': i}], link: null)});
      expect((await read(full, wrapped: false)).complete, isFalse, reason: 'cannot tell it from a cut-off answer');
      expect((await read(full, wrapped: false, expected: 100)).complete, isTrue);
      expect((await read(book(99, wrapped: false), wrapped: false)).complete, isTrue, reason: 'a short last page is a real end');
    });

    test('normal GitHub array answers: complete with every page; checked against the known count when given', () async {
      expect((await read(book(150, wrapped: false), wrapped: false)).complete, isTrue);
      expect((await read(book(150, wrapped: false), wrapped: false, expected: 150)).complete, isTrue);
      expect((await read(book(150, wrapped: false), wrapped: false, expected: 151)).complete, isFalse,
          reason: 'e.g. the commits list stops at 250 while the PR has more');
      expect((await read(book(0, wrapped: false), wrapped: false, expected: 0)).complete, isTrue);
    });

    test('HTTP 403, 429 and 502 are errors, never data', () async {
      for (final status in [403, 429, 502]) {
        Future<({Object? body, String? link})> failing(String _) async => throw GitHubHttpError(status, 'x');
        await expectLater(readEveryPage(failing, url(1), idOf: numericId), throwsA(isA<GitHubHttpError>()));
      }
    });

    test('fail closed: an unreadable PR gets an all-UNVERIFIED report that replaces an older green one', () {
      final r = unreadableReport(274, head.toUpperCase(), 'HTTP 429', now: DateTime.utc(2026, 11, 29, 12));
      expect(r.headSha, head);
      expect(r.items.every((i) => i.verdict == Verdict.unverified), isTrue);
      expect(r.ready, isFalse);
      expect(r.markdown, contains('HTTP 429'));
    });

    test('no false PASS on incomplete data, end to end', () async {
      // Duplicated page → incomplete → the green CI built on it is UNVERIFIED.
      final rows = [for (var i = 1; i <= 100; i++) wfRun(number: i, suite: 1)];
      final f = pages({
        url(1): (body: {'total_count': 200, 'workflow_runs': rows}, link: ghLink('list', 1, 2)),
        url(2): (body: {'total_count': 200, 'workflow_runs': rows}, link: ghLink('list', 2, 2)),
      });
      final list = await read(f);
      expect(list.complete, isFalse);
      final report = evaluate(
        pr: pr(),
        headCheckRuns: [job(1)],
        olderTestRuns: const [],
        reviews: const [],
        comments: const [],
        ciWorkflowId: wf,
        ciRuns: list.items,
        prFiles: const ['lib/x.dart'],
        incomplete: {if (!list.complete) 'ciRuns'},
      );
      expect(report.item('ci').verdict, Verdict.unverified);
    });
  });

  group('freshness (owner, 29.11.2026: 90 minutes)', () {
    test('every report carries generated_at, head SHA and valid_until = +90 min', () {
      final t = DateTime.utc(2026, 11, 29, 12, 0);
      final r = eval(now: t);
      expect(r.generatedAt, t);
      expect(r.validUntil, DateTime.utc(2026, 11, 29, 13, 30));
      expect(r.markdown, contains('generated_at | 2026-11-29T12:00:00Z'));
      expect(r.markdown, contains('valid_until | 2026-11-29T13:30:00Z'));
      expect(r.markdown, contains('`$head`'));
      expect(r.title, contains('valid until 13:30 UTC'));
      expect(r.isCurrentAt(DateTime.utc(2026, 11, 29, 13, 30)), isTrue);
      expect(r.isCurrentAt(DateTime.utc(2026, 11, 29, 13, 31)), isFalse, reason: 'an expired report is history, not proof');
      expect(const GateReport(1, head, [], []).isCurrentAt(t), isFalse, reason: 'no time = never current');
      expect(unreadableReport(1, head, 'x', now: t).validUntil, DateTime.utc(2026, 11, 29, 13, 30));
    });
  });

  group('deterministic fuzz: corrupted API answers never read as complete', () {
    // Every mutation below breaks the evidence in a way the reader must
    // notice; the clean variant must always be complete with exact records.
    const mutations = [
      'duplicate', 'drop-total', 'change-total', 'drop-record', 'cut-link', 'bad-link', 'loop', 'elsewhere',
      'non-object', 'no-id', 'skip-page', 'last-moves', 'overfull', 'missing-later-link',
    ];
    const badLinks = ['<x>', 'rel="next"', '; ;', '<>; rel="last"'];

    test('2000 seeded cases: clean = complete and exact; mutated = incomplete', () async {
      final rnd = Random(20261129);
      var mutated = 0;
      for (var round = 0; round < 2000; round++) {
        final n = 101 + rnd.nextInt(450); // at least two pages
        final wrapped = rnd.nextBool();
        final knownCount = !wrapped && rnd.nextBool();
        final pagesCount = (n + 99) ~/ 100;
        final rows = [for (var i = 1; i <= n; i++) <String, dynamic>{'id': i}];
        final pageList = [for (var p = 0; p < pagesCount; p++) List<Object?>.of(rows.sublist(p * 100, min(n, (p + 1) * 100)))];
        final totals = List<Object?>.filled(pagesCount, n);
        final links = <String?>[for (var p = 1; p <= pagesCount; p++) ghLink('fz', p, pagesCount)];
        String? mutation = round % 3 == 0 ? null : mutations[rnd.nextInt(mutations.length)];
        final p = rnd.nextInt(pagesCount); // the page to break (0-based)
        switch (mutation) {
          case 'duplicate':
            pageList[p][0] = pageList[(p + 1) % pagesCount].last;
          case 'drop-total':
            if (wrapped) {
              totals[p] = null;
            } else {
              mutation = null;
            }
          case 'change-total':
            if (wrapped) {
              totals[p] = n + 1 + rnd.nextInt(5);
            } else {
              mutation = null;
            }
          case 'drop-record':
            // A shorter LAST page of a plain array with no known count is a
            // normal answer — only corrupting elsewhere is detectable.
            if (p < pagesCount - 1 || wrapped || knownCount) {
              pageList[p].removeAt(rnd.nextInt(pageList[p].length));
            } else {
              mutation = null;
            }
          case 'cut-link':
            if (p < pagesCount - 1) {
              links[p] = null; // stops early: looks like the last page
            } else {
              mutation = null;
            }
          case 'bad-link':
            links[p] = badLinks[rnd.nextInt(badLinks.length)];
          case 'loop':
            if (p > 0) {
              links[p] = '<${gh('fz', 1)}>; rel="next", <${gh('fz', pagesCount)}>; rel="last"';
            } else {
              mutation = null;
            }
          case 'elsewhere':
            if (p < pagesCount - 1) {
              links[p] = '<https://example.com/fz?per_page=100&page=${p + 2}>; rel="next", <${gh('fz', pagesCount)}>; rel="last"';
            } else {
              mutation = null;
            }
          case 'non-object':
            pageList[p][rnd.nextInt(pageList[p].length)] = 'x';
          case 'no-id':
            pageList[p][rnd.nextInt(pageList[p].length)] = <String, dynamic>{'id': rnd.nextBool() ? null : -1};
          case 'skip-page':
            if (p < pagesCount - 2) {
              links[p] = '<${gh('fz', p + 3)}>; rel="next", <${gh('fz', pagesCount)}>; rel="last"';
            } else {
              mutation = null;
            }
          case 'last-moves':
            if (p < pagesCount - 1) {
              links[p] = '<${gh('fz', p + 2)}>; rel="next", <${gh('fz', pagesCount + 1)}>; rel="last"';
            } else {
              mutation = null;
            }
          case 'overfull':
            // More than per_page, or a count that no longer matches.
            if (pageList[p].length == 100 || wrapped || knownCount) {
              pageList[p].add(<String, dynamic>{'id': 100000 + p});
            } else {
              mutation = null;
            }
          case 'missing-later-link':
            if (p > 0) {
              links[p] = null;
            } else {
              mutation = null;
            }
        }
        final byUrl = <String, ({Object? body, String? link})>{
          for (var i = 0; i < pagesCount; i++)
            gh('fz', i + 1): (
              body: wrapped ? {if (totals[i] != null) 'total_count': totals[i], 'workflow_runs': pageList[i]} : pageList[i],
              link: links[i],
            ),
        };
        final r = await readEveryPage(pages(byUrl), gh('fz', 1),
            idOf: numericId, key: wrapped ? 'workflow_runs' : null, expectedCount: knownCount ? n : null);
        if (mutation == null) {
          expect(r.complete, isTrue, reason: 'clean round $round: ${r.reason}');
          expect(r.items.length, n);
        } else {
          mutated++;
          expect(r.complete, isFalse, reason: 'round $round, $mutation on page ${p + 1}/$pagesCount (wrapped: $wrapped)');
        }
      }
      expect(mutated, greaterThan(1000));
    });

    test('2000 seeded evidence sets: a PASS never rests on an incomplete list or a wrong identity', () {
      final rnd = Random(4242);
      T pick<T>(List<T> l) => l[rnd.nextInt(l.length)];
      for (var round = 0; round < 2000; round++) {
        final runs = [
          for (var i = 0, k = rnd.nextInt(4); i < k; i++)
            wfRun(
              workflowId: pick([wf, wf, 111]),
              path: pick([ciPath, ciPath, '.github/workflows/fake.yml']),
              sha: pick([head, head, old]),
              event: pick(['push', 'pull_request']),
              number: rnd.nextInt(5),
              conclusion: pick(<String?>['success', 'success', 'failure', 'cancelled', null]),
              status: pick(['completed', 'completed', 'in_progress']),
              suite: rnd.nextInt(4),
              headRepository: pick([repo, repo, 'x/fork']),
            ),
        ];
        final checks = [
          for (var i = 0, k = rnd.nextInt(4); i < k; i++)
            pick([
              job(rnd.nextInt(4)),
              job(rnd.nextInt(4), conclusion: 'failure'),
              run('tirlink/test', pick(['tirlink-codex', 'github-actions']), conclusion: pick(['success', 'failure'])),
              run('check', 'other-app'),
            ]),
        ];
        final reviews = [
          for (var i = 0, k = rnd.nextInt(3); i < k; i++)
            review(pick(['xalid9111', 'Copilot', 'tirlink-claude[bot]']), pick(['APPROVED', 'COMMENTED', 'CHANGES_REQUESTED']),
                pick([head, old])),
        ];
        final comments = [
          for (var i = 0, k = rnd.nextInt(3); i < k; i++)
            comment(pick(['test-report', 'audit-report']), pick([head, old]), pick(['PASS', 'FAIL'])),
        ];
        final gaps = {
          for (final s in ['ciRuns', 'checkRuns', 'reviews', 'comments', 'files', 'commits'])
            if (rnd.nextInt(4) == 0) s,
        };
        final config = GateConfig(identitiesSeparated: rnd.nextBool());
        final r = evaluate(
          pr: pr(author: pick(['xalid9111', 'tirlink-claude[bot]'])),
          headCheckRuns: checks,
          olderTestRuns: const [],
          reviews: reviews,
          comments: comments,
          ciWorkflowId: pick(<int?>[wf, wf, null]),
          ciRuns: runs,
          prFiles: pick(<List<String>?>[const ['lib/x.dart'], const ['lib/x.dart'], const [ciPath], null]),
          incomplete: gaps,
          config: config,
        );
        for (final item in r.items.where((i) => i.verdict == Verdict.pass)) {
          expect(proofSources[item.key]!.intersection(gaps), isEmpty, reason: 'round $round: ${item.key} PASS on incomplete data');
        }
        if (r.item('ci').verdict == Verdict.pass) {
          expect(runs.any((x) => x['workflow_id'] == wf && x['path'] == ciPath && x['head_sha'] == head && x['conclusion'] == 'success'),
              isTrue, reason: 'round $round: CI PASS without a green AutoFix CI run');
        }
        if (r.item('test').verdict == Verdict.pass) {
          expect(checks.any((c) => c['name'] == 'tirlink/test' && (c['app'] as Map)['slug'] == 'tirlink-codex'), isTrue);
          expect(
              comments.any((c) {
                final b = c['body'] as String;
                return b.contains('test-report') && b.contains(head) && b.contains('Result: FAIL');
              }),
              isFalse,
              reason: 'round $round: a FAIL claim was ignored');
        }
        expect(r.item('audit').verdict, isNot(Verdict.pass), reason: 'no trusted audit verdict exists yet');
        if (!config.identitiesSeparated) expect(r.item('owner').verdict, Verdict.unverified);
      }
    });
  });
}
