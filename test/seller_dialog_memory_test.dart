// TIR Bazarı "Satış fəaliyyətini aktivləşdirin" (owner, 30.11.2026: "hər
// dəfə bu bildiriş gəlməsin, bir dəfə seçildikdən sonra yaddaşda qalsın"):
// a tap before the server answered read the still-empty activities and asked
// again on every visit. Now: the device remembers "Satış on" per account and
// otherwise the server's answer is awaited; only a real "off" asks.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/features/auth/data/activities_repository.dart';
import 'package:freightlink/features/auth/domain/activities.dart';
import 'package:freightlink/features/market/presentation/market_home_screen.dart' show sellerDialogNeeded;
import 'package:shared_preferences/shared_preferences.dart';

/// Answers `mine` when [answer] completes; `save` returns what it was given.
class _Repo implements ActivitiesRepository {
  _Repo(this.answer);
  final Completer<Set<Activity>> answer;
  @override
  Future<Set<Activity>> mine(String uid) => answer.future;
  @override
  Future<Set<Activity>> save(Set<Activity> a) async => a;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Satış already on, server slow: no dialog (waits for the answer)', () async {
    final answer = Completer<Set<Activity>>();
    final c = MyActivitiesController(_Repo(answer), 'u1');
    expect(c.state.isLoading, isTrue);
    final ask = sellerDialogNeeded(c, c.state, 'u1');
    answer.complete({Activity.seller});
    expect(await ask, isFalse);
  });

  test('Satış really off: the dialog is shown', () async {
    final answer = Completer<Set<Activity>>()..complete({Activity.carrier});
    final c = MyActivitiesController(_Repo(answer), 'u1');
    await Future<void>.delayed(Duration.zero);
    expect(await sellerDialogNeeded(c, c.state, 'u1'), isTrue);
  });

  test('once turned on it is remembered on the device for the next visit', () async {
    final first = Completer<Set<Activity>>()..complete(<Activity>{});
    final c1 = MyActivitiesController(_Repo(first), 'u1');
    await Future<void>.delayed(Duration.zero);
    await c1.enable(Activity.seller);
    await Future<void>.delayed(Duration.zero);
    expect(await SellerMemory.isOn('u1'), isTrue);

    // Next visit: the server has not answered yet — the form opens at once.
    final never = Completer<Set<Activity>>();
    final c2 = MyActivitiesController(_Repo(never), 'u1');
    expect(await sellerDialogNeeded(c2, c2.state, 'u1'), isFalse);
    // Another account on the same device is not taken for it.
    final c3 = MyActivitiesController(_Repo(Completer<Set<Activity>>()..complete(<Activity>{})), 'u2');
    await Future<void>.delayed(Duration.zero);
    expect(await sellerDialogNeeded(c3, c3.state, 'u2'), isTrue);
  });

  test('Satış turned off in Profil: the memory follows and it asks again', () async {
    SharedPreferences.setMockInitialValues({'act_seller_on_u1': true});
    final answer = Completer<Set<Activity>>()..complete({Activity.seller});
    final c = MyActivitiesController(_Repo(answer), 'u1');
    await Future<void>.delayed(Duration.zero);
    await c.toggle(Activity.seller); // off
    await Future<void>.delayed(Duration.zero);
    expect(await SellerMemory.isOn('u1'), isFalse);
    expect(await sellerDialogNeeded(c, c.state, 'u1'), isTrue);
  });

  test('the server cannot be read and nothing remembered: asks (as before)', () async {
    final c = MyActivitiesController(_Repo(Completer<Set<Activity>>()), 'u1');
    final ask = await sellerDialogNeeded(c, c.state, 'u1').timeout(const Duration(seconds: 10));
    expect(ask, isTrue);
  });
}
