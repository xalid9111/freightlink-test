// Agent gate — pure evaluation (stage 4A, report only).
//
// Decides, for ONE pull request and its CURRENT head SHA, the state of the
// four proofs: CI, Codex test, Copilot / audit, owner approval. No network,
// no files: agent_gate.dart fetches the GitHub data and calls [evaluate];
// test/agent_gate_test.dart checks the rules.
//
// Rules (docs/agents/AGENT_GATE.md):
// * Only evidence on the head SHA counts; evidence on an older commit of
//   the PR is STALE (a new commit voids earlier test / audit / approval).
// * Only identities GitHub itself records count as proof (the app that
//   created a check run, the account that wrote a review). Text in a
//   comment is never PASS: at best UNVERIFIED.
// * Unverified evidence may only make the result worse, never better: a
//   comment claiming FAIL on the head SHA shows FAIL.
// * A Copilot review is not an audit PASS by itself (UNVERIFIED).
// * While all agents share the owner's GitHub account, an owner approval
//   cannot be told apart from an agent's: always UNVERIFIED.

enum Verdict { pass, fail, pending, unverified, stale }

extension VerdictText on Verdict {
  String get word => switch (this) {
        Verdict.pass => 'PASS',
        Verdict.fail => 'FAIL',
        Verdict.pending => 'PENDING',
        Verdict.unverified => 'UNVERIFIED',
        Verdict.stale => 'STALE',
      };

  String get icon => switch (this) {
        Verdict.pass => '✅',
        Verdict.fail => '❌',
        Verdict.pending => '⏳',
        Verdict.unverified => '⚠️',
        Verdict.stale => '♻️',
      };
}

class GateConfig {
  /// The project owner's GitHub login (the only human approver).
  final String ownerLogin;

  /// GitHub App slug that is allowed to write the Codex test check.
  final String codexAppSlug;

  /// Name of the Codex test check run.
  final String testCheckName;

  /// AutoFix CI job name and the app that runs it.
  final String ciCheckName;
  final String ciAppSlug;

  /// Logins of GitHub's Copilot code reviewer.
  final Set<String> copilotLogins;

  /// False until every agent has its own GitHub identity (stage 4B): then
  /// an owner approval cannot be verified.
  final bool identitiesSeparated;

  /// Fix rounds allowed before a task is stopped (documented for stage 4D).
  final int maxFixRounds;

  const GateConfig({
    this.ownerLogin = 'xalid9111',
    this.codexAppSlug = 'tirlink-codex',
    this.testCheckName = 'tirlink/test',
    this.ciCheckName = 'check',
    this.ciAppSlug = 'github-actions',
    this.copilotLogins = const {'copilot-pull-request-reviewer[bot]', 'Copilot'},
    this.identitiesSeparated = false,
    this.maxFixRounds = 3,
  });
}

class GateItem {
  final String key;
  final String title;
  final Verdict verdict;
  final String detail;
  const GateItem(this.key, this.title, this.verdict, this.detail);
}

class GateReport {
  final int prNumber;
  final String headSha;
  final List<GateItem> items;
  final List<String> notes;
  final bool blocked;
  const GateReport(this.prNumber, this.headSha, this.items, this.notes, {this.blocked = false});

  GateItem item(String key) => items.firstWhere((i) => i.key == key);

  /// Every proof PASS on the head SHA and nothing blocking.
  bool get ready => !blocked && items.every((i) => i.verdict == Verdict.pass);

  String get title {
    if (ready) return 'Hazırdır (report only) — all proofs PASS on ${short(headSha)}';
    final counts = <Verdict, int>{};
    for (final i in items) {
      counts[i.verdict] = (counts[i.verdict] ?? 0) + 1;
    }
    final parts = [
      for (final v in Verdict.values)
        if ((counts[v] ?? 0) > 0 && v != Verdict.pass) '${counts[v]} ${v.word}',
    ];
    if (blocked) parts.insert(0, 'status:blocked');
    return 'Hazır deyil (report only) — ${parts.join(', ')} on ${short(headSha)}';
  }

  String get markdown {
    final b = StringBuffer()
      ..writeln('### Agent gate — PR #$prNumber (report only)')
      ..writeln()
      ..writeln('Head SHA: `$headSha`')
      ..writeln()
      ..writeln('| Sübut / Proof | Nəticə | Təfsilat |')
      ..writeln('|---|---|---|');
    for (final i in items) {
      b.writeln('| ${i.title} | ${i.verdict.icon} ${i.verdict.word} | ${i.detail.replaceAll('|', '\\|')} |');
    }
    b
      ..writeln()
      ..writeln('**Ümumi:** ${ready ? 'bütün sübutlar PASS' : 'hazır deyil'}. '
          'Bu yoxlama yalnız hesabatdır: merge-i bloklamır, qərar layihə rəhbərinindir.');
    if (notes.isNotEmpty) {
      b.writeln();
      for (final n in notes) {
        b.writeln('- $n');
      }
    }
    b
      ..writeln()
      ..writeln('PASS = etibarlı kimlikdən, bu SHA üçün · PENDING = hələ yoxdur · '
          'UNVERIFIED = var, amma kimliyi və ya nəticəsi təsdiqlənə bilmir · '
          'STALE = köhnə commit üçündür, yeni commit onu etibarsız edib · FAIL = uğursuz.');
    return b.toString();
  }
}

String short(String sha) => sha.length > 7 ? sha.substring(0, 7) : sha;

const _failConclusions = {'failure', 'cancelled', 'timed_out', 'action_required', 'startup_failure', 'stale'};

String? _appSlug(Map<String, dynamic> run) => (run['app'] as Map?)?['slug'] as String?;

String? _login(Map<String, dynamic> obj) => (obj['user'] as Map?)?['login'] as String?;

/// Parses a `<!-- tirlink:<kind> v1 -->` report comment: (sha, result).
({String? sha, String? result})? parseReportComment(String body, String kind) {
  if (!body.contains('<!-- tirlink:$kind v1 -->')) return null;
  final sha = RegExp(r'Head SHA:\s*`?([0-9a-fA-F]{40})`?').firstMatch(body)?.group(1)?.toLowerCase();
  final result = RegExp(r'Result:\s*(PASS|FAIL|PARTIAL)', caseSensitive: false).firstMatch(body)?.group(1)?.toUpperCase();
  return (sha: sha, result: result);
}

GateReport evaluate({
  required Map<String, dynamic> pr,
  required List<Map<String, dynamic>> headCheckRuns,
  required List<Map<String, dynamic>> olderTestRuns,
  required List<Map<String, dynamic>> reviews,
  required List<Map<String, dynamic>> comments,
  GateConfig config = const GateConfig(),
}) {
  final number = pr['number'] as int;
  final head = ((pr['head'] as Map)['sha'] as String).toLowerCase();
  final author = _login(pr);
  final labels = [for (final l in (pr['labels'] as List? ?? const [])) (l as Map)['name'] as String];
  final notes = <String>[];

  // ---- 1. CI (AutoFix CI "check", GitHub Actions) ----
  final ci = [
    for (final r in headCheckRuns)
      if (r['name'] == config.ciCheckName && _appSlug(r) == config.ciAppSlug) r,
  ];
  GateItem ciItem;
  if (ci.any((r) => r['status'] == 'completed' && _failConclusions.contains(r['conclusion']))) {
    ciItem = const GateItem('ci', 'CI (AutoFix CI `check`)', Verdict.fail, 'a run on this SHA failed');
  } else if (ci.any((r) => r['status'] != 'completed')) {
    ciItem = const GateItem('ci', 'CI (AutoFix CI `check`)', Verdict.pending, 'running');
  } else if (ci.any((r) => r['conclusion'] == 'success')) {
    ciItem = const GateItem('ci', 'CI (AutoFix CI `check`)', Verdict.pass, 'green on this SHA');
  } else {
    ciItem = const GateItem('ci', 'CI (AutoFix CI `check`)', Verdict.pending, 'no run on this SHA yet');
  }

  // ---- 2. Codex test ----
  final testRuns = [for (final r in headCheckRuns) if (r['name'] == config.testCheckName) r];
  final trusted = [for (final r in testRuns) if (_appSlug(r) == config.codexAppSlug) r];
  final testComments = [
    for (final c in comments)
      if (parseReportComment(c['body'] as String? ?? '', 'test-report') case final p?) p,
  ];
  GateItem testItem;
  const testTitle = 'Codex test (`tirlink/test`)';
  if (trusted.any((r) => r['status'] == 'completed' && _failConclusions.contains(r['conclusion']))) {
    testItem = GateItem('test', testTitle, Verdict.fail, 'failed — by ${config.codexAppSlug}');
  } else if (trusted.any((r) => r['status'] != 'completed')) {
    testItem = GateItem('test', testTitle, Verdict.pending, 'running — ${config.codexAppSlug}');
  } else if (trusted.any((r) => r['conclusion'] == 'success')) {
    testItem = GateItem('test', testTitle, Verdict.pass, 'success on this SHA by ${config.codexAppSlug}');
  } else if (testComments.any((p) => p.sha == head && p.result == 'FAIL')) {
    testItem = const GateItem('test', testTitle, Verdict.fail,
        'a TEST_REPORT comment on this SHA says FAIL (identity unverified; a FAIL claim is still respected)');
  } else if (testRuns.isNotEmpty) {
    testItem = GateItem('test', testTitle, Verdict.unverified,
        'a `${config.testCheckName}` check exists but not from `${config.codexAppSlug}`');
  } else if (testComments.any((p) => p.sha == head)) {
    testItem = const GateItem('test', testTitle, Verdict.unverified,
        'only a TEST_REPORT comment on this SHA — comment text is not proof of identity');
  } else if (olderTestRuns.isNotEmpty || testComments.any((p) => p.sha != null && p.sha != head)) {
    testItem = const GateItem('test', testTitle, Verdict.stale,
        'results exist only for an older commit — the new commit voided them');
  } else {
    testItem = const GateItem('test', testTitle, Verdict.pending, 'no test result for this SHA');
  }

  final rounds = [
    for (final r in [...olderTestRuns, ...trusted])
      if (_appSlug(r) == config.codexAppSlug && _failConclusions.contains(r['conclusion'])) r,
  ].length;
  if (rounds > 0) {
    notes.add('Düzəliş dövrü / fix rounds: $rounds of ${config.maxFixRounds} '
        '(limit is enforced from stage 4D).');
  }

  // ---- 3. Audit (Copilot review + AUDIT_REPORT) ----
  const auditTitle = 'Audit (Copilot / AUDIT_REPORT)';
  final copilotReviews = [
    for (final r in reviews)
      if (config.copilotLogins.contains(_login(r))) r,
  ];
  final auditComments = [
    for (final c in comments)
      if (parseReportComment(c['body'] as String? ?? '', 'audit-report') case final p?) p,
  ];
  bool onHead(Map<String, dynamic> r) => (r['commit_id'] as String?)?.toLowerCase() == head;
  GateItem auditItem;
  if (copilotReviews.any((r) => onHead(r) && r['state'] == 'CHANGES_REQUESTED') ||
      auditComments.any((p) => p.sha == head && p.result == 'FAIL')) {
    auditItem = const GateItem('audit', auditTitle, Verdict.fail, 'changes requested / audit FAIL on this SHA');
  } else if (copilotReviews.any(onHead) || auditComments.any((p) => p.sha == head)) {
    auditItem = const GateItem('audit', auditTitle, Verdict.unverified,
        'a review / report exists on this SHA, but no trusted audit verdict yet — '
        'a Copilot review alone is not an audit PASS');
  } else if (copilotReviews.isNotEmpty || auditComments.any((p) => p.sha != null)) {
    auditItem = const GateItem('audit', auditTitle, Verdict.stale,
        'audit only for an older commit — the new commit voided it');
  } else {
    auditItem = const GateItem('audit', auditTitle, Verdict.pending, 'no audit for this SHA');
  }

  // ---- 4. Owner approval ----
  const ownerTitle = 'Layihə rəhbəri / owner approval';
  final ownerReviews = [for (final r in reviews) if (_login(r) == config.ownerLogin) r];
  GateItem ownerItem;
  if (!config.identitiesSeparated) {
    ownerItem = GateItem('owner', ownerTitle, Verdict.unverified,
        'cannot be verified: agents still act through `${config.ownerLogin}`\'s account '
        '(stage 4B gives them their own GitHub Apps). Until then only the owner\'s merge click counts.');
  } else if (author == config.ownerLogin) {
    ownerItem = GateItem('owner', ownerTitle, Verdict.unverified,
        'the PR was opened by `${config.ownerLogin}` — GitHub does not allow approving one\'s own PR');
  } else {
    final onHeadReviews = [for (final r in ownerReviews) if (onHead(r)) r];
    final last = onHeadReviews.isEmpty ? null : onHeadReviews.last['state'];
    if (last == 'CHANGES_REQUESTED') {
      ownerItem = const GateItem('owner', ownerTitle, Verdict.fail, 'changes requested by the owner on this SHA');
    } else if (last == 'APPROVED') {
      ownerItem = GateItem('owner', ownerTitle, Verdict.pass, 'approved by `${config.ownerLogin}` on this SHA');
    } else if (ownerReviews.any((r) => r['state'] == 'APPROVED')) {
      ownerItem = const GateItem('owner', ownerTitle, Verdict.stale,
          'approved an older commit — the new commit voided it');
    } else {
      ownerItem = const GateItem('owner', ownerTitle, Verdict.pending, 'waiting for the owner');
    }
  }

  final blocked = labels.contains('status:blocked');
  if (blocked) notes.add('`status:blocked` label is set — the task waits for an owner decision.');
  if (labels.contains('automation:paused')) notes.add('`automation:paused` — automation is stopped for this PR.');

  return GateReport(number, head, [ciItem, testItem, auditItem, ownerItem], notes, blocked: blocked);
}
