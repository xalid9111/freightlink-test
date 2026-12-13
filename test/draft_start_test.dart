import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/features/chat/presentation/widgets/chat_input_bar.dart';

void main() {
  testWidgets('start one lookup per nonblank draft, only submit sends', (t) async {
    var starts = 0;
    final sent = <String>[];
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ChatInputBar(
      strings: const AppStrings({}),
      onDraftStarted: () => starts++,
      onSendText: (text) async => sent.add(text),
      onSendAttachment: ({required bytes, required type, required fileName, contentType, audioDurationMs}) async {},
    ))));
    final field = find.byType(TextField);
    await t.enterText(field, ' ');
    expect(starts, 0);
    for (final s in ['a', 'ab', 'abc ']) {
      await t.enterText(field, s);
      await t.pump();
    }
    expect(starts, 1);
    expect(sent, isEmpty);
    await t.tap(find.byIcon(Icons.send));
    await t.pumpAndSettle();
    expect(sent, ['abc']);
    expect(find.byIcon(Icons.send), findsNothing);
    await t.enterText(field, 'next');
    expect(starts, 2);
    expect(sent, ['abc']);
  });

  test('sending re-resolves the selected topic and checks participants', () {
    final src = File('lib/features/chat/presentation/conversation_thread_screen.dart').readAsStringSync();
    expect(src, contains('onDraftStarted: _prepareDraft'));
    expect(src, contains('if (id != null) ref.read(conversationByIdProvider(id))'));
    expect(src, contains('final conv = await ref.read(provider.future)'));
    expect(src, contains('user.id != conv.cargoOwnerId && user.id != conv.carrierUserId'));
  });
}
