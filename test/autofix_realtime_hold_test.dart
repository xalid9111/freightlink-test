// AutoFix of 10.12.2026 (owner, "A təsdiq"): realtime drops that AutoFix
// reconnects by itself are not reported; only a drop the reconnect did not
// help reaches Admin → AutoFix, with every held count.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/autofix/autofix_logic.dart';

Map<String, dynamic> rep(String fp) => {'fingerprint': fp, 'count': 1, 'auto_fixed': 1};

void main() {
  test('a recovered drop is held, never reported, forgotten after a quiet window', () {
    var now = DateTime(2026, 12, 10, 12);
    final h = RealtimeHold(now: () => now);
    h.hold('a', () => rep('a'));
    h.hold('a', () => rep('a'));
    expect(h.length, 1);
    now = now.add(const Duration(minutes: 6));
    expect(h.length, 0);
    expect(h.release(), isEmpty);
  });

  test('when the reconnect does not help, everything held comes out with its counts', () {
    var now = DateTime(2026, 12, 10, 12);
    final h = RealtimeHold(now: () => now);
    h.hold('a', () => rep('a'));
    now = now.add(const Duration(minutes: 1));
    h.hold('a', () => rep('a'));
    h.hold('b', () => rep('b'));
    final out = h.release();
    expect(out.length, 2);
    final a = out.firstWhere((e) => e['fingerprint'] == 'a');
    expect(a['count'], 2);
    expect(a['auto_fixed'], 2);
    expect(h.release(), isEmpty);
  });

  test('the four realtime messages of 10.12.2026 are realtime + recoverable', () {
    for (final t in [
      'RealtimeSubscribeException(status: channelError, details: RealtimeCloseEvent(code: 1000, reason: ))',
      'RealtimeSubscribeException(status: channelError, details: Exception: Token has expired 0 seconds ago)',
      'RealtimeSubscribeException(status: channelError, details: WebSocketChannelException: WebSocket connection failed.)',
      'RealtimeSubscribeException(status: channelError, details: null)',
    ]) {
      final i = classifyError('RealtimeSubscribeException', t, messaging: true);
      expect(i.kind, AutoFixKind.messaging, reason: t);
      expect(i.code, 'realtime', reason: t);
      expect(i.transient, isTrue, reason: t);
    }
  });

  test('AutoFix holds only reconnected realtime drops; a failed reconnect releases them', () {
    final s = File('lib/core/autofix/autofix.dart').readAsStringSync();
    expect(s, contains("final realtime = kind == AutoFixKind.messaging && classified.code == 'realtime';"));
    expect(s, contains('if (realtime && fixed) {\n        _realtimeHold.hold(fp, report);\n        return;'));
    expect(s, contains('for (final held in _realtimeHold.release())'));
  });
}
