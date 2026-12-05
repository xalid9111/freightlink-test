// Pages load each thing once (owner, 05.12.2026: "eyni məlumat iki dəfə
// yüklənməsin"). Measured with the app against a mock server: at start the
// group messages, the received messages and the notices were read twice.
import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/realtime/live_resync.dart';
import 'package:freightlink/core/utils/keep_for.dart';
import 'package:freightlink/features/chat/presentation/providers/group_providers.dart';
import 'package:freightlink/models/group_models.dart';

void main() {
  test('group messages wait for the memberships (no read while they load)', () {
    expect(groupCountOrWaiting(const AsyncLoading<List<GroupMember>>()), isNull);
    expect(groupCountOrWaiting(const AsyncData<List<GroupMember>>([])), 0);
    expect(groupCountOrWaiting(const AsyncError<List<GroupMember>>('x', StackTrace.empty)), 0);
  });

  Future<List<int>> runFor(WidgetTester tester, {required bool liveAnswers, Duration? wait}) async {
    final live = StreamController<List<int>>();
    var reads = 0;
    final p = Provider<Stream<List<int>>>((ref) => liveWithResync(ref, () => live.stream, () async {
          reads++;
          return [9];
        }, every: const Duration(seconds: 20), firstReadAfter: wait));
    final c = ProviderContainer();
    final got = <List<int>>[];
    final sub = c.read(p).listen(got.add);
    if (liveAnswers) live.add([1]);
    await tester.pump(const Duration(seconds: 4));
    unawaited(sub.cancel());
    c.dispose();
    unawaited(live.close());
    return [reads, got.length];
  }

  testWidgets('messages / notices: no second read when the live list already answered', (tester) async {
    expect((await runFor(tester, liveAnswers: true, wait: kFirstResyncAfter))[0], 0);
  });

  testWidgets('messages / notices: the server is still read when realtime says nothing', (tester) async {
    final r = await runFor(tester, liveAnswers: false, wait: kFirstResyncAfter);
    expect(r[0], 1);
    expect(r[1], 1, reason: 'the list still comes');
  });

  testWidgets('UTEP lists (no wait given) still read at once, as before', (tester) async {
    expect((await runFor(tester, liveAnswers: true))[0], 1);
  });

  test('the received messages and the notices use the wait', () {
    for (final f in ['lib/features/chat/presentation/providers/chat_providers.dart', 'lib/features/notices/notices.dart']) {
      expect(File(f).readAsStringSync(), contains('firstReadAfter: kFirstResyncAfter'), reason: f);
    }
  });

  testWidgets('TIR Bazarı lists: back within 2 min = no new request; later, or invalidated = read again', (tester) async {
    var reads = 0;
    final p = FutureProvider.autoDispose<int>((ref) async {
      keepFor(ref, kKeepListsFor);
      return ++reads;
    });
    final c = ProviderContainer();
    var sub = c.listen(p, (_, __) {});
    await tester.pump();
    sub.close(); // the tabs leave the screen (visitor → login page)
    await tester.pump(const Duration(seconds: 30));
    sub = c.listen(p, (_, __) {});
    await tester.pump();
    expect(reads, 1, reason: 'came back in time: nothing asked again');
    sub.close();
    await tester.pump(const Duration(minutes: 3));
    sub = c.listen(p, (_, __) {});
    await tester.pump();
    expect(reads, 2, reason: 'after 2 minutes it is read again');
    c.invalidate(p);
    c.read(p);
    await tester.pump();
    expect(reads, 3, reason: 'a refresh / new ad still reads again');
    sub.close();
    await tester.pump(const Duration(minutes: 3));
    c.dispose();
  });

  test('the four TIR Bazarı lists use it', () {
    final m = File('lib/features/market/presentation/market_providers.dart').readAsStringSync();
    for (final n in ['marketFeedProvider', 'marketVipQueueProvider', 'marketPremiumQueueProvider']) {
      final i = m.indexOf('final $n');
      expect(m.substring(i, i + 200), contains('keepFor(ref, kKeepListsFor)'), reason: n);
    }
    final pc = File('lib/features/promo/promo_cross.dart').readAsStringSync();
    final i = pc.indexOf('final promoCrossProvider');
    expect(pc.substring(i, i + 200), contains('keepFor(ref, kKeepListsFor)'));
  });
}
