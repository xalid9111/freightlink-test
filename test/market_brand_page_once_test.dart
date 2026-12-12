import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Owner, 12.12.2026: "1 saniyə içində iki dəfə yüklənir" — the Marka page
// drew the list without Populyar / counts and redrew it when they came.
void main() {
  test('the Marka page waits for the counts (spinner) instead of drawing twice', () {
    final page = File('lib/features/market/presentation/market_brand_picker.dart').readAsStringSync();
    expect(page, contains('final waiting = !indexAsync.hasValue;'));
    expect(page, contains("key: ValueKey('mk-brand-loading')"));
  });

  test('the brand counts stay 5 minutes after the page closes', () {
    final p = File('lib/features/market/presentation/market_providers.dart').readAsStringSync();
    expect(p, contains('final keep = ref.keepAlive();'));
    expect(p, contains('Timer(kMarketBrandIndexKeep, keep.close)'));
    expect(p, contains('const kMarketBrandIndexKeep = Duration(minutes: 5);'));
  });

  test('"Bütün markaları göstər" opens the Marka page', () {
    final home = File('lib/features/market/presentation/market_home_screen.dart').readAsStringSync();
    expect(home, contains("key: const ValueKey('mk-filter-all-brands')"));
    expect(home, contains('onPressed: () => _pickBrandAndModels(s),'));
  });
}
