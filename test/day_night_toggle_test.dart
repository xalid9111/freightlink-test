// Gecə / gündüz on the Profil header (owner's picture, 17.12.2026: "gecə
// gündüz düyməsini bura yerləşdir. Ayarlarda olması tapılmasını
// çətinləşdirir"): left of the bell; by day the orange capsule with the sun
// and the knob on the right, at night the dark one with the moon; a tap
// saves the other mode like Ayarlar (chooseTheme).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/core/theme/app_theme.dart';
import 'package:freightlink/core/theme/theme_mode.dart';
import 'package:freightlink/core/widgets/day_night_toggle.dart';
import 'package:shared_preferences/shared_preferences.dart';

const s = AppStrings({'desk_light_mode': 'Ağ rejim', 'desk_dark_mode': 'Qara rejim'});

Future<void> pump(WidgetTester t) =>
    t.pumpWidget(const MaterialApp(home: Scaffold(body: Center(child: DayNightToggle(strings: s)))));

void main() {
  tearDown(() => AppColors.use(AppPalette.dark));

  testWidgets('night: the moon, the knob on the left; a tap saves day', (t) async {
    SharedPreferences.setMockInitialValues({});
    AppColors.use(AppPalette.dark);
    await pump(t);
    expect(find.byKey(const ValueKey('dn-moon')), findsOneWidget);
    expect(find.byTooltip('Qara rejim'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('profile-day-night')));
    await t.pump(const Duration(milliseconds: 250));
    await t.pumpAndSettle();
    expect((await SharedPreferences.getInstance()).getString(kThemeModeKey), kThemeDay);
  });

  testWidgets('day: the orange capsule with the sun, the knob on the right; a tap saves night', (t) async {
    SharedPreferences.setMockInitialValues({kThemeModeKey: kThemeDay});
    AppColors.use(AppPalette.light);
    await pump(t);
    expect(find.byKey(const ValueKey('dn-sun')), findsOneWidget);
    final capsule = t.widget<AnimatedContainer>(find.byType(AnimatedContainer));
    expect((capsule.decoration! as BoxDecoration).color, AppColors.accentFill);
    final knob = t.widgetList<AnimatedAlign>(find.byType(AnimatedAlign)).last;
    expect(knob.alignment, Alignment.centerRight);
    await t.tap(find.byKey(const ValueKey('profile-day-night')));
    await t.pump(const Duration(milliseconds: 250));
    await t.pumpAndSettle();
    expect((await SharedPreferences.getInstance()).getString(kThemeModeKey), kThemeNight);
  });

  test('wired: on the Profil header left of the bell; Ayarlar keeps its choice', () {
    final p = File('lib/features/auth/presentation/profile_screen.dart').readAsStringSync();
    final toggle = p.indexOf('DayNightToggle(strings: strings)');
    expect(toggle, greaterThan(0));
    expect(toggle, lessThan(p.indexOf('NoticeBell(', toggle)));
    expect(File('lib/features/auth/presentation/settings_screen.dart').readAsStringSync(),
        contains('chooseTheme(day: v.first)'));
  });
}
