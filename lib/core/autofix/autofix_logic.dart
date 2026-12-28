// AutoFix — pure logic (no Flutter, no Supabase), so it is unit-tested
// in test/autofix_logic_test.dart by `flutter test` in GitHub Actions.

/// Problem kinds — must match the check in migration 0034.
class AutoFixKind {
  static const runtime = 'runtime';
  static const api = 'api';
  static const network = 'network';
  static const freeze = 'freeze';
  static const messaging = 'messaging';
  static const navigation = 'navigation';
  static const auth = 'auth';
}

/// The pre-tested recovery for a kind, or null = no safe automatic fix
/// (manual fix needed). Same table as public.autofix_action_for() in SQL.
String? autofixActionFor(String kind) => switch (kind) {
      AutoFixKind.messaging => 'reconnect',
      AutoFixKind.network => 'refresh_data',
      AutoFixKind.api => 'refresh_data',
      AutoFixKind.auth => 'refresh_data',
      AutoFixKind.freeze => 'reload_when_idle',
      _ => null,
    };

/// What a problem looks like after classification.
class ErrorInfo {
  final String kind;
  final String code;
  final String message;

  /// True when retrying / reconnecting can help (network, timeouts, 5xx,
  /// expired session, dropped realtime socket). False for code bugs.
  final bool transient;
  const ErrorInfo({required this.kind, required this.code, required this.message, required this.transient});
}

String _short(String s, int max) => s.length <= max ? s : s.substring(0, max);

/// The code of a drawing-engine breakdown in Admin → AutoFix.
const kEngineCrash = 'engine_crash';

/// A WebAssembly trap in the drawing engine (owner's report, 27.12.2026,
/// iPhone: "RuntimeError: Out of bounds memory access" inside CanvasKit's own
/// malloc / free). Its memory is damaged from then on: no text can be laid out
/// and the page stays broken until it is loaded again. Safari's, Chrome's and
/// Firefox's words for it; a JavaScript error never says "RuntimeError:".
bool isEngineCrash(String text) {
  final t = text.toLowerCase();
  if (!t.contains('runtimeerror:')) return false;
  return t.contains('out of bounds') ||
      t.contains('aborted') ||
      t.contains('unreachable') ||
      t.contains('call_indirect') ||
      t.contains('null function') ||
      t.contains('signature mismatch') ||
      t.contains('unaligned access');
}

/// Classifies an error from its type name and text. [typeName] is the
/// runtime type as a string (may be minified in release builds, so the
/// text is checked too). [messaging] = it came from a chat stream.
ErrorInfo classifyError(String typeName, String text, {bool messaging = false}) {
  final t = text.toLowerCase();
  final type = typeName;
  String code = type.isEmpty ? 'Error' : _short(type, 60);

  // Postgrest / database error code inside the text, e.g.
  // "PostgrestException(message: …, code: 42501, …)" or "AppException(PGRST301): …".
  final pg = RegExp(r'(?:code:\s*"?|AppException\()(PGRST\d{3}|[0-9A-Z]{5})\b').firstMatch(text);
  final pgCode = pg?.group(1);

  // An expired / other-browser e-mail link (owner, 15.11.2026): not a code
  // bug — the user gets a clear notice (auth_link_problem.dart).
  if (t.contains('otp_expired') ||
      t.contains('email link is invalid') ||
      t.contains('code verifier') ||
      t.contains('flow_state_not_found') ||
      t.contains('flow_state_expired')) {
    return ErrorInfo(kind: AutoFixKind.auth, code: 'auth_link', message: _short(text, 1000), transient: false);
  }

  // The drawing engine (CanvasKit, WebAssembly) broke down: isEngineCrash.
  if (isEngineCrash(text)) {
    return ErrorInfo(kind: AutoFixKind.runtime, code: kEngineCrash, message: _short(text, 1000), transient: false);
  }

  // A picked file the browser could not read back (AutoFix, 04.12.2026:
  // "Could not load Blob from its URL", Android Chrome): read again by the
  // form; not a code bug — the user is told and picks it again.
  if (t.contains('could not load blob')) {
    return ErrorInfo(kind: AutoFixKind.network, code: 'file_read', message: _short(text, 1000), transient: false);
  }

  final isAuth = t.contains('jwt expired') ||
      t.contains('invalid jwt') ||
      t.contains('refresh token') ||
      t.contains('session expired') ||
      t.contains('not_authenticated') ||
      pgCode == 'PGRST301' ||
      t.contains('statuscode: 401') ||
      t.contains('status: 401');
  if (isAuth) {
    return ErrorInfo(kind: AutoFixKind.auth, code: pgCode ?? 'auth', message: _short(text, 1000), transient: true);
  }

  // A picture the browser could not load / decode (Flutter's "image resource
  // service", e.g. "AbortError: Aborted by failure" on an animated GIF): not
  // a code bug; its own code so Admin → AutoFix shows what it is.
  if (t.contains('image resource service')) {
    // A picture that did not ARRIVE (dropped connection, a new version being
    // published, the browser aborting the download) is a network matter, not
    // a code bug (owner, 15.11.2026); the app's pictures retry by themselves.
    final arrived = !(t.contains('unable to load asset') ||
        t.contains('aborterror') ||
        t.contains('aborted') ||
        t.contains('failed to fetch') ||
        t.contains('network') ||
        t.contains('http request failed') ||
        t.contains('connection'));
    return ErrorInfo(
        kind: arrived ? AutoFixKind.runtime : AutoFixKind.network,
        code: 'image',
        message: _short(text, 1000),
        transient: !arrived);
  }

  final isNetwork = t.contains('failed to fetch') ||
      // An app file (asset) that did not arrive: a dropped connection or a
      // new version being published at that moment (AutoFix 08.11.2026).
      t.contains('unable to load asset') ||
      t.contains('xmlhttprequest error') ||
      t.contains('clientexception') ||
      t.contains('socketexception') ||
      t.contains('connection closed') ||
      t.contains('connection refused') ||
      t.contains('network') ||
      t.contains('timeoutexception') ||
      t.contains('timed out') ||
      type.contains('TimeoutException') ||
      type.contains('ClientException') ||
      RegExp(r'\b(502|503|504)\b').hasMatch(t);
  final isRealtime = t.contains('realtime') || t.contains('websocket') || t.contains('channel') || t.contains('subscribe');

  if (messaging || isRealtime) {
    return ErrorInfo(
      kind: AutoFixKind.messaging,
      code: isRealtime ? 'realtime' : (pgCode ?? code),
      message: _short(text, 1000),
      // A dropped socket / network problem → reconnecting helps.
      transient: isNetwork || isRealtime,
    );
  }
  if (isNetwork) {
    return ErrorInfo(kind: AutoFixKind.network, code: pgCode ?? 'network', message: _short(text, 1000), transient: true);
  }
  final isApi = type.contains('Postgrest') || type.contains('AppException') || t.contains('postgrest') || pgCode != null;
  if (isApi) {
    // 5xx / connection-pool problems are transient; 4xx / constraint errors are not.
    final transient = RegExp(r'\b(500|PGRST000|PGRST001|PGRST002|57014|53300|08006)\b').hasMatch(text);
    return ErrorInfo(kind: AutoFixKind.api, code: pgCode ?? 'api', message: _short(text, 1000), transient: transient);
  }
  if (t.contains('goexception') || t.contains('no routes for location') || t.contains('go_router')) {
    return ErrorInfo(kind: AutoFixKind.navigation, code: 'route', message: _short(text, 1000), transient: false);
  }
  return ErrorInfo(kind: AutoFixKind.runtime, code: code, message: _short(text, 1000), transient: false);
}

/// A code location parsed from a stack trace.
class CodeLocation {
  final String file;
  final int? line;
  const CodeLocation(this.file, this.line);
}

/// First frame that belongs to this app (`package:freightlink/…` or
/// `lib/…`). Release web builds have minified stacks → usually null.
CodeLocation? parseAppFrame(String stack) {
  final re = RegExp(r'(?:package:freightlink/|\blib/)([A-Za-z0-9_/]+\.dart)[ :]+(\d+)');
  final m = re.firstMatch(stack);
  if (m == null) return null;
  return CodeLocation('lib/${m.group(1)}', int.tryParse(m.group(2) ?? ''));
}

/// Probable screen file for a route — shown when the stack has no
/// readable file (minified release build).
String? screenFileForRoute(String route) {
  final r = route.split('?').first;
  const map = <String, String>{
    '/cargo/create': 'lib/features/cargo/presentation/cargo_create_screen.dart',
    '/cargo/': 'lib/features/cargo/presentation/cargo_detail_screen.dart',
    '/cargo': 'lib/features/cargo/presentation/cargo_marketplace_screen.dart',
    '/load/': 'lib/features/cargo/presentation/cargo_detail_screen.dart',
    '/my-cargo': 'lib/features/cargo/presentation/my_cargo_screen.dart',
    '/messages/group/': 'lib/features/chat/presentation/group_thread_screen.dart',
    '/messages/with/': 'lib/features/chat/presentation/conversation_thread_screen.dart',
    '/messages/': 'lib/features/chat/presentation/conversation_thread_screen.dart',
    '/messages': 'lib/features/chat/presentation/conversations_screen.dart',
    '/chat/': 'lib/features/chat/presentation/conversation_thread_screen.dart',
    '/chat-group/': 'lib/features/chat/presentation/group_thread_screen.dart',
    '/search': 'lib/features/cargo/presentation/search_screen.dart',
    '/shipments': 'lib/features/shipment/presentation/shipments_screen.dart',
    '/services': 'lib/features/services/presentation/services_map_screen.dart',
    '/service/': 'lib/features/services/presentation/service_detail_screen.dart',
    '/profile': 'lib/features/auth/presentation/profile_screen.dart',
    '/settings': 'lib/features/auth/presentation/settings_screen.dart',
    '/user/': 'lib/features/ads/presentation/public_profile_screen.dart',
    '/ads': 'lib/features/ads/presentation/advertise_screen.dart',
    '/ad-create': 'lib/features/ads/presentation/ad_create_screen.dart',
    '/ad-order/': 'lib/features/ads/presentation/ad_order_screen.dart',
    '/admin': 'lib/features/admin/presentation/admin_shell.dart',
    '/login': 'lib/features/auth/presentation/login_screen.dart',
  };
  String? best;
  var bestLen = -1;
  map.forEach((prefix, file) {
    final match = prefix.endsWith('/') ? r.startsWith(prefix) : (r == prefix || r.startsWith('$prefix/'));
    if (match && prefix.length > bestLen) {
      best = file;
      bestLen = prefix.length;
    }
  });
  return best;
}

/// Stable id of a problem: same kind + code + route area + first stack
/// line (or message without numbers/ids) → same fingerprint. Only the
/// characters the server accepts ([0-9a-z_:.-], max 120).
String fingerprintFor(String kind, String code, String message, {String? route, String? file, int? line}) {
  String clean(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'[0-9a-f]{8}-[0-9a-f-]{27,}'), '') // uuids
      .replaceAll(RegExp(r'\d+'), '') // numbers / ids / times
      .replaceAll(RegExp(r'[^a-z_:.-]+'), '_')
      .replaceAll(RegExp(r'_+'), '_');
  final area = route == null ? '' : clean(route.split('/').where((p) => p.isNotEmpty).take(1).join());
  final where = file != null ? '${clean(file.split('/').last)}${line ?? ''}' : clean(_short(message, 60));
  final fp = '${clean(kind)}:${clean(code)}:$area:$where';
  final out = fp.length > 120 ? fp.substring(0, 120) : fp;
  return out.length < 4 ? '$out----' : out;
}

/// Allows at most [max] attempts per key inside [window] (e.g. "retry a
/// failed load twice in 2 minutes"), so a recovery can never loop.
class RetryLimiter {
  final int max;
  final Duration window;
  final DateTime Function() _now;
  final Map<String, List<DateTime>> _hits = {};
  RetryLimiter({required this.max, required this.window, DateTime Function()? now}) : _now = now ?? DateTime.now;

  /// True (and counts it) when one more attempt is allowed for [key].
  bool tryAcquire(String key) {
    final now = _now();
    final list = _hits.putIfAbsent(key, () => <DateTime>[]);
    list.removeWhere((t) => now.difference(t) > window);
    if (list.length >= max) return false;
    list.add(now);
    if (_hits.length > 200) _hits.remove(_hits.keys.first);
    return true;
  }

  /// How many attempts were made for [key] in the current window.
  int attempts(String key) {
    final now = _now();
    return (_hits[key] ?? const <DateTime>[]).where((t) => now.difference(t) <= window).length;
  }
}

/// Backoff for attempt n (1, 2, …): 3 s, 10 s, 30 s (capped).
Duration backoffFor(int attempt) => switch (attempt) {
      <= 1 => const Duration(seconds: 3),
      2 => const Duration(seconds: 10),
      _ => const Duration(seconds: 30),
    };

/// Freeze watchdog: a periodic tick that arrives much later than planned
/// while the app is visible means the UI thread was blocked.
bool isFreeze(Duration expected, Duration actual, {Duration threshold = const Duration(seconds: 4)}) =>
    actual - expected >= threshold;

/// A realtime drop AutoFix reconnects by itself is not a problem to report
/// (owner, 10.12.2026, "A təsdiq": 78 records, every one "Avtomatik bərpa").
/// Such a report is held on the device: when the reconnect did not help —
/// the next drop finds no reconnect allowed any more — everything held goes
/// to Admin → AutoFix with its counts; a quiet [window] after the last drop
/// (= the reconnect limiter's window) means it recovered: forgotten.
class RealtimeHold {
  RealtimeHold({this.window = const Duration(minutes: 5), DateTime Function()? now}) : _now = now ?? DateTime.now;
  final Duration window;
  final DateTime Function() _now;
  final Map<String, Map<String, dynamic>> _held = {};
  DateTime? _last;

  int get length {
    _forgetIfQuiet();
    return _held.length;
  }

  /// Holds one recovered drop ([make] builds the report the first time).
  void hold(String fp, Map<String, dynamic> Function() make) {
    _forgetIfQuiet();
    final e = _held[fp];
    if (e != null) {
      e['count'] = (e['count'] as int) + 1;
      e['auto_fixed'] = (e['auto_fixed'] as int) + 1;
    } else {
      if (_held.length >= 30) _held.remove(_held.keys.first);
      _held[fp] = make();
    }
    _last = _now();
  }

  /// Everything still held (the reconnect did not help); emptied.
  List<Map<String, dynamic>> release() {
    _forgetIfQuiet();
    final out = _held.values.toList();
    _held.clear();
    return out;
  }

  void _forgetIfQuiet() {
    final last = _last;
    if (last != null && _now().difference(last) > window) _held.clear();
  }
}
