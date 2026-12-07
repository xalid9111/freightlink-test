// Speed meter 2 (owner, 07.12.2026, option A): slow scrolls and slow taps
// say why, where and what happened; the admin sees the slow pages first.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/autofix/autofix.dart';
import 'package:freightlink/core/perf/net_log.dart';
import 'package:freightlink/core/perf/perf_report.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:freightlink/core/perf/scroll_perf.dart';
import 'package:freightlink/features/admin/presentation/admin_autofix_page.dart';

void main() {
  test('the cause: code, drawing or other work', () {
    expect(perfCause(worstGapMs: 200, buildMs: 150, rasterMs: 20), 'build');
    expect(perfCause(worstGapMs: 200, buildMs: 20, rasterMs: 160), 'raster');
    expect(perfCause(worstGapMs: 400, buildMs: 20, rasterMs: 30), 'other');
    expect(perfCauseLabel('raster'), contains('çəkmə'));
    expect(perfCauseLabel(null), 'məlum deyil');
  });

  test('place in the list, events, device', () {
    expect(perfPlace(1600, 30400, 800), '2.0/39');
    expect(perfPlace(0, 0, 0), '-');
    expect(perfEvents(['↓ yeni yüklər +20', '↓ yeni yüklər +20', '✖ messaging realtime (provider)']),
        '↓_yeni_yüklər_+20|✖_messaging_realtime_(provider)');
    expect(perfEvents(const []), '-');
    expect(perfDevice('Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X)'), 'iPhone · iOS 18.7');
    expect(perfDevice('Mozilla/5.0 (Linux; Android 10; K)'), 'Android 10');
  });

  test('AutoFix rows → pages, the worst first; old reports still read', () {
    final rows = [
      {'message': 'Boom', 'route': '/cargo', 'count': 99},
      {
        'message': '$kScrollReportTitle\nfps=25.5 worst=202ms missed=18 frames=14 screen=375x768@3',
        'route': '/profile',
        'count': 17,
        'users': 9,
        'user_agent': 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X)',
      },
      {
        'message': '$kScrollReportTitle\nfps=20.1 worst=551ms missed=56 frames=29 cause=raster b=8ms r=60ms '
            'pos=3.2/40 speed=1800px/s img=2 events=-',
        'route': '/market',
        'count': 8,
        'users': 3,
      },
      {
        'message': '$kTapReportTitle\ndelay=420ms target=cargo-row-1 at=10,20 cause=build b=300ms r=20ms',
        'route': '/market',
        'count': 2,
        'users': 1,
      },
    ];
    final pages = perfSummary(rows);
    expect(pages.map((p) => p.route), ['/profile', '/market']);
    expect(pages.first.rows.single.cause, isNull);
    final market = pages.last;
    expect(market.count, 10);
    final scroll = market.rows.firstWhere((r) => !r.tap);
    expect(scroll.fps, 20.1);
    expect(scroll.worstMs, 551);
    expect(scroll.cause, 'raster');
    expect(scroll.place, '3.2/40');
    final tap = market.rows.firstWhere((r) => r.tap);
    expect(tap.worstMs, 420);
    expect(tap.target, 'cargo-row-1');
  });

  test('AutoFix: the steps written during a scroll', () {
    final a = AutoFix.instance;
    final start = a.crumbTotal;
    a.breadcrumb('↓ yeni elanlar +20');
    a.breadcrumb('✖ messaging realtime');
    expect(a.crumbsSince(start), ['↓ yeni elanlar +20', '✖ messaging realtime']);
    expect(a.crumbsSince(a.crumbTotal), isEmpty);
  });

  testWidgets('the tapped widget is found through the hit test', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Stack(children: [
        const Offstage(child: SizedBox.expand(key: ValueKey('hidden-page'))),
        Center(
          child: SizedBox(
            key: const ValueKey('outer'),
            width: 200,
            height: 200,
            child: ColoredBox(
              color: Colors.transparent,
              child: Center(
                  child: ElevatedButton(key: const ValueKey('row-heart'), onPressed: () {}, child: const Text('x'))),
            ),
          ),
        ),
      ]),
    ));
    final view = tester.view.viewId;
    expect(tappedKey(tester.getCenter(find.byKey(const ValueKey('row-heart'))), view), 'row-heart');
    expect(tappedKey(tester.getTopLeft(find.byKey(const ValueKey('outer'))) + const Offset(2, 2), view), 'outer');
    expect(tappedKey(const Offset(1, 1), view), '-');
  });

  testWidgets('the admin card: slow pages first, nothing → a calm note', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: PerfSummaryCard(
            pages: perfSummary([
              {
                'message': '$kTapReportTitle\ndelay=420ms target=row-heart cause=build b=300ms r=20ms',
                'route': '/cargo'
              },
            ]),
          ),
        ),
      ),
    ));
    expect(find.byKey(const ValueKey('perf-page-/cargo')), findsOneWidget);
    expect(find.textContaining('row-heart'), findsOneWidget);
    expect(find.textContaining('kod (kartların qurulması)'), findsOneWidget);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: PerfSummaryCard(pages: []))));
    expect(find.byKey(const ValueKey('perf-summary-empty')), findsOneWidget);
  });

  test('wired: reports, taps, page breadcrumbs, admin card', () {
    String src(String p) => File(p).readAsStringSync();
    final perf = src('lib/core/perf/scroll_perf.dart');
    expect(perf, contains('addTimingsCallback'));
    expect(perf, contains('pointerRouter.addGlobalRoute(_onPointer)'));
    expect(perf, contains('pos=\$place speed=\${speed}px/s img=\$images events=\$events'));
    expect(perf, contains('kTapReportTitle'));
    expect(
        src('lib/features/cargo/presentation/providers/cargo_feed_pager.dart'), contains("breadcrumb('↓ yeni yüklər"));
    expect(src('lib/features/market/presentation/market_providers.dart'), contains("breadcrumb('↓ yeni elanlar"));
    expect(src('lib/features/admin/presentation/admin_autofix_page.dart'),
        contains('PerfSummaryCard(pages: perfSummary(list))'));
  });

  test('"other work" by name: server answers — name, size, time only', () async {
    expect(netName(Uri.parse('https://x.supabase.co/rest/v1/user_profiles?id=eq.1&select=*')), 'user_profiles');
    expect(netName(Uri.parse('https://x.supabase.co/rest/v1/rpc/cargo_feed_page')), 'rpc/cargo_feed_page');
    expect(netName(Uri.parse('https://x.supabase.co/storage/v1/object/public/a.png')), 'storage');
    expect(netName(Uri.parse('https://x.supabase.co/auth/v1/token')), 'auth');
    NetLog.clear();
    final from = DateTime.now();
    final client = PerfHttpClient(MockClient((req) async => http.Response('x' * 4096, 200)));
    final res = await client.get(Uri.parse('https://x.supabase.co/rest/v1/user_profiles?id=eq.7'));
    expect(res.body.length, 4096, reason: 'the answer is passed on unchanged');
    final got = NetLog.since(from);
    expect(got.single.name, 'user_profiles');
    expect(got.single.bytes, 4096);
    expect(netText(got), startsWith('user_profiles:4KB:'));
    expect(netText(const []), '-');
  });

  test('admin words for answers and pictures', () {
    expect(perfNetLabel('user_profiles:380KB:420ms|rpc/x:12KB:90ms'), 'user_profiles 380 KB (420 ms), rpc/x 12 KB (90 ms)');
    expect(perfNetLabel('-'), isNull);
    expect(perfImgsLabel('+3/+12.0MB'), '+3 şəkil açıldı (12.0 MB)');
    expect(perfImgsLabel('+0/+0.0MB'), isNull);
    final row = PerfRow.from({
      'message': '$kScrollReportTitle\nfps=22 worst=1281ms cause=other b=2ms r=2ms net=user_profiles:380KB:420ms imgs=+2/+48.0MB',
      'route': '/profile',
    })!;
    expect(row.net, 'user_profiles:380KB:420ms');
    expect(row.imgs, '+2/+48.0MB');
  });

  test('wired: the Supabase client counts its answers', () {
    expect(File('lib/core/config/supabase_config.dart').readAsStringSync(), contains('httpClient: PerfHttpClient()'));
    expect(File('lib/core/perf/scroll_perf.dart').readAsStringSync(), contains("'net=\$net imgs="));
  });
}
