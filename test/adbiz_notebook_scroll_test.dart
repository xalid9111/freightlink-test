// UTEP Reklam's notebook must not jump while scrolling (owner's screen
// recording, 24.12.2026): the tall day panel stays built when it leaves the
// screen, so its height and the page's place never change under the finger.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/core/localization/locale_controller.dart';
import 'package:freightlink/features/adbiz/data/adbiz_repository.dart';
import 'package:freightlink/features/adbiz/domain/adbiz_models.dart';
import 'package:freightlink/features/adbiz/presentation/adbiz_notebook_screen.dart';
import 'package:freightlink/features/adbiz/presentation/adbiz_providers.dart';
import 'package:freightlink/features/auth/presentation/providers/auth_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Repo implements AdbizRepository {
  @override
  Future<void> sweep() async {}
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

final _today = bakuToday();

/// The server's answer comes a moment later, as on a phone.
Stream<List<T>> _late<T>(List<T> v) async* {
  await Future<void>.delayed(const Duration(milliseconds: 250));
  yield v;
}

/// The days list is given out again and again (the 20 s re-read, sped up).
Stream<List<AdbizDay>> _days() async* {
  while (true) {
    yield [
      for (var i = 0; i < 34; i++)
        AdbizDay(id: 'd$i', companyId: 'c', userId: 'w', workDate: _today.subtract(Duration(days: i)), status: 'closed', target: 235),
    ];
    await Future<void>.delayed(const Duration(milliseconds: 330));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('down into the earlier days and back up: the page follows the finger, no jump', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [
        currentUserIdProvider.overrideWithValue('boss'),
        stringsProvider.overrideWithValue(const AppStrings({})),
        adbizRepositoryProvider.overrideWithValue(_Repo()),
        adbizMeProvider.overrideWith((ref) async => null),
        adbizUserDebtsProvider.overrideWith((ref, id) => _late([
              for (var i = 0; i < 4; i++) AdbizDebt(id: 'b$i', companyId: 'c', userId: 'w', title: 'B$i', amount: 100, createdAt: _today),
            ])),
        adbizDaysProvider('w').overrideWith((ref) => _days()),
        adbizEntriesProvider('d0').overrideWith((ref) =>
            _late([for (var i = 0; i < 6; i++) AdbizEntry(id: 'e$i', dayId: 'd0', title: 'J$i', amount: 30, createdAt: _today)])),
        adbizDayExpensesProvider('d0').overrideWith(
            (ref) => _late([for (var i = 0; i < 2; i++) AdbizExpense(id: 'x$i', title: 'X$i', spentOn: _today, amount: 450)])),
        adbizCompaniesProvider.overrideWith(
            (ref) async => const [AdbizCompany(id: 'c', name: 'UTEP Reklam', dailyTarget: 235, v113: true)]),
        adbizMemberTaskProvider('w').overrideWith((ref) async => null),
      ],
      // The iPhone's bounce (Android's stretch at the ends bends the picture).
      child: MaterialApp(
          theme: ThemeData(platform: TargetPlatform.iOS), home: const AdbizNotebookScreen(userId: 'w', userName: 'W')),
    ));
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }

    final panel = find.byType(AdbizDayPanel, skipOffstage: false);
    final pos = t.state<ScrollableState>(find.byType(Scrollable).first).position;
    final height = t.getSize(panel).height;
    final max = pos.maxScrollExtent;
    expect(height, greaterThan(844), reason: 'a day taller than the screen');
    // Where the page really stands: the panel's top + the scrolled distance.
    final zero = t.getTopLeft(panel).dy + pos.pixels;

    Future<void> swipe(double dy, double v) async {
      await t.flingFrom(const Offset(190, 420), Offset(0, dy), v);
      for (var i = 0; i < 40; i++) {
        await t.pump(const Duration(milliseconds: 16));
        expect(panel, findsOneWidget, reason: 'the day panel stays built off screen');
        expect(t.getSize(panel).height, height, reason: 'never rebuilt without its rasxod');
        expect(pos.maxScrollExtent, max);
        expect(t.getTopLeft(panel).dy + pos.pixels, moreOrLessEquals(zero, epsilon: 0.5));
      }
    }

    for (final (dy, v, n) in [(-250.0, 3500.0, 5), (200.0, 1200.0, 6), (-250.0, 2500.0, 4), (250.0, 3500.0, 5)]) {
      for (var i = 0; i < n; i++) {
        await swipe(dy, v);
      }
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  });
}
