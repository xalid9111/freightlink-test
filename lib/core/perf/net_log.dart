// Speed meter 2, "other work" by name (owner, 07.12.2026, option A): the
// server answers that came in around a slow moment — only the table / function
// name, the size and the time (never the query, ids or any data).
import 'dart:async';

import 'package:http/http.dart' as http;

/// One finished server answer.
class NetEntry {
  final String name;
  final int bytes;
  final int ms;
  final DateTime at;
  const NetEntry(this.name, this.bytes, this.ms, this.at);
}

/// The last answers (kept in memory only).
class NetLog {
  NetLog._();
  static final List<NetEntry> _all = [];

  static void add(NetEntry e) {
    _all.add(e);
    if (_all.length > 40) _all.removeAt(0);
  }

  /// The answers finished since [from], biggest first, at most [max].
  static List<NetEntry> since(DateTime from, {int max = 3}) {
    final l = [for (final e in _all) if (!e.at.isBefore(from)) e]..sort((a, b) => b.bytes.compareTo(a.bytes));
    return l.take(max).toList();
  }

  /// The slowest answers finished since [from], at most [max] (açılış ölçən).
  static List<NetEntry> slowestSince(DateTime from, {int max = 4}) {
    final l = [for (final e in _all) if (!e.at.isBefore(from)) e]..sort((a, b) => b.ms.compareTo(a.ms));
    return l.take(max).toList();
  }

  static void clear() => _all.clear();
}

/// "user_profiles", "rpc/cargo_feed_page", "storage", "auth" … from a
/// Supabase address — the path's name only, no query.
String netName(Uri u) {
  final p = u.pathSegments;
  final rest = p.indexOf('rest');
  if (rest >= 0 && p.length > rest + 2) {
    final name = p[rest + 2];
    return name == 'rpc' && p.length > rest + 3 ? 'rpc/${p[rest + 3]}' : name;
  }
  if (p.contains('storage')) return 'storage';
  if (p.contains('auth')) return 'auth';
  if (p.contains('functions')) return 'functions';
  return p.isEmpty ? u.host : p.first;
}

/// "user_profiles:380KB:420ms|rpc/x:12KB:90ms"; "-" when nothing came.
String netText(List<NetEntry> l) => l.isEmpty
    ? '-'
    : l.map((e) => '${e.name}:${(e.bytes / 1024).round()}KB:${e.ms}ms').join('|');

/// The app's Supabase client: every answer is counted (size, time) and then
/// handed on unchanged.
class PerfHttpClient extends http.BaseClient {
  final http.Client _inner;
  PerfHttpClient([http.Client? inner]) : _inner = inner ?? http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final sw = Stopwatch()..start();
    final res = await _inner.send(request);
    var bytes = 0;
    final name = netName(request.url);
    final counted = res.stream.map((chunk) {
      bytes += chunk.length;
      return chunk;
    }).transform<List<int>>(StreamTransformer.fromHandlers(handleDone: (sink) {
      NetLog.add(NetEntry(name, bytes, sw.elapsedMilliseconds, DateTime.now()));
      sink.close();
    }));
    return http.StreamedResponse(
      http.ByteStream(counted),
      res.statusCode,
      contentLength: res.contentLength,
      request: res.request,
      headers: res.headers,
      isRedirect: res.isRedirect,
      persistentConnection: res.persistentConnection,
      reasonPhrase: res.reasonPhrase,
    );
  }

  @override
  void close() => _inner.close();
}
