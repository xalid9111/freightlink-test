// Agent gate (stage 4A, report only): the rules of scripts/agent_gate/gate_logic.dart.
import 'package:flutter_test/flutter_test.dart';

import '../scripts/agent_gate/gate_logic.dart';

const head = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const old = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

Map<String, dynamic> pr({String author = 'xalid9111', List<String> labels = const []}) => {
      'number': 300,
      'head': {'sha': head},
      'user': {'login': author},
      'labels': [for (final l in labels) {'name': l}],
    };

Map<String, dynamic> run(String name, String app, {String status = 'completed', String? conclusion = 'success'}) =>
    {'name': name, 'app': {'slug': app}, 'status': status, 'conclusion': conclusion};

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
  GateConfig config = const GateConfig(),
}) =>
    evaluate(pr: p ?? pr(), headCheckRuns: runs, olderTestRuns: olderTest, reviews: reviews, comments: comments, config: config);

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

  test('CI: only the AutoFix CI "check" from GitHub Actions on the head SHA', () {
    expect(eval(runs: [run('check', 'github-actions')]).item('ci').verdict, Verdict.pass);
    expect(eval(runs: [run('check', 'github-actions'), run('check', 'github-actions', conclusion: 'failure')]).item('ci').verdict,
        Verdict.fail);
    expect(eval(runs: [run('check', 'github-actions', status: 'in_progress', conclusion: null)]).item('ci').verdict, Verdict.pending);
    expect(eval(runs: [run('check', 'some-other-app')]).item('ci').verdict, Verdict.pending, reason: 'same name, other app');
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
}
