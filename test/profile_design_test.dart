// Profil on the phone's design (owner's pictures, 14.12.2026): the orange
// "Profil" with ☀ / ☾, 🔔 and ❤️; picture + name / role pills + cover box;
// "Bəyənmə" only for admins (no value yet — nothing made up); the verified
// pill (not verified: "Təsdiq et, daha çox tanın" + "Abunə 20 AZN", the
// same payment); entries as a round icon over a capsule; BAŞ ADMİN and the
// account group with small rows. Every old entry stays; sub-pages and the
// computer unchanged.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/core/router/side_rail_nav.dart';
import 'package:freightlink/features/auth/presentation/profile_design.dart';
import 'package:freightlink/features/auth/presentation/profile_screen.dart' show kTextSizePickerWidth;
import 'package:freightlink/core/widgets/text_size_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

String src(String p) => File(p).readAsStringSync();
AppStrings lang(String l) => AppStrings(Map<String, String>.from(jsonDecode(src('assets/i18n/$l.json')) as Map));

void main() {
  test('only the Profil page is drawn to the design; its sub-pages keep their look', () {
    expect(railDesigned(4, '/profile'), isTrue);
    expect(railDesigned(4, '/profile/personal'), isFalse);
    expect(railDesigned(4, '/profile/activity'), isFalse);
    expect(railDesigned(4, '/profile/adbiz'), isFalse);
  });

  for (final l in ['az', 'tr', 'en', 'ru', 'ka', 'zh']) {
    for (final scale in [1.0, 1.25]) {
      testWidgets('rows, groups and pills $l × $scale on 320 pt: no overflow, taps work', (t) async {
        final s = lang(l);
        final taps = <String>[];
        await t.pumpWidget(MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(size: const Size(320, 1400), textScaler: TextScaler.linear(scale)),
            child: Scaffold(
              body: SingleChildScrollView(
                child: SizedBox(
                  width: 244, // 320 − the rail − margins
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    ProfileDesignPill(text: s.t('role_label_admin')),
                    ProfileLikesPreview(s: s),
                    ProfileDesignRow(
                      key: const ValueKey('row'),
                      icon: Icons.person,
                      iconColor: Colors.orange,
                      title: s.t('pf_personal'),
                      subtitle: s.t('pf_personal_sub'),
                      badge: 3,
                      onTap: () => taps.add('row'),
                    ),
                    ProfileDesignGroup(icon: Icons.settings, iconColor: Colors.grey, title: s.t('pf_head_admin_short'), children: [
                      ProfileDesignSmallRow(
                        key: const ValueKey('small'),
                        icon: Icons.admin_panel_settings_outlined,
                        iconColor: Colors.orange,
                        title: s.t('admin_panel_title'),
                        badge: 2,
                        onTap: () => taps.add('small'),
                      ),
                    ]),
                  ]),
                ),
              ),
            ),
          ),
        ));
        expect(t.takeException(), isNull);
        await t.tap(find.byKey(const ValueKey('row')));
        await t.tap(find.byKey(const ValueKey('small')));
        expect(taps, ['row', 'small']);
        expect(find.byKey(const ValueKey('pf-badge')), findsNWidgets(2));
        // No star is filled: there are no likes yet.
        final stars = t.widgetList<Icon>(find.descendant(of: find.byKey(const ValueKey('pf-likes-preview')), matching: find.byType(Icon)));
        expect(stars.length, 5);
      });
    }
  }

  // The real font at the five text sizes (the Mesajlar preview showed a
  // 2 pt overflow only with it).
  for (final sc in [0.9, 1.0, 1.08, 1.15, 1.25]) {
    testWidgets('ProfileDesignRow real font, text size $sc: no overflow', (t) async {
      final f = FontLoader('FreightLinkSans');
      f.addFont(Future.value(ByteData.view(File('assets/fonts/FreightLinkSans-Regular.ttf').readAsBytesSync().buffer)));
      await f.load();
      final s = lang('az');
      await t.pumpWidget(MaterialApp(
          theme: ThemeData(fontFamily: 'FreightLinkSans'),
          home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(sc)),
              child: Scaffold(
                  body: Center(
                      child: SizedBox(
                          width: 300,
                          child: ProfileDesignRow(
                              icon: Icons.person,
                              iconColor: Colors.orange,
                              title: s.t('pf_personal'),
                              subtitle: s.t('pf_personal_sub'),
                              onTap: () {})))))));
      expect(t.takeException(), isNull);
    });
  }

  // The text size picker needs ~270 pt; in the indented group on a 320 pt
  // phone it has ~164 — scaled down whole, never cut (preview, 14.12.2026).
  for (final w in [164.0, 258.0]) {
    testWidgets('text size picker in the design at $w pt, real font: no overflow', (t) async {
      final f = FontLoader('FreightLinkSans');
      f.addFont(Future.value(ByteData.view(File('assets/fonts/FreightLinkSans-Regular.ttf').readAsBytesSync().buffer)));
      await f.load();
      await t.pumpWidget(ProviderScope(
          child: MaterialApp(
              theme: ThemeData(fontFamily: 'FreightLinkSans'),
              home: Scaffold(
                  body: SizedBox(
                      width: w,
                      child: LayoutBuilder(
                          builder: (context, c) => c.maxWidth >= kTextSizePickerWidth
                              ? const TextSizePicker()
                              : FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: const SizedBox(width: kTextSizePickerWidth, child: TextSizePicker()))))))));
      await t.pump();
      expect(t.takeException(), isNull);
    });
  }
  test('the design page scales the text size picker the same way', () {
    expect(src('lib/features/auth/presentation/profile_screen.dart'),
        contains('child: const SizedBox(width: kTextSizePickerWidth, child: TextSizePicker()),'));
  });

  test('wired: every classic entry is on the design page too; likes only for admins; same payment', () {
    final p = src('lib/features/auth/presentation/profile_screen.dart');
    final body = p.substring(p.indexOf('Widget _designBody('), p.indexOf('class AdbizProfileEntry'));
    for (final k in [
      'pf-personal',
      'pf-activity',
      'pf-tirpark',
      'pf-bookings',
      'AdbizProfileEntry(design: true)',
      '_HeadAdminCard(strings: strings, design: true)',
      'profile-text-size',
      'TextSizePicker()',
      'pf-feedback',
      'pf-settings',
      'confirmSignOut(context, strings)',
    ]) {
      expect(body, contains(k), reason: k);
    }
    expect(body, contains('showLikes: isAdmin'));
    expect(p, contains('final design = RailDesign.of(context) && rail > 0;'));
    expect(p, contains('if (design) return _designBody('));
    // The classic page is still there for the computer.
    expect(p, contains("_GroupTitle(icon: Icons.settings, title: strings.t('pf_account_group'))"));
    // The head admin's rows: finance only for the finance owner.
    final admin = p.substring(p.indexOf('class _HeadAdminCard'));
    expect(admin.substring(0, admin.indexOf('return Container(')), contains('isFinanceAdminProvider'));
    // The verified pill uses the existing payment (_activate).
    final v = src('lib/features/verified/verified_account.dart');
    final pill = v.substring(v.indexOf('Widget _designPill('));
    expect(pill.substring(0, pill.indexOf('Widget _pill(')), contains('onTap: _busy ? null : _activate'));
    expect(pill.substring(0, pill.indexOf('Widget _pill(')), contains('if (plan != null)'), reason: 'no made-up price');
    // ☀ / ☾ = the Ayarlar choice.
    expect(src('lib/features/auth/presentation/profile_design.dart'), contains('chooseTheme(day: forDay)'));
  });
}
