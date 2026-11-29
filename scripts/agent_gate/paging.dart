// Agent gate — complete, verified GitHub list reads (fail-closed).
//
// History: the first version read only 100 results (Copilot audit, MEDIUM);
// the second counted rows, not unique records, and trusted a missing or
// changing total_count (Codex test of PR #274). Rules now:
//
// * Every record must be a JSON object with a valid unique id for its
//   endpoint (numeric id, 40-hex commit SHA or file path). A malformed
//   record, a missing id or a repeated id makes the list INCOMPLETE.
// * Wrapped answers ({"total_count": n, "<key>": [...]}) must carry
//   total_count on EVERY page, it must not change between pages, and the
//   number of UNIQUE records must equal it.
// * Plain array answers (no total_count in GitHub's API contract) are
//   complete only when every rel="next" link was followed without a loop
//   and — when the caller knows it — the unique count equals the expected
//   count (e.g. the PR's `commits` / `changed_files`).
// * A repeated next URL, more than maxPages pages or an unexpected shape is
//   INCOMPLETE. HTTP errors are thrown as [GitHubHttpError].
//
// INCOMPLETE never becomes PASS: gate_logic.dart turns a PASS built on it
// into UNVERIFIED. Pure: the HTTP call is passed in (tested in
// test/agent_gate_test.dart).

/// One page of a GitHub list answer: decoded JSON body + the Link header.
typedef PageFetch = Future<({Object? body, String? link})> Function(String url);

/// The unique id of one record, or null when it is missing / invalid.
typedef RecordId = String? Function(Map<String, dynamic> record);

class GitHubHttpError implements Exception {
  final int status;
  final String message;
  const GitHubHttpError(this.status, this.message);
  @override
  String toString() => 'GitHub HTTP $status: $message';
}

class PagedList {
  final List<Map<String, dynamic>> items;
  final bool complete;
  final String? reason;
  const PagedList(this.items, {required this.complete, this.reason});
}

/// Numeric `id` (> 0) — workflow runs, check runs, reviews, comments.
String? numericId(Map<String, dynamic> r) {
  final id = r['id'];
  return id is int && id > 0 ? '$id' : null;
}

/// Commit `sha` (40 hex characters) — PR commits.
String? commitSha(Map<String, dynamic> r) {
  final sha = r['sha'];
  return sha is String && RegExp(r'^[0-9a-f]{40}$').hasMatch(sha) ? sha : null;
}

/// File path — PR files.
String? filePath(Map<String, dynamic> r) {
  final f = r['filename'];
  return f is String && f.trim().isNotEmpty ? f : null;
}

/// URL of rel="next" in a GitHub `Link` header, or null.
String? nextLink(String? header) {
  if (header == null || header.isEmpty) return null;
  for (final part in header.split(',')) {
    final m = RegExp(r'<([^>]+)>\s*;\s*rel="next"').firstMatch(part.trim());
    if (m != null) return m.group(1);
  }
  return null;
}

/// Reads every page of [firstUrl] (at most [maxPages]).
/// [key]: the list's field in a wrapped answer (`check_runs`,
/// `workflow_runs`) — then total_count is required; null for a plain array.
/// [expectedCount]: the exact number of records the caller knows exist.
Future<PagedList> readEveryPage(
  PageFetch fetch,
  String firstUrl, {
  required RecordId idOf,
  String? key,
  int? expectedCount,
  int maxPages = 20,
}) async {
  final items = <Map<String, dynamic>>[];
  final ids = <String>{};
  final seenUrls = <String>{};
  int? total;
  String? url = firstUrl;
  PagedList incomplete(String why) => PagedList(items, complete: false, reason: why);

  while (url != null) {
    if (!seenUrls.add(url)) return incomplete('next link repeats ($url)');
    if (seenUrls.length > maxPages) return incomplete('more than $maxPages pages');
    final page = await fetch(url);
    final body = page.body;
    List<Object?> list;
    if (key == null) {
      if (body is! List) return incomplete('expected a JSON array');
      list = body;
    } else {
      if (body is! Map || body[key] is! List) return incomplete('expected {"$key": [...]}');
      final t = body['total_count'];
      if (t is! int || t < 0) return incomplete('total_count missing on a page');
      if (total != null && t != total) return incomplete('total_count changed between pages ($total → $t)');
      total = t;
      list = body[key] as List;
    }
    for (final e in list) {
      if (e is! Map<String, dynamic>) return incomplete('malformed record');
      final id = idOf(e);
      if (id == null) return incomplete('record without a valid id');
      if (!ids.add(id)) return incomplete('duplicate record id $id');
      items.add(e);
    }
    url = nextLink(page.link);
  }
  if (total != null && ids.length != total) return incomplete('${ids.length} unique records, total_count $total');
  if (expectedCount != null && ids.length != expectedCount) {
    return incomplete('${ids.length} unique records, expected $expectedCount');
  }
  return PagedList(items, complete: true);
}
