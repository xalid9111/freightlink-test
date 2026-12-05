import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A live list that never depends on realtime alone (owner, 13.11.2026: a
/// saved UTEP job and new messages did not show / made no sound when a
/// realtime message was late or lost): the realtime stream PLUS a plain
/// server read at once and every [every]. A realtime error never empties
/// the list; a failed read is simply tried again on the next tick.
Stream<List<T>> liveWithResync<T>(Ref ref, Stream<List<T>> Function() live, Future<List<T>> Function() read,
    {required Duration every}) {
  final out = StreamController<List<T>>();
  StreamSubscription<List<T>>? sub;
  var liveRevision = 0;
  var readInProgress = false;
  try {
    sub = live().listen((v) {
      liveRevision++;
      if (!out.isClosed) out.add(v);
    }, onError: (_) {});
  } catch (_) {}
  Future<void> reread() async {
    if (readInProgress || out.isClosed) return;
    readInProgress = true;
    final revisionAtStart = liveRevision;
    try {
      final rows = await read();
      // A response started before a live update can contain older rows.
      if (!out.isClosed && liveRevision == revisionAtStart) out.add(rows);
    } catch (_) {
      // Leave the current list in place and retry on the next tick.
    } finally {
      readInProgress = false;
    }
  }

  unawaited(reread());
  final timer = Timer.periodic(every, (_) => reread());
  ref.onDispose(() {
    timer.cancel();
    sub?.cancel();
    out.close();
  });
  return out.stream;
}
