// A job written once showed twice for a few seconds (owner, 03.12.2026):
// Supabase's live stream appended the INSERT of a row its first read already
// had. The notebook keeps one row per id.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/features/adbiz/data/adbiz_repository.dart';

void main() {
  test('one row per id, the later copy wins in the first place', () {
    final rows = [
      {'id': 'a', 'title': 'Banner', 'amount': 35},
      {'id': 'b', 'title': 'Stiker', 'amount': 10},
      {'id': 'a', 'title': 'Banner', 'amount': 40},
    ];
    final out = adbizUniqueRows(rows);
    expect(out.map((r) => r['id']), ['a', 'b']);
    expect(out.first['amount'], 40);
    expect(adbizUniqueRows(const []), isEmpty);
  });

  test('jobs, days and rasxod streams all go through it', () {
    final src = File('lib/features/adbiz/data/adbiz_repository.dart').readAsStringSync();
    expect('for (final x in adbizUniqueRows(rows))'.allMatches(src).length, 3);
  });
}
