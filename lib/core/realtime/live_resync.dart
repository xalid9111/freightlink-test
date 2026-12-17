import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A live list that never depends on realtime alone (owner, 13.11.2026: a
/// saved UTEP job and new messages did not show / made no sound when a
/// realtime message was late or lost): the realtime stream PLUS a plain
/// server read at once and every [every]. A realtime error never empties
/// the list; a failed read is simply tried again on the next tick.
///
/// [firstReadAfter] (owner, 05.12.2026: "eyni məlumat iki dəfə yüklənməsin";
/// measured: the received messages and the notices were read twice at the
/// same moment at start — Supabase's stream() reads the rows itself before
/// realtime connects): when given, the first plain read waits that long and
/// is skipped if the live stream has already answered; the periodic read is
/// unchanged. Without it the read goes at once, as before (UTEP lists).
/// The wait used by the received messages and the notices.
const kFirstResyncAfter = Duration(seconds: 3);

///
/// [keyOf] (owner, 17.12.2026, the iPhone meter: stops on Profil / Yüklər
/// every 20 s while messages 101 KB / notices 48 KB were read again): a
/// periodic read whose rows have the same keys as the list last given out
/// is not given out again — nothing changed, so nothing is rebuilt. Any
/// change (a new row, a read mark, an edit the key covers) goes out at once,
/// as before. Without [keyOf] every read goes out (UTEP lists, as before).
Stream<List<T>> liveWithResync<T>(Ref ref, Stream<List<T>> Function() live, Future<List<T>> Function() read,
    {required Duration every, Duration? firstReadAfter, String Function(T row)? keyOf}) {
  final out = StreamController<List<T>>();
  StreamSubscription<List<T>>? sub;
  var liveRevision = 0;
  var readInProgress = false;
  String? lastKey;
  String? keysOf(List<T> rows) => keyOf == null ? null : rows.map(keyOf).join('\u0001');
  try {
    sub = live().listen((v) {
      liveRevision++;
      lastKey = keysOf(v);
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
      if (!out.isClosed && liveRevision == revisionAtStart) {
        final key = keysOf(rows);
        if (key == null || key != lastKey) {
          lastKey = key;
          out.add(rows);
        }
      }
    } catch (_) {
      // Leave the current list in place and retry on the next tick.
    } finally {
      readInProgress = false;
    }
  }

  Timer? first;
  if (firstReadAfter == null) {
    unawaited(reread());
  } else {
    first = Timer(firstReadAfter, () {
      if (liveRevision == 0) unawaited(reread());
    });
  }
  final timer = Timer.periodic(every, (_) => reread());
  ref.onDispose(() {
    first?.cancel();
    timer.cancel();
    sub?.cancel();
    out.close();
  });
  return out.stream;
}
