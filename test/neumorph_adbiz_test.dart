// Neumorf in UTEP Reklam and "Şəxsi məlumatlarım" (owner, 30.11.2026: "Neuro
// reklam bölməsinə tətbiq olunmayıb. Tətbiq et. Və digər göstərdiyim
// səhifələr"): with Neumorf on, the module's teal glass follows the Neumorf
// palette and its panels / cards are raised, the Gün · Ay · İl track and the
// three chips pressed in; with it off everything stays exactly as it was.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/theme/app_theme.dart';
import 'package:freightlink/core/widgets/neu_surface.dart';
import 'package:freightlink/features/adbiz/domain/adbiz_models.dart';
import 'package:freightlink/features/adbiz/presentation/adbiz_company_screen.dart';
import 'package:freightlink/features/adbiz/presentation/adbiz_widgets.dart';

BoxDecoration _deco(WidgetTester t, Finder f) =>
    t.widgetList<Container>(find.descendant(of: f, matching: find.byType(Container))).first.decoration! as BoxDecoration;

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: child)));

void main() {
  tearDown(() => AppColors.use(AppPalette.dark));

  test('the UTEP colours follow the Neumorf palette; the classic keeps its teal', () {
    AppColors.use(AppPalette.dark);
    expect(AppColors.adbBg, const Color(0xFF061416));
    expect(AppColors.adbTeal, const Color(0xFF1FC7B4));
    expect(AppColors.adbPanel, const Color(0xFF0C2225));
    for (final p in [AppPalette.neuDark, AppPalette.neuLight]) {
      AppColors.use(p);
      expect(AppColors.adbBg, AppColors.background);
      expect(AppColors.adbBgGlow, AppColors.background);
      expect(AppColors.adbPanel, AppColors.card);
      expect(AppColors.adbTeal, AppColors.accent);
      expect(AppColors.adbText, AppColors.text);
      // The money colours keep their meaning.
      expect(AppColors.adbIncome, isNot(AppColors.accent));
    }
  });

  testWidgets('Neumorf: AdbizGlass, AdbizCard and the list cards are raised', (t) async {
    AppColors.use(AppPalette.neuDark);
    await t.pumpWidget(_app(Column(children: [
      const AdbizGlass(key: ValueKey('g'), child: Text('a')),
      const AdbizCard(key: ValueKey('c'), child: Text('b')),
      AdbizListCard(child: ListTile(title: const Text('Neuro Reklam'), onTap: () {})),
      AdbizPeriodTile(key: const ValueKey('tile'), title: 'Yanvar', sum: const AdbizPeriodSum(1, 5784, -215), onTap: () {}),
    ])));
    expect(_deco(t, find.byKey(const ValueKey('g'))).boxShadow, isNotEmpty);
    expect(_deco(t, find.byKey(const ValueKey('c'))).border, isA<NeuRimBorder>());
    expect(find.byKey(const ValueKey('adb-neu-card')), findsOneWidget);
    expect(find.byType(Card), findsNothing);
    final ink = t.widget<Ink>(find.descendant(of: find.byKey(const ValueKey('tile')), matching: find.byType(Ink)));
    expect((ink.decoration! as BoxDecoration).boxShadow, isNotEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets('classic: the same widgets as before (Card, teal glass, no Neumorf shadows)', (t) async {
    AppColors.use(AppPalette.dark);
    await t.pumpWidget(_app(Column(children: [
      const AdbizGlass(key: ValueKey('g'), child: Text('a')),
      const AdbizCard(key: ValueKey('c'), child: Text('b')),
      AdbizListCard(child: ListTile(title: const Text('Neuro Reklam'), onTap: () {})),
    ])));
    final g = _deco(t, find.byKey(const ValueKey('g')));
    expect(g.boxShadow, isNull);
    expect(g.gradient, isNotNull);
    expect(_deco(t, find.byKey(const ValueKey('c'))).border, isA<Border>());
    expect(_deco(t, find.byKey(const ValueKey('c'))).border, isNot(isA<NeuRimBorder>()));
    expect(find.byType(Card), findsOneWidget);
    expect(find.byKey(const ValueKey('adb-neu-card')), findsNothing);
  });

  test('"Şəxsi məlumatlarım": the card raised, its rows pressed in (Neumorf only)', () {
    final src = File('lib/features/auth/presentation/profile_screen.dart').readAsStringSync();
    expect(src, contains('neuInsetDecoration(radius: 16)'));
    expect(src, contains('? neuRaisedDecoration(radius: 20)'));
    expect(RegExp(r'_personalRowBox\(').allMatches(src).length, greaterThanOrEqualTo(6));
  });
}
