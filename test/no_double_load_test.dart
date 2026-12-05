// Pages load each thing once (owner, 05.12.2026: "eyni məlumat iki dəfə
// yüklənməsin"). Measured with the app against a mock server: at start the
// group messages were read twice.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/features/chat/presentation/providers/group_providers.dart';
import 'package:freightlink/models/group_models.dart';

void main() {
  test('group messages wait for the memberships (no read while they load)', () {
    expect(groupCountOrWaiting(const AsyncLoading<List<GroupMember>>()), isNull);
    expect(groupCountOrWaiting(const AsyncData<List<GroupMember>>([])), 0);
    expect(groupCountOrWaiting(const AsyncError<List<GroupMember>>('x', StackTrace.empty)), 0);
  });
}
