// Agent gate — complete, verified GitHub list reads (fail-closed).
//
// History: the first version read only 100 results (Copilot audit, MEDIUM);
// the second counted rows, not unique records, and trusted a missing or
// changing total_count; the third treated a malformed Link header as "last
// page" (Codex tests of PR #274). Rules now:
//
// * Records: each a JSON object with a valid unique id for its endpoint
//   (numeric id, 40-hex commit SHA or file path). Malformed record, missing
//   / invalid / repeated id → INCOMPLETE.
// * Wrapped answers ({"total_count": n, "<key>": [...]}): total_count on
//   EVERY page, unchanged, equal to the number of UNIQUE records.
// * Link header (GitHub page-number pagination): every part must parse as
//   `<url>; rel="…"`; next / last must point to the same endpoint (host,
//   path, query except `page`) as the first request; next = this page + 1;
//   a page with next also has last ≥ next; every page before the last is
//   full (per_page records); the read must end exactly on the announced last
//   page; a later page without any Link header, or a repeated URL, is a
//   contradiction. Anything else → INCOMPLETE.
// * Plain arrays without a known count: a full single page with no Link
//   header cannot be told apart from a cut-off answer → INCOMPLETE.
// * [expectedCount] (PR commits / changed_files / comments, review total):
//   unique records must equal it exactly.
// * HTTP errors are thrown as [GitHubHttpError] — never data.
//
// INCOMPLETE never becomes PASS: gate_logic.dart turns a PASS built on it
// into UNVERIFIED. Pure: the HTTP call is passed in (tested, also with a
// deterministic fuzz test, in test/agent_gate_test.dart).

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

/// Numeric `id` (> 0) — workflow runs, check runs, reviews, comments, PRs.
String? numericId(Map<String, dynamic> r) {
  final id = r['id'];
  return id is int && id > 0 ? '$id' : null;
}

/// Commit `sha` (40 lowercase hex characters) — PR commits.
String? commitSha(Map<String, dynamic> r) {
  final sha = r['sha'];
  return sha is String && RegExp(r'^[0-9a-f]{40}$').hasMatch(sha) ? sha : null;
}

/// File path — PR files.
String? filePath(Map<String, dynamic> r) {
  final f = r['filename'];
  return f is String && f.trim().isNotEmpty ? f : null;
}

/// A parsed `Link` header: rel → url; null when the header is malformed.
/// An absent / empty header is an empty map.
Map<String, String>? parseLinks(String? header) {
  final rels = <String, String>{};
  if (header == null || header.trim().isEmpty) return rels;
  for (final part in header.split(',')) {
    final m = RegExp(r'^\s*<([^<>\s]+)>\s*;\s*rel="([a-z ]+)"\s*$').firstMatch(part);
    if (m == null) return null;
    for (final rel in m.group(2)!.split(' ').where((r) => r.isNotEmpty)) {
      if (rels.containsKey(rel) && rels[rel] != m.group(1)) return null; // the same rel twice, different URLs
      rels[rel] = m.group(1)!;
    }
  }
  return rels;
}

/// URL of rel="next" in a GitHub `Link` header, or null (also when malformed).
String? nextLink(String? header) => parseLinks(header)?['next'];

int? _pageOf(Uri u) {
  final p = u.queryParameters['page'];
  if (p == null) return 1;
  final n = int.tryParse(p);
  return n != null && n >= 1 ? n : null;
}

/// Same endpoint as [first]: host, path and every query parameter but `page`.
bool _sameEndpoint(Uri first, Uri other) {
  if (other.scheme != 'https' || other.host != 'api.github.com' || other.path != first.path) return false;
  final a = Map.of(first.queryParameters)..remove('page');
  final b = Map.of(other.queryParameters)..remove('page');
  if (a.length != b.length) return false;
  for (final e in a.entries) {
    if (b[e.key] != e.value) return false;
  }
  return true;
}

String _abs(String url) => url.startsWith('http') ? url : 'https://api.github.com$url';

/// Reads every page of [firstUrl] (at most [pageLimit]).
/// [key]: the list's field in a wrapped answer (`check_runs`,
/// `workflow_runs`) — then total_count is required; null for a plain array.
/// [expectedCount]: the exact number of records the caller knows exist.
Future<PagedList> readEveryPage(
  PageFetch fetch,
  String firstUrl, {
  required RecordId idOf,
  String? key,
  int? expectedCount,
  int pageLimit = 20,
}) async {
  final items = <Map<String, dynamic>>[];
  final ids = <String>{};
  final seenUrls = <String>{};
  final first = Uri.parse(_abs(firstUrl));
  final perPage = int.tryParse(first.queryParameters['per_page'] ?? '') ?? 30;
  int? total;
  int? announcedLast;
  String? url = first.toString();
  int expectedPage = _pageOf(first) ?? -1;
  PagedList incomplete(String why) => PagedList(items, complete: false, reason: why);

  if (expectedPage != 1) return incomplete('the first request must start at page 1');
  while (url != null) {
    if (!seenUrls.add(url)) return incomplete('next link repeats ($url)');
    if (seenUrls.length > pageLimit) return incomplete('more than $pageLimit pages');
    final uri = Uri.parse(url);
    final pageNo = _pageOf(uri) ?? -1;
    if (pageNo != expectedPage) return incomplete('page $pageNo where page $expectedPage was expected');
    final page = await fetch(url);
    final body = page.body;

    // ---- records ----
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
    if (list.length > perPage) return incomplete('page $pageNo has ${list.length} records, per_page is $perPage');
    for (final e in list) {
      if (e is! Map<String, dynamic>) return incomplete('malformed record');
      final id = idOf(e);
      if (id == null) return incomplete('record without a valid id');
      if (!ids.add(id)) return incomplete('duplicate record id $id');
      items.add(e);
    }

    // ---- Link header ----
    final links = parseLinks(page.link);
    if (links == null) return incomplete('malformed Link header on page $pageNo');
    final next = links['next'] == null ? null : Uri.tryParse(links['next']!);
    final last = links['last'] == null ? null : Uri.tryParse(links['last']!);
    if (links['next'] != null && (next == null || !_sameEndpoint(first, next))) {
      return incomplete('next link points elsewhere');
    }
    if (links['last'] != null && (last == null || !_sameEndpoint(first, last))) {
      return incomplete('last link points elsewhere');
    }
    final lastNo = last == null ? null : _pageOf(last);
    if (last != null && lastNo == null) return incomplete('invalid last page number');
    if (lastNo != null) {
      if (announcedLast != null && lastNo != announcedLast) {
        return incomplete('last page changed ($announcedLast → $lastNo)');
      }
      announcedLast = lastNo;
    }
    if (pageNo > 1 && links.isEmpty) return incomplete('page $pageNo has no Link header');

    if (next != null) {
      final nextNo = _pageOf(next);
      if (nextNo != pageNo + 1) return incomplete('next page is $nextNo after page $pageNo');
      if (lastNo == null) return incomplete('next link without a last link');
      if (lastNo < nextNo!) return incomplete('last page $lastNo before next page $nextNo');
      if (list.length != perPage) return incomplete('page $pageNo is not full but more pages follow');
      url = next.toString();
      expectedPage = nextNo;
    } else {
      // The end: it must be the announced last page.
      if (announcedLast != null && announcedLast != pageNo) {
        return incomplete('ended on page $pageNo, the last page is $announcedLast');
      }
      if (pageNo == 1 && links.isEmpty && key == null && expectedCount == null && list.length == perPage) {
        return incomplete('a full page without pagination links cannot be told from a cut-off answer');
      }
      url = null;
    }
  }
  if (total != null && ids.length != total) return incomplete('${ids.length} unique records, total_count $total');
  if (expectedCount != null && ids.length != expectedCount) {
    return incomplete('${ids.length} unique records, expected $expectedCount');
  }
  return PagedList(items, complete: true);
}
