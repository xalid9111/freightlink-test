import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/realtime/live_resync.dart';

void main() {
  testWidgets('a slow fallback read cannot overwrite a live update', (
    tester,
  ) async {
    final live = StreamController<List<int>>();
    final reads = <Completer<List<int>>>[];
    final received = <List<int>>[];
    final provider = Provider<Stream<List<int>>>((ref) {
      return liveWithResync(
        ref,
        () => live.stream,
        () {
          final read = Completer<List<int>>();
          reads.add(read);
          return read.future;
        },
        every: const Duration(seconds: 20),
      );
    });
    final container = ProviderContainer();
    final subscription = container.read(provider).listen(received.add);
    try {
      expect(reads, hasLength(1));
      live.add([2]);
      await tester.pump();
      await tester.pump(const Duration(seconds: 20));
      expect(reads, hasLength(1), reason: 'one fallback read at a time');

      reads.first.complete([1]);
      await tester.pump();
      expect(received, [[2]]);

      live.addError(StateError('connection lost'));
      await tester.pump(const Duration(seconds: 20));
      expect(reads, hasLength(2));
      reads.last.complete([3]);
      await tester.pump();
      expect(received, [[2], [3]]);
    } finally {
      container.dispose();
      unawaited(subscription.cancel());
      unawaited(live.close());
      await tester.pump();
    }
  });

  // Owner, 17.12.2026 (iPhone meter: stops every 20 s on Profil / Yüklər while
  // messages 101 KB / notices 48 KB were read again): a read that brings the
  // same rows goes out no more; a changed one still goes out at once.
  testWidgets('an unchanged periodic read is not given out again; a changed one is', (tester) async {
    final live = StreamController<List<String>>();
    var next = <String>['a:unread'];
    final received = <List<String>>[];
    final provider = Provider<Stream<List<String>>>((ref) => liveWithResync(
          ref,
          () => live.stream,
          () async => List.of(next),
          every: const Duration(seconds: 20),
          keyOf: (r) => r,
        ));
    final container = ProviderContainer();
    final sub = container.read(provider).listen(received.add);
    try {
      await tester.pump();
      expect(received, [['a:unread']], reason: 'the first read goes out');
      await tester.pump(const Duration(seconds: 20));
      await tester.pump(const Duration(seconds: 20));
      expect(received, hasLength(1), reason: 'same rows twice: nothing rebuilt');
      next = ['a:read'];
      await tester.pump(const Duration(seconds: 20));
      expect(received.last, ['a:read'], reason: 'a read mark goes out at once');
      live.add(['a:read', 'b:unread']);
      await tester.pump();
      expect(received.last, ['a:read', 'b:unread']);
      next = ['a:read', 'b:unread'];
      await tester.pump(const Duration(seconds: 20));
      expect(received, hasLength(3), reason: 'the read equals what realtime gave');
    } finally {
      container.dispose();
      unawaited(sub.cancel());
      unawaited(live.close());
      await tester.pump();
    }
  });

  test('wired: received messages and notices skip unchanged reads by their own keys', () {
    final chat = File('lib/features/chat/presentation/providers/chat_providers.dart').readAsStringSync();
    expect(chat, contains('keyOf: receivedMessageKey'));
    final notices = File('lib/features/notices/notices.dart').readAsStringSync();
    expect(notices, contains('keyOf: noticeKey'));
  });
}
