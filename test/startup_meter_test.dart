import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/perf/net_log.dart';
import 'package:freightlink/core/perf/startup_meter.dart';

/// Açılış ölçən (owner, 07.12.2026): times each step of the start on the
/// device and writes only a slow start into AutoFix.
void main() {
  test('slow = first screen after 2.5 s or first cards after 4 s; nothing measured = not slow', () {
    expect(startupSlow(), isFalse);
    expect(startupSlow(frame: 2400, cards: 3900), isFalse);
    expect(startupSlow(frame: 2600), isTrue);
    expect(startupSlow(frame: 1800, cards: 4200), isTrue);
  });

  test('the report names every step, the page files and the slowest answers', () {
    final d = startupDetail(
      {'dart': 1500, 'runApp': 2600, 'frame': 2900, 'cards': 4100},
      {'html': '200ms/9KB', 'js': '900ms/0KB', 'wasm': '1300ms/0KB', 'standalone': 1},
      'rpc/cargo_feed_page:3KB:900ms',
    );
    expect(d, 'frame=2900ms cards=4100ms | dart=1500ms runApp=2600ms | html=200ms/9KB js=900ms/0KB wasm=1300ms/0KB standalone=1 | net=rpc/cargo_feed_page:3KB:900ms');
    expect(startupDetail(const {}, const {}, '-'), 'frame=- cards=- | dart=- runApp=- | - | net=-');
    // The kept first-screen picture, when it showed (owner, 08.12.2026).
    expect(startupDetail(const {'frame': 2600, 'cards': 2900, 'shot': 600}, const {}, '-'),
        'frame=2600ms cards=2900ms shot=600ms | dart=- runApp=- | - | net=-');
  });

  test('the slowest server answers first', () {
    NetLog.clear();
    final t = DateTime.now();
    NetLog.add(NetEntry('a', 100, 200, t));
    NetLog.add(NetEntry('b', 1, 900, t));
    NetLog.add(NetEntry('c', 50, 400, t));
    NetLog.add(NetEntry('old', 1, 5000, t.subtract(const Duration(minutes: 1))));
    expect([for (final e in NetLog.slowestSince(t, max: 2)) e.name], ['b', 'c']);
    NetLog.clear();
  });

  test('wired: dart / runApp / first screen in main, first card on Yüklər', () {
    final main = File('lib/main.dart').readAsStringSync();
    expect(main, contains("StartupMeter.mark('dart');"));
    expect(main.indexOf("StartupMeter.mark('runApp');"), lessThan(main.indexOf('runApp(\n')));
    expect(main, contains("hideStartupSplash();\n    StartupMeter.mark('frame');"));
    final loads = File('lib/features/cargo/presentation/cargo_marketplace_screen.dart').readAsStringSync();
    // The first card also tells the start-up picture to go (owner, 08.12.2026).
    expect(loads, contains("if (i == 0) {\n              StartupMeter.mark('cards');"));
  });
}
