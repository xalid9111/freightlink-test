import 'dart:async';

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
}
