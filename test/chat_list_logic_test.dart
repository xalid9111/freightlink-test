import 'dart:io';

// Messages list: a chat deleted "for me" must not hide that person from
// the people search, and a shown chat must not be listed twice.
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/features/chat/presentation/chat_list_logic.dart';

void main() {
  final t0 = DateTime.utc(2026, 10, 1, 10);
  DateTime at(int minutes) => t0.add(Duration(minutes: minutes));

  group('partnerRowState', () {
    test('chat without delete is shown', () {
      final s = partnerRowState([(id: 'c1', createdAt: at(0))], activity: {'c1': at(5)}, clears: const {});
      expect(s.visible, isTrue);
      expect(s.last, at(5));
    });

    test('chat deleted after the last message is hidden', () {
      final s = partnerRowState([(id: 'c1', createdAt: at(0))], activity: {'c1': at(5)}, clears: {'c1': at(6)});
      expect(s.visible, isFalse);
    });

    test('a new message after the delete shows the chat again', () {
      final s = partnerRowState([(id: 'c1', createdAt: at(0))], activity: {'c1': at(9)}, clears: {'c1': at(6)});
      expect(s.visible, isTrue);
      expect(s.last, at(9));
    });

    test('several chats with one person: one not deleted = shown', () {
      final s = partnerRowState(
        [(id: 'load', createdAt: at(0)), (id: 'direct', createdAt: at(1))],
        activity: {'load': at(3), 'direct': at(4)},
        clears: {'direct': at(5)},
      );
      expect(s.visible, isTrue);
      expect(s.last, at(4));
    });
  });

  group('peopleWithoutShownChats', () {
    String id(String s) => s;

    test('deleted (hidden) chat partner stays findable', () {
      // Admin deleted the chats with Teymur and Novruz: no row is shown.
      expect(peopleWithoutShownChats(['teymur', 'novruz'], id, <String>{}), ['teymur', 'novruz']);
    });

    test('person whose chat row is on screen is not listed twice', () {
      expect(peopleWithoutShownChats(['teymur', 'novruz', 'ali'], id, {'teymur'}), ['novruz', 'ali']);
    });

    test('no results stay empty', () {
      expect(peopleWithoutShownChats(<String>[], id, {'x'}), isEmpty);
    });
  });

  group('chatListReady (owner, 21.12.2026: the list shown once, whole)', () {
    bool r({bool c = true, bool g = true, bool cl = true, bool a = true, List<bool> p = const [true, true],
            bool hold = false, bool shown = false}) =>
        chatListReady(conversations: c, groups: g, clears: cl, activity: a, profiles: p, holdOver: hold, shownBefore: shown);
    test('everything answered = shown', () => expect(r(), isTrue));
    test('groups alone are not enough (the chats still come)', () => expect(r(c: false), isFalse));
    test('a missing name holds the list ("?" rows)', () => expect(r(p: [true, false]), isFalse));
    test('the order data holds it too (no jumping rows)', () {
      expect(r(cl: false), isFalse);
      expect(r(a: false), isFalse);
    });
    test('the 2 s limit lets it through', () => expect(r(c: false, p: [false], hold: true), isTrue));
    test('once shown it never turns back into the spinner', () => expect(r(c: false, shown: true), isTrue));
    test('no chats at all = shown at once', () => expect(r(p: const []), isTrue));
  });

  test('wired: the Mesajlar page uses it with a 2 s limit', () {
    final src = File('lib/features/chat/presentation/conversations_screen.dart').readAsStringSync();
    expect(src, contains('static const kChatListHold = Duration(seconds: 2);'));
    expect(src, contains('final ready = chatListReady('));
    expect(src, contains("child: !ready\n            ? const Center(key: ValueKey('chat-list-wait')"));
  });
}
