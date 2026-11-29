// Agent gate — complete GitHub list reads (Copilot audit, MEDIUM: only the
// first 100 results were read, so a newer red CI run could be missed).
//
// Pure: the HTTP call is passed in, so test/agent_gate_test.dart can feed
// pages. A list is `complete` only when every page was read and, for
// wrapped answers ({"total_count": n, "<key>": [...]}), the count matches.
// Anything else is incomplete → the gate shows UNVERIFIED, never PASS.
// An HTTP error is thrown to the caller (that PR gets no report at all).

/// One page of a GitHub list answer: decoded JSON body + the Link header.
typedef PageFetch = Future<({Object? body, String? link})> Function(String url);

class PagedList {
  final List<Map<String, dynamic>> items;
  final bool complete;
  final String? reason;
  const PagedList(this.items, {required this.complete, this.reason});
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
/// `workflow_runs`); null for a plain JSON array.
Future<PagedList> readEveryPage(PageFetch fetch, String firstUrl, {String? key, int maxPages = 20}) async {
  final items = <Map<String, dynamic>>[];
  int? total;
  String? url = firstUrl;
  var pages = 0;
  while (url != null) {
    if (pages == maxPages) {
      return PagedList(items, complete: false, reason: 'more than $maxPages pages');
    }
    final page = await fetch(url);
    pages++;
    final body = page.body;
    List<Object?> list;
    if (key == null) {
      if (body is! List) return PagedList(items, complete: false, reason: 'unexpected answer');
      list = body;
    } else {
      if (body is! Map || body[key] is! List) return PagedList(items, complete: false, reason: 'unexpected answer');
      list = body[key] as List;
      final t = body['total_count'];
      if (t is int) total = t;
    }
    for (final e in list) {
      if (e is Map<String, dynamic>) items.add(e);
    }
    url = nextLink(page.link);
  }
  if (total != null && items.length < total) {
    return PagedList(items, complete: false, reason: 'read ${items.length} of $total');
  }
  return PagedList(items, complete: true);
}
