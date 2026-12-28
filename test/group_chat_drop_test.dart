// Owner, 28.12.2026: when the live connection dropped, an open group chat
// showed "could not load" in place of its messages and was not joined again.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/localization/app_strings.dart';
import 'package:freightlink/core/localization/locale_controller.dart';
import 'package:freightlink/features/auth/presentation/providers/auth_providers.dart';
import 'package:freightlink/features/cargo/presentation/browser_loads/browser_loads_switch.dart';
import 'package:freightlink/features/chat/data/chat_delete_repository.dart';
import 'package:freightlink/features/chat/data/group_repository.dart';
import 'package:freightlink/features/chat/presentation/group_thread_screen.dart';
import 'package:freightlink/features/chat/presentation/providers/group_providers.dart';
import 'package:freightlink/models/group_models.dart';
import 'package:freightlink/repositories/profile_repository.dart';

class _Repo implements GroupRepository {
  @override
  Future<void> markRead(String groupId) async {}
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  final az = AppStrings(Map<String, String>.from(jsonDecode(File('assets/i18n/az.json').readAsStringSync()) as Map));
  GroupMessage m(String id, String text) => GroupMessage(id: id, groupId: 'g', senderId: 'u1', message: text, createdAt: DateTime(2026, 12, 28, 10));

  Future<void> open(WidgetTester t, Stream<List<GroupMessage>> Function() messages) async {
    await t.pumpWidget(ProviderScope(
      overrides: [
        stringsProvider.overrideWithValue(az),
        currentUserIdProvider.overrideWithValue('me'),
        browserLoadsOnProvider.overrideWithValue(false),
        groupRepositoryProvider.overrideWithValue(_Repo()),
        groupByIdProvider.overrideWith((ref, id) async => null),
        groupMembersProvider.overrideWith((ref, id) => Stream.value(const <GroupMember>[])),
        groupMessagesProvider.overrideWith((ref, key) => messages()),
        hiddenMessagesProvider.overrideWith((ref) async => <String>{}),
        chatClearsProvider.overrideWith((ref) async => <String, DateTime>{}),
        publicProfileProvider.overrideWith((ref, id) async => null),
      ],
      child: const MaterialApp(home: GroupThreadScreen(groupId: 'g')),
    ));
    await t.pump();
    await t.pump();
  }

  testWidgets('a dropped connection leaves the messages; after it is joined again new ones come', (t) async {
    final joins = <StreamController<List<GroupMessage>>>[];
    await open(t, () => (joins..add(StreamController())).last.stream);
    joins.last.add([m('1', 'Salam')]);
    await t.pump();
    await t.pump();
    expect(find.text('Salam'), findsOneWidget);
    joins.last.addError(StateError('realtime: channel closed'));
    await t.pump();
    await t.pump();
    expect(find.text('Salam'), findsOneWidget);
    expect(find.text(az.t('home_error_loading')), findsNothing);
    ProviderScope.containerOf(t.element(find.byType(GroupThreadScreen))).invalidate(groupMessagesProvider);
    await t.pump();
    await t.pump();
    expect(joins, hasLength(2));
    expect(find.text('Salam'), findsOneWidget);
    joins.last.add([m('1', 'Salam'), m('2', 'Yeni')]);
    await t.pump();
    await t.pump();
    expect(find.text('Yeni'), findsOneWidget);
  });

  testWidgets('nothing ever came: it still says so', (t) async {
    await open(t, () => Stream.error(StateError('x')));
    expect(find.text(az.t('home_error_loading')), findsOneWidget);
  });

  test('an open group is joined again with the other chats (AutoFix, coming back to the app)', () {
    final a = File('lib/core/autofix/autofix.dart').readAsStringSync();
    expect(a, allOf(contains('p.from == groupMessagesProvider'), contains('c.invalidate(groupMessagesProvider)')));
    expect(File('lib/core/router/main_shell.dart').readAsStringSync(), contains('ref.invalidate(groupMessagesProvider)'));
  });
}
