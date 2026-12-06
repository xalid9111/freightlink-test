// VIP places take turns (owner, 06.12.2026, option A): every VIP ad comes
// in turn, the next 6 on every time step / page opening, never twice.
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/features/market/domain/market_models.dart';

void main() {
  test('six or fewer VIP ads all stand, unchanged', () {
    expect(marketVipTurn([1, 2, 3], 7), [1, 2, 3]);
    expect(marketVipTurn([1, 2, 3, 4, 5, 6], 3), [1, 2, 3, 4, 5, 6]);
    final (l, r) = marketVipColumns(marketVipTurn([1, 2, 3], 5));
    expect(l, [1, 3, null]);
    expect(r, [2, null, null]);
  });

  test('more VIP ads: the next six come each step, wrapping round', () {
    final vip = List.generate(14, (i) => i);
    expect(marketVipTurn(vip, 0), [0, 1, 2, 3, 4, 5]);
    expect(marketVipTurn(vip, 1), [6, 7, 8, 9, 10, 11]);
    expect(marketVipTurn(vip, 2), [12, 13, 0, 1, 2, 3]);
  });

  test('every VIP ad is shown within a few steps, never twice at once', () {
    for (final n in [7, 9, 13, 24]) {
      final vip = List.generate(n, (i) => i);
      final seen = <int>{};
      for (var step = 0; step < n; step++) {
        final shown = marketVipTurn(vip, step);
        expect(shown.length, 6);
        expect(shown.toSet().length, 6, reason: 'n=$n step=$step');
        seen.addAll(shown);
      }
      expect(seen.length, n);
    }
  });
}
