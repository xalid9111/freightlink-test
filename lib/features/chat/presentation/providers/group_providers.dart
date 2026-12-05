import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../models/group_models.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../../core/startup/startup_steps.dart';
import '../../data/group_repository.dart';

/// My group memberships, live (joins / leaves / read markers).
final myMembershipsProvider = StreamProvider<List<GroupMember>>((ref) {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return Stream.value(const <GroupMember>[]);
  final repo = ref.watch(groupRepositoryProvider);
  // Opened on Yüklər: starts 3 s after the first screen (StartupSteps).
  return StartupSteps.after(2, () => repo.watchMyMemberships(uid));
});

/// The groups I belong to (re-fetched whenever my memberships change).
final myGroupsProvider = FutureProvider<List<ChatGroup>>((ref) async {
  final ids = ref.watch(myMembershipsProvider.select((v) => (v.valueOrNull ?? const <GroupMember>[]).map((m) => m.groupId).join(',')));
  if (ids.isEmpty) return const <ChatGroup>[];
  return ref.read(groupRepositoryProvider).fetchGroups(ids.split(','));
});

/// Latest messages across my groups (live).
final myGroupMessagesProvider = StreamProvider<List<GroupMessage>>((ref) {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return Stream.value(const <GroupMessage>[]);
  // re-subscribe when I join / leave a group so RLS-visible rows refresh.
  // Not before the memberships are known (05.12.2026, measured: the group
  // messages were read twice at start — once while the memberships were
  // still loading, again 0.16 s later when their count arrived).
  final groups = ref.watch(myMembershipsProvider.select(groupCountOrWaiting));
  if (groups == null) return const Stream<List<GroupMessage>>.empty();
  final repo = ref.watch(groupRepositoryProvider);
  return StartupSteps.after(2, repo.watchMyGroupMessages);
});

/// Unread messages per group id (from others, after my last read).
final groupUnreadProvider = Provider<Map<String, int>>((ref) {
  final uid = ref.watch(currentUserIdProvider);
  final members = ref.watch(myMembershipsProvider).valueOrNull ?? const <GroupMember>[];
  final msgs = ref.watch(myGroupMessagesProvider).valueOrNull ?? const <GroupMessage>[];
  if (uid == null || members.isEmpty) return const <String, int>{};
  final lastRead = {for (final m in members) m.groupId: m.lastReadAt};
  final out = <String, int>{};
  for (final m in msgs) {
    final lr = lastRead[m.groupId];
    if (lr == null || m.senderId == uid || m.deletedSilent) continue;
    if (m.createdAt.isAfter(lr)) out[m.groupId] = (out[m.groupId] ?? 0) + 1;
  }
  return out;
});

final groupUnreadTotalProvider = Provider<int>((ref) {
  return ref.watch(groupUnreadProvider).values.fold(0, (a, b) => a + b);
});

/// Last message time per group (for ordering the list).
final groupLastActivityProvider = Provider<Map<String, DateTime>>((ref) {
  final msgs = ref.watch(myGroupMessagesProvider).valueOrNull ?? const <GroupMessage>[];
  final out = <String, DateTime>{};
  for (final m in msgs) {
    if (m.deletedSilent) continue;
    final cur = out[m.groupId];
    if (cur == null || m.createdAt.isAfter(cur)) out[m.groupId] = m.createdAt;
  }
  return out;
});

final groupByIdProvider = FutureProvider.family<ChatGroup?, String>((ref, id) {
  ref.watch(currentUserIdProvider);
  return ref.watch(groupRepositoryProvider).fetchGroup(id);
});

final groupMembersProvider = StreamProvider.autoDispose.family<List<GroupMember>, String>((ref, id) {
  ref.watch(currentUserIdProvider);
  return ref.watch(groupRepositoryProvider).watchMembers(id);
});

/// Keyed by (group id, how many of the newest messages).
final groupMessagesProvider = StreamProvider.autoDispose.family<List<GroupMessage>, (String, int)>((ref, key) {
  ref.watch(currentUserIdProvider);
  return ref.watch(groupRepositoryProvider).watchGroupMessages(key.$1, limit: key.$2);
});

/// People search by name (empty query → empty list).
final userSearchProvider = FutureProvider.autoDispose.family<List<UserHit>, String>((ref, query) async {
  if (query.trim().length < 2) return const <UserHit>[];
  // small debounce so typing doesn't fire a query per keystroke
  await Future<void>.delayed(const Duration(milliseconds: 300));
  return ref.read(groupRepositoryProvider).searchUsers(query);
});

/// The number of my groups once known (also after a failed read = 0), null
/// while the first read is still on its way.
int? groupCountOrWaiting(AsyncValue<List<GroupMember>> v) {
  if (v.hasValue) return v.value!.length;
  if (v.hasError) return 0;
  return null;
}
