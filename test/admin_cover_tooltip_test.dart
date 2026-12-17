import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/features/admin/presentation/admin_cover_templates_page.dart';
import 'package:freightlink/features/covers/profile_covers.dart';

/// AutoFix (10.12.2026, Admin → Fon şablonları, Windows Chrome): "Null check
/// operator used on a null value" — a "Redaktə et" / "Sil" tooltip was open
/// while the list rebuilt and a keyed card moved to another index; Flutter's
/// sliver list then clears that card's layoutOffset and the tooltip, built
/// in the same frame, cannot place itself. The page no longer uses a sliver
/// list, so a moving card keeps its place.
CoverTemplate _t(String id) => CoverTemplate(id: id, name: 'Şablon $id', imageUrl: 'https://example.invalid/$id.png', sections: const [CoverSection.park]);

final _list = StateProvider<List<CoverTemplate>>((ref) => [_t('a'), _t('b')]);

void main() {
  testWidgets('an open tooltip survives a card moving in the list', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer(overrides: [
      adminCoverTemplatesProvider.overrideWith((ref) async => ref.watch(_list)),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: Scaffold(body: AdminCoverTemplatesPage())),
    ));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Sil'), findsNWidgets(2));

    // The Tooltip itself (Flutter 3.50's byTooltip finds its inner RawTooltip).
    tester.state<TooltipState>(find.byWidgetPredicate((w) => w is Tooltip && w.message == 'Sil').last).ensureTooltipVisible();
    await tester.pump();
    // A new template comes in on top: card "b" moves to another index.
    container.read(_list.notifier).state = [_t('new'), _t('a'), _t('b')];
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('Sil'), findsNWidgets(3));
  });

  test('the page is not a sliver list (source guard)', () {
    final src = File('lib/features/admin/presentation/admin_cover_templates_page.dart').readAsStringSync();
    final page = src.substring(src.indexOf('class AdminCoverTemplatesPage'), src.indexOf('Future<void> showCoverTemplateEditor'));
    expect(page.contains('ListView('), isFalse);
    expect(page.contains('SingleChildScrollView('), isTrue);
  });
}
