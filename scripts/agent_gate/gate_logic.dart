// Agent gate — pure evaluation (stage 4A, report only).
//
// Decides, for ONE pull request and its CURRENT head SHA, the state of the
// four proofs: CI, Codex test, Copilot / audit, owner approval. No network,
// no files: agent_gate.dart fetches the GitHub data and calls [evaluate];
// test/agent_gate_test.dart checks the rules.
//
// Rules (docs/agents/AGENT_GATE.md):
// * CI counts only from the ONE AutoFix CI workflow (numeric workflow id +
//   file path), on the head SHA, in this repository, bound to its job
//   "check" through the check suite; a "check" from another workflow, a
//   fork, or a PR that edits the CI file itself is never PASS.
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

  /// The ONE workflow file whose runs count as CI. Its numeric workflow id
  /// is resolved from the default branch at run time (agent_gate.dart);
  /// a job named "check" from any other workflow never counts.
  final String ciWorkflowPath;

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
    this.ciWorkflowPath = '.github/workflows/autofix-ci.yml',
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

/// How long a report counts as current (owner, 29.11.2026: 90 minutes; the
/// hourly run refreshes it before it expires).
const reportValidity = Duration(minutes: 90);

String _utc(DateTime t) => '${t.toUtc().toIso8601String().substring(0, 19)}Z';

class GateReport {
  final int prNumber;
  final String headSha;
  final List<GateItem> items;
  final List<String> notes;
  final bool blocked;

  /// When the evidence was read (UTC); the report is current until
  /// [validUntil]. Unknown = never current.
  final DateTime? generatedAt;
  const GateReport(this.prNumber, this.headSha, this.items, this.notes, {this.blocked = false, this.generatedAt});

  DateTime? get validUntil => generatedAt?.toUtc().add(reportValidity);

  /// A report is evidence only until [validUntil]; an expired one is history.
  bool isCurrentAt(DateTime now) => validUntil != null && !now.toUtc().isAfter(validUntil!);

  GateItem item(String key) => items.firstWhere((i) => i.key == key);

  /// Every proof PASS on the head SHA and nothing blocking.
  bool get ready => !blocked && items.every((i) => i.verdict == Verdict.pass);

  String get _validText => validUntil == null ? '' : ' · valid until ${_utc(validUntil!).substring(11, 16)} UTC';

  String get title {
    if (ready) return 'Hazırdır (report only) — all proofs PASS on ${short(headSha)}$_validText';
    final counts = <Verdict, int>{};
    for (final i in items) {
      counts[i.verdict] = (counts[i.verdict] ?? 0) + 1;
    }
    final parts = [
      for (final v in Verdict.values)
        if ((counts[v] ?? 0) > 0 && v != Verdict.pass) '${counts[v]} ${v.word}',
    ];
    if (blocked) parts.insert(0, 'status:blocked');
    return 'Hazır deyil (report only) — ${parts.join(', ')} on ${short(headSha)}$_validText';
  }

  String get markdown {
    final b = StringBuffer()
      ..writeln('### Agent gate — PR #$prNumber (report only)')
      ..writeln()
      ..writeln('| | |')
      ..writeln('|---|---|')
      ..writeln('| head SHA | `$headSha` |')
      ..writeln('| generated_at | ${generatedAt == null ? 'unknown' : _utc(generatedAt!)} |')
      ..writeln('| valid_until | ${validUntil == null ? 'not current' : _utc(validUntil!)} |')
      ..writeln()
      ..writeln('**Aktuallıq:** bu hesabat yalnız `valid_until`-ə qədər və yalnız bu SHA üçün sübutdur. '
          'Müddəti bitmiş hesabat tarixçədir, aktual təsdiq deyil — GitHub köhnə check-i özü silmir və ya dəyişmir.')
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

String? _fullName(Object? repo) => (repo as Map?)?['full_name'] as String?;

int _num(Object? v) => v is int ? v : 0;

/// CI proof (Copilot audit of PR #273, MEDIUM: a job called "check" from ANY
/// workflow used to count). Now only runs of the ONE AutoFix CI workflow
/// count — identified by its numeric workflow id resolved on the default
/// branch AND its file path — that ran on the head SHA of this repository,
/// each bound to its job "check" through the same check suite. For every
/// event (push / pull_request / workflow_dispatch) the newest run counts; a
/// re-run keeps its run id and reports its latest attempt.
GateItem evaluateCi({
  required String head,
  required String repo,
  required int? ciWorkflowId,
  required List<Map<String, dynamic>> ciRuns,
  required List<Map<String, dynamic>> headCheckRuns,
  required List<String>? prFiles,
  GateConfig config = const GateConfig(),
}) {
  const title = 'CI (AutoFix CI `check`)';
  GateItem item(Verdict v, String d) => GateItem('ci', title, v, d);
  if (ciWorkflowId == null) {
    return item(Verdict.unverified, 'the AutoFix CI workflow (`${config.ciWorkflowPath}`) could not be identified on the default branch');
  }
  if (prFiles == null) {
    return item(Verdict.unverified, 'the PR\'s file list could not be read completely — a change to the CI definition cannot be ruled out');
  }
  if (prFiles.contains(config.ciWorkflowPath)) {
    return item(Verdict.unverified,
        'this PR changes `${config.ciWorkflowPath}` itself — a CI that judges its own new definition is not proof (owner review needed)');
  }
  String path(Map<String, dynamic> r) => (r['path'] as String? ?? '').split('@').first;
  final runs = [
    for (final r in ciRuns)
      if (r['workflow_id'] == ciWorkflowId &&
          path(r) == config.ciWorkflowPath &&
          (r['head_sha'] as String?)?.toLowerCase() == head &&
          _fullName(r['repository']) == repo)
        r,
  ];
  if (runs.any((r) => _fullName(r['head_repository']) != repo)) {
    return item(Verdict.unverified, 'an AutoFix CI run on this SHA comes from another repository (fork)');
  }
  if (runs.isEmpty) {
    final lookalike = headCheckRuns.any((c) => c['name'] == config.ciCheckName && _appSlug(c) == config.ciAppSlug);
    return lookalike
        ? item(Verdict.unverified, 'a `${config.ciCheckName}` check exists on this SHA, but not from `${config.ciWorkflowPath}` (id $ciWorkflowId)')
        : item(Verdict.pending, 'no AutoFix CI run on this SHA yet');
  }
  // Newest run per event (run_number, then run_attempt).
  final latest = <String, Map<String, dynamic>>{};
  for (final r in runs) {
    final key = r['event'] as String? ?? '?';
    final cur = latest[key];
    if (cur == null ||
        _num(r['run_number']) > _num(cur['run_number']) ||
        (_num(r['run_number']) == _num(cur['run_number']) && _num(r['run_attempt']) > _num(cur['run_attempt']))) {
      latest[key] = r;
    }
  }
  String label(Map<String, dynamic> r) => 'run #${r['run_number']} (${r['event']}, attempt ${r['run_attempt'] ?? 1})';
  final fails = <String>[], pending = <String>[], unverified = <String>[], passes = <String>[];
  for (final r in latest.values) {
    if (r['status'] != 'completed') {
      pending.add(label(r));
    } else if (_failConclusions.contains(r['conclusion'])) {
      fails.add(label(r));
    } else if (r['conclusion'] == 'success') {
      final job = headCheckRuns.any((c) =>
          c['name'] == config.ciCheckName &&
          _appSlug(c) == config.ciAppSlug &&
          (c['check_suite'] as Map?)?['id'] == r['check_suite_id'] &&
          c['status'] == 'completed' &&
          c['conclusion'] == 'success');
      (job ? passes : unverified).add(label(r));
    } else {
      unverified.add('${label(r)}: ${r['conclusion']}');
    }
  }
  if (fails.isNotEmpty) return item(Verdict.fail, 'failed: ${fails.join(', ')}');
  if (unverified.isNotEmpty) {
    return item(Verdict.unverified, 'no successful job `${config.ciCheckName}` bound to ${unverified.join(', ')}');
  }
  if (pending.isNotEmpty) return item(Verdict.pending, 'running: ${pending.join(', ')}');
  return item(Verdict.pass, 'green on this SHA — ${passes.join(', ')} of `${config.ciWorkflowPath}`');
}

GateReport evaluate({
  required Map<String, dynamic> pr,
  required List<Map<String, dynamic>> headCheckRuns,
  required List<Map<String, dynamic>> olderTestRuns,
  required List<Map<String, dynamic>> reviews,
  required List<Map<String, dynamic>> comments,
  required int? ciWorkflowId,
  required List<Map<String, dynamic>> ciRuns,
  required List<String>? prFiles,
  Set<String> incomplete = const {},
  DateTime? now,
  GateConfig config = const GateConfig(),
}) {
  final number = pr['number'] as int;
  final head = ((pr['head'] as Map)['sha'] as String).toLowerCase();
  final repo = _fullName((pr['base'] as Map?)?['repo']) ?? '';
  final author = _login(pr);
  final labels = [for (final l in (pr['labels'] as List? ?? const [])) (l as Map)['name'] as String];
  final notes = <String>[];

  // ---- 1. CI: only the AutoFix CI workflow, bound run → job → SHA → repo ----
  final ciItem = evaluateCi(
    head: head,
    repo: repo,
    ciWorkflowId: ciWorkflowId,
    ciRuns: ciRuns,
    headCheckRuns: headCheckRuns,
    prFiles: prFiles,
    config: config,
  );

  // ---- 2. Codex test ----
  final testRuns = [for (final r in headCheckRuns) if (r['name'] == config.testCheckName) r];
  final trusted = [for (final r in testRuns) if (_appSlug(r) == config.codexAppSlug) r];
  final testComments = [
    for (final c in comments)
      if (parseReportComment(c['body'] as String? ?? '', 'test-report') case final p?) p,
  ];
  GateItem testItem;
  const testTitle = 'Codex test (`tirlink/test`)';
  // Order matters (fuzz test): every FAIL — trusted or a claim — is decided
  // before any PASS, so unverified evidence can only make the result worse.
  if (trusted.any((r) => r['status'] == 'completed' && _failConclusions.contains(r['conclusion']))) {
    testItem = GateItem('test', testTitle, Verdict.fail, 'failed — by ${config.codexAppSlug}');
  } else if (testComments.any((p) => p.sha == head && p.result == 'FAIL')) {
    testItem = const GateItem('test', testTitle, Verdict.fail,
        'a TEST_REPORT comment on this SHA says FAIL (identity unverified; a FAIL claim is still respected)');
  } else if (trusted.any((r) => r['status'] != 'completed')) {
    testItem = GateItem('test', testTitle, Verdict.pending, 'running — ${config.codexAppSlug}');
  } else if (trusted.any((r) => r['conclusion'] == 'success')) {
    testItem = GateItem('test', testTitle, Verdict.pass, 'success on this SHA by ${config.codexAppSlug}');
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
  if (incomplete.contains('commits') || incomplete.contains('olderTestRuns')) {
    notes.add('Older commits could not all be read — STALE and fix-round counts may be incomplete.');
  }

  final items = [
    for (final i in [ciItem, testItem, auditItem, ownerItem]) downgradeIfIncomplete(i, incomplete),
  ];
  return GateReport(number, head, items, notes, blocked: blocked, generatedAt: (now ?? DateTime.now()).toUtc());
}

/// Fail-closed report when GitHub could not be read for this PR (HTTP 403,
/// 429, 5xx, malformed answers …): every proof UNVERIFIED, so an older green
/// report on the same SHA is replaced instead of looking current.
GateReport unreadableReport(int number, String head, String reason, {DateTime? now}) {
  final why = 'the gate could not read GitHub ($reason) — nothing on this SHA is verified; it will retry on the next event / hourly run';
  return GateReport(number, head.toLowerCase(), [
    GateItem('ci', 'CI (AutoFix CI `check`)', Verdict.unverified, why),
    GateItem('test', 'Codex test (`tirlink/test`)', Verdict.unverified, why),
    GateItem('audit', 'Audit (Copilot / AUDIT_REPORT)', Verdict.unverified, why),
    GateItem('owner', 'Layihə rəhbəri / owner approval', Verdict.unverified, why),
  ], ['GitHub API error: $reason.'], generatedAt: (now ?? DateTime.now()).toUtc());
}

/// The evidence lists each proof depends on.
const proofSources = <String, Set<String>>{
  'ci': {'ciRuns', 'checkRuns', 'files'},
  'test': {'checkRuns', 'comments'},
  'audit': {'reviews', 'comments'},
  'owner': {'reviews'},
};

/// A PASS built on an incomplete evidence list is not proof: a newer red
/// run, a FAIL report or "changes requested" may be on the unread page
/// (Copilot audit, MEDIUM). Other verdicts stay — they are no better than
/// what was read.
GateItem downgradeIfIncomplete(GateItem item, Set<String> incomplete) {
  if (item.verdict != Verdict.pass) return item;
  final missing = (proofSources[item.key] ?? const <String>{}).intersection(incomplete);
  if (missing.isEmpty) return item;
  return GateItem(item.key, item.title, Verdict.unverified,
      'evidence list incomplete (${missing.join(', ')}) — not all pages could be read; was: ${item.detail}');
}
