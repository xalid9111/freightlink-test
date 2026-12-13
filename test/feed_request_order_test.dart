import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/errors/app_exception.dart';
import 'package:freightlink/features/cargo/data/cargo_feed_prefetch.dart';
import 'package:freightlink/features/cargo/domain/cargo_repository.dart';
import 'package:freightlink/features/cargo/presentation/widgets/wheel_feed.dart';
import 'package:freightlink/features/cargo/presentation/cargo_marketplace_screen.dart';
import 'package:freightlink/features/cargo/presentation/providers/cargo_feed_pager.dart';
import 'package:freightlink/models/cargo_model.dart';

class _Feed implements CargoRepository {
  final count = Completer<int>();
  final promoted = Completer<List<CargoModel>>();
  final calls = <String>[];

  @override
  Future<int> fetchFeedCount() {
    calls.add('count');
    return count.future;
  }

  @override
  Future<List<CargoModel>> fetchFeedPromoted() {
    calls.add('promoted');
    return promoted.future;
  }

  @override
  Future<List<CargoModel>> fetchFeedPage({int limit = 20, CargoModel? after}) async {
    calls.add('page');
    return [
      CargoModel(
          id: 'a',
          ownerId: 'o',
          pickupCountry: 'AZ',
          pickupCity: 'B',
          destinationCountry: 'TR',
          destinationCity: 'I',
          weightKg: 1,
          pickupDate: DateTime(2030),
          offeredPrice: 1),
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('already completed startup rows are present without a second frame, even with a late count', () async {
    for (final fast in [true, false]) {
      final feed = _Feed();
      CargoFeedPrefetch.start(feed, 'owner');
      feed.promoted.complete([]);
      if (fast) feed.count.complete(15);
      await Future<void>.delayed(Duration.zero);
      final pager = CargoFeedPager(feed, userId: () => 'owner');
      addTearDown(pager.dispose);
      expect(pager.state.ready, isTrue);
      expect(pager.state.loads.single.id, 'a');
      expect(pager.state.count, fast ? 15 : null);
      final rows = cargoRowsKey(pager.state);
      var updates = 0;
      pager.addListener((_) => updates++, fireImmediately: false);
      if (!fast) feed.count.complete(15);
      await Future<void>.delayed(Duration.zero);
      expect(updates, fast ? 0 : 1);
      expect(pager.state.count, 15);
      expect(cargoRowsKey(pager.state), rows);
      expect(cargoRowsKey(pager.state.copyWith(loadingMore: true)), rows);
      expect(cargoRowsKey(pager.state.copyWith(normal: [])), isNot(rows));
      expect(cargoRowsKey(pager.state.copyWith(legacy: true)), isNot(rows));
      expect(feed.calls, unorderedEquals(['count', 'promoted', 'page']));
    }
  });

  testWidgets('prepare nearby rows first, pause during a drag, then restore the whole buffer', (t) async {
    final built = <int>[];
    final list = SliverList.builder(
      itemCount: 80,
      itemBuilder: (context, i) {
        built.add(i);
        return const SizedBox(height: 100);
      },
    );
    void scrolling(bool v) => WheelSignals.scrolling.value = v;
    addTearDown(() => scrolling(false));
    Widget view({bool active = true, bool ready = true, bool staged = true}) => MaterialApp(
          home: TickerMode(
            enabled: active,
            child: CargoFeedViewport(ready: ready, staged: staged, slivers: [list]),
          ),
        );
    double extent() => t.widget<CustomScrollView>(find.byType(CustomScrollView)).cacheExtent!;
    await t.pumpWidget(view(ready: false));
    final initial = built.length;
    expect(initial, inInclusiveRange(6, 11));
    await t.pump(const Duration(seconds: 1));
    expect(built, hasLength(initial));
    await t.pumpWidget(view());
    scrolling(true);
    await t.pump(const Duration(seconds: 1));
    expect(built, hasLength(initial));
    scrolling(false);
    await t.pump(const Duration(milliseconds: 170));
    expect(built.length, greaterThan(initial));
    final paused = extent();
    expect(paused, lessThan(kFeedCacheExtent));
    await t.pumpWidget(view(active: false));
    await t.pump(const Duration(seconds: 1));
    expect(extent(), paused);
    await t.pumpWidget(view());
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 170));
    }
    expect(extent(), kFeedCacheExtent);
    expect(built.where((i) => i == 0), hasLength(1));
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(view(staged: false));
    expect(extent(), kFeedCacheExtent);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('page append keeps visible loads, limits new rows during scroll and refills at rest', (t) async {
    final built = <int>{};
    Widget page(int n) => MaterialApp(
          home: CargoFeedViewport(
            ready: true,
            staged: true,
            pageRows: n,
            slivers: [
              SliverList.builder(
                itemCount: n,
                itemBuilder: (context, i) {
                  built.add(i);
                  return SizedBox(key: ValueKey(i), height: 120);
                },
              ),
            ],
          ),
        );
    addTearDown(() => WheelSignals.scrolling.value = false);
    await t.pumpWidget(page(20));
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 170));
    }
    final pos = t.state<ScrollableState>(find.byType(Scrollable)).position;
    pos.jumpTo(pos.maxScrollExtent - 600);
    await t.pump();
    final offset = pos.pixels;
    final visible = t.getTopLeft(find.byKey(const ValueKey(11)));
    WheelSignals.scrolling.value = true;
    built.clear();
    await t.pumpWidget(page(40));
    await t.pump(const Duration(seconds: 1));
    expect(pos.pixels, offset);
    expect(t.getTopLeft(find.byKey(const ValueKey(11))), visible);
    expect(built.where((i) => i >= 20).length, inInclusiveRange(1, 3));
    expect(pos.maxScrollExtent, greaterThan(3000));
    WheelSignals.scrolling.value = false;
    for (var i = 0; i < 3; i++) {
      await t.pump(const Duration(milliseconds: 170));
    }
    expect(built, contains(30));
    expect(pos.pixels, offset);
    expect(t.widget<CustomScrollView>(find.byType(CustomScrollView)).cacheExtent, kFeedCacheExtent);
    await t.pumpWidget(const SizedBox());
  });

  test('wait for VIP ordering, but not for the count; reuse all three startup reads', () async {
    final feed = _Feed();
    CargoFeedPrefetch.start(feed, 'owner');
    final pager = CargoFeedPager(feed, userId: () => 'owner');
    addTearDown(pager.dispose);
    await Future<void>.delayed(Duration.zero);
    expect(pager.state.ready, isFalse);
    feed.promoted.complete([]);
    await Future<void>.delayed(Duration.zero);
    expect(pager.state.ready, isTrue);
    expect(pager.state.loads.single.id, 'a');
    expect(pager.state.count, isNull);
    feed.count.complete(1);
    await Future<void>.delayed(Duration.zero);
    expect(pager.state.count, 1);
    expect(feed.calls, unorderedEquals(['count', 'promoted', 'page']));
  });

  test('failed counter keeps cards, missing RPC still uses the legacy feed', () async {
    for (final missing in [false, true]) {
      final feed = _Feed();
      final pager = CargoFeedPager(feed);
      addTearDown(pager.dispose);
      feed.promoted.complete([]);
      feed.count.completeError(missing ? const AppException('missing', code: 'PGRST202') : TimeoutException('count'));
      await Future<void>.delayed(Duration.zero);
      expect(pager.state.legacy, missing);
      expect(pager.state.ready, isTrue);
      if (!missing) {
        expect(pager.state.loads.single.id, 'a');
        expect(pager.state.count, isNull);
      }
    }
  });

  test('late count after account disposal does not update a dead pager', () async {
    final feed = _Feed();
    final pager = CargoFeedPager(feed);
    feed.promoted.complete([]);
    await Future<void>.delayed(Duration.zero);
    pager.dispose();
    feed.count.complete(1);
    await Future<void>.delayed(Duration.zero);
  });

  testWidgets('an offscreen spinner never drains the feed; scroll and retry still request a page', (t) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    var calls = 0;
    Widget view(double height) => MaterialApp(
          home: CustomScrollView(controller: controller, cacheExtent: kFeedCacheExtent, slivers: [
            SliverToBoxAdapter(child: SizedBox(height: height)),
            CargoPageEnd(onShown: () => calls++),
          ]),
        );
    await t.pumpWidget(view(2400));
    await t.pumpWidget(view(2400));
    expect(calls, 0);
    expect(TickerMode.of(t.element(find.byType(CircularProgressIndicator, skipOffstage: false))), isFalse);
    controller.jumpTo(controller.position.maxScrollExtent - 550);
    await t.pump();
    expect(calls, 1);
    await t.pumpWidget(view(2400)); // the pager retries at the same position
    expect(calls, 2);
    await t.pumpWidget(view(4800));
    expect(calls, 2);
    controller.jumpTo(0);
    await t.pumpWidget(view(100)); // short page, no possible drag
    expect(calls, 3);
    await t.pumpWidget(const SizedBox());
  });
}
