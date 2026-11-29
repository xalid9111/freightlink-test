// Agent gate (stage 4A, report only): the rules of scripts/agent_gate/gate_logic.dart.
import 'package:flutter_test/flutter_test.dart';

import '../scripts/agent_gate/gate_logic.dart';
import '../scripts/agent_gate/paging.dart';

/// Fake GitHub pages: url → (body, link header).
PageFetch pages(Map<String, ({Object? body, String? link})> byUrl, {Set<String> fail = const {}}) => (url) async {
      if (fail.contains(url)) throw Exception('HTTP 502');
      return byUrl[url] ?? (body: null, link: null);
    };

String linkNext(String url) => '<$url>; rel="next", <https://api.github.com/x?page=9>; rel="last"';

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
    const p1 = 'https://api.github.com/runs?page=1';
    const p2 = 'https://api.github.com/runs?page=2';

    test('Link header: rel="next" is followed, nothing else', () {
      expect(nextLink(linkNext(p2)), p2);
      expect(nextLink('<https://api.github.com/x?page=1>; rel="prev"'), isNull);
      expect(nextLink(null), isNull);
    });

    test('150 workflow runs on two pages are all read; the newest red run on page 2 makes CI FAIL', () async {
      // Page 1: 100 old green runs; page 2: 49 more + the newest, red.
      final older = [for (var i = 1; i <= 149; i++) wfRun(number: i, suite: i)];
      final newestRed = wfRun(number: 150, conclusion: 'failure', suite: 150);
      final fetch = pages({
        p1: (body: {'total_count': 150, 'workflow_runs': older.sublist(0, 100)}, link: linkNext(p2)),
        p2: (body: {'total_count': 150, 'workflow_runs': [...older.sublist(100), newestRed]}, link: null),
      });
      final all = await readEveryPage(fetch, p1, idOf: numericId, key: 'workflow_runs');
      expect(all.complete, isTrue);
      expect(all.items.length, 150);
      expect(ci(runs: all.items, jobs: [job(149)]).verdict, Verdict.fail);
      // What the old single-page read saw: only green runs → it would have said PASS.
      expect(ci(runs: older.sublist(0, 100), jobs: [job(100)]).verdict, Verdict.pass);
    });

    test('a short read (total_count larger), too many pages or a wrong shape is incomplete', () async {
      final short = await readEveryPage(
          pages({p1: (body: {'total_count': 150, 'workflow_runs': [wfRun()]}, link: null)}), p1,
          idOf: numericId, key: 'workflow_runs');
      expect(short.complete, isFalse);
      // A next link back to itself (also with valid ids) is a loop, not more data.
      final endless = await readEveryPage(
          pages({p1: (body: [<String, dynamic>{'id': 1}], link: linkNext(p1))}), p1, idOf: numericId, maxPages: 3);
      expect(endless.complete, isFalse);
      expect(endless.reason, contains('repeats'));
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

  group('pagination hardening (Codex test of PR #274: rows ≠ unique records)', () {
    String url(int page) => 'https://api.github.com/list?page=$page';

    /// [n] records with numeric ids, 100 per page; wrapped (total_count) or a plain array.
    PageFetch book(int n, {bool wrapped = true, int? total, int idStart = 1}) {
      final map = <String, ({Object? body, String? link})>{};
      final pagesCount = n == 0 ? 1 : (n + 99) ~/ 100;
      for (var p = 1; p <= pagesCount; p++) {
        final rows = [
          for (var i = (p - 1) * 100; i < n && i < p * 100; i++) <String, dynamic>{'id': idStart + i},
        ];
        map[url(p)] = (
          body: wrapped ? {'total_count': total ?? n, 'workflow_runs': rows} : rows,
          link: p < pagesCount ? linkNext(url(p + 1)) : null,
        );
      }
      return pages(map);
    }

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
        url(1): (body: {'total_count': 200, 'workflow_runs': rows}, link: linkNext(url(2))),
        url(2): (body: {'total_count': 200, 'workflow_runs': rows}, link: null),
      });
      final r = await read(f);
      expect(r.complete, isFalse);
      expect(r.reason, contains('duplicate'));
    });

    test('a wrapped answer without total_count, or with a total_count that changes, is not complete', () async {
      final noTotal = pages({url(1): (body: {'workflow_runs': [<String, dynamic>{'id': 1}]}, link: null)});
      expect((await read(noTotal)).complete, isFalse);
      final secondPageWithout = pages({
        url(1): (body: {'total_count': 2, 'workflow_runs': [<String, dynamic>{'id': 1}]}, link: linkNext(url(2))),
        url(2): (body: {'workflow_runs': [<String, dynamic>{'id': 2}]}, link: null),
      });
      expect((await read(secondPageWithout)).complete, isFalse);
      final changing = pages({
        url(1): (body: {'total_count': 2, 'workflow_runs': [<String, dynamic>{'id': 1}]}, link: linkNext(url(2))),
        url(2): (body: {'total_count': 3, 'workflow_runs': [<String, dynamic>{'id': 2}]}, link: null),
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
      final loop = pages({
        url(1): (body: [<String, dynamic>{'id': 1}], link: linkNext(url(2))),
        url(2): (body: [<String, dynamic>{'id': 2}], link: linkNext(url(1))),
      });
      final r = await read(loop, wrapped: false);
      expect(r.complete, isFalse);
      expect(r.reason, contains('repeats'));
    });

    test('normal GitHub array answers: complete with every page; checked against the known count when given', () async {
      expect((await read(book(150, wrapped: false), wrapped: false)).complete, isTrue);
      expect((await read(book(150, wrapped: false), wrapped: false, expected: 150)).complete, isTrue);
      expect((await read(book(150, wrapped: false), wrapped: false, expected: 151)).complete, isFalse,
          reason: 'e.g. the commits list stops at 250 while the PR has more');
    });

    test('HTTP 403, 429 and 502 are errors, never data', () async {
      for (final status in [403, 429, 502]) {
        Future<({Object? body, String? link})> failing(String _) async => throw GitHubHttpError(status, 'x');
        await expectLater(readEveryPage(failing, url(1), idOf: numericId), throwsA(isA<GitHubHttpError>()));
      }
    });

    test('fail closed: an unreadable PR gets an all-UNVERIFIED report that replaces an older green one', () {
      final r = unreadableReport(274, head.toUpperCase(), 'HTTP 429');
      expect(r.headSha, head);
      expect(r.items.every((i) => i.verdict == Verdict.unverified), isTrue);
      expect(r.ready, isFalse);
      expect(r.markdown, contains('HTTP 429'));
    });

    test('no false PASS on incomplete data, end to end', () async {
      // Duplicated page → incomplete → the green CI built on it is UNVERIFIED.
      final rows = [wfRun(suite: 1)];
      final f = pages({
        url(1): (body: {'total_count': 2, 'workflow_runs': rows}, link: linkNext(url(2))),
        url(2): (body: {'total_count': 2, 'workflow_runs': rows}, link: null),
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
}
