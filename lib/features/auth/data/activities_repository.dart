import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_config.dart';
import '../domain/activities.dart';
import '../presentation/providers/auth_providers.dart';

const _timeout = Duration(seconds: 20);

/// Profile activities (migration 0039).
class ActivitiesRepository {
  final SupabaseClient _c = SupabaseConfig.client;

  Future<Set<Activity>> mine(String uid) async {
    Map<String, dynamic>? row;
    try {
      row = await _c.from('users').select('role, activities').eq('id', uid).maybeSingle().timeout(_timeout);
    } on PostgrestException {
      // 0039 not applied yet (no column): fall back to the old role.
      row = await _c.from('users').select('role').eq('id', uid).maybeSingle().timeout(_timeout);
    }
    var hasService = false;
    if (row != null && row['activities'] == null) {
      final svc = await _c.from('service_providers').select('id').eq('owner_id', uid).limit(1).timeout(_timeout);
      hasService = (svc as List).isNotEmpty;
    }
    return activitiesFrom(row?['activities'], role: row?['role'] as String?, hasService: hasService);
  }

  /// Saves the whole set; returns what the server stored.
  Future<Set<Activity>> save(Set<Activity> activities) async {
    final res = await _c.rpc('set_my_activities', params: {'p_activities': activitiesWire(activities)}).timeout(_timeout);
    return activitiesFrom(res is List ? res : const []);
  }

  /// Someone else's activities for their public profile (empty before 0039).
  Future<Set<Activity>> ofUser(String uid) async {
    try {
      final row = await _c.from('user_activities').select('activities').eq('id', uid).maybeSingle().timeout(_timeout);
      return activitiesFrom(row?['activities'] ?? const []);
    } on PostgrestException {
      return const {};
    }
  }
}

final activitiesRepositoryProvider = Provider<ActivitiesRepository>((ref) => ActivitiesRepository());

/// The signed-in user's activities; toggled from the Profile buttons.
class MyActivitiesController extends StateNotifier<AsyncValue<Set<Activity>>> {
  MyActivitiesController(this._repo, this._uid) : super(const AsyncValue.loading()) {
    _load();
  }

  final ActivitiesRepository _repo;
  final String? _uid;

  Future<void> _load() async {
    if (_uid == null) {
      state = const AsyncValue.data({});
      return;
    }
    state = await AsyncValue.guard(() => _repo.mine(_uid));
    _remember();
  }

  /// Keeps on the device whether "Satış" is on for this account, so a
  /// later visit does not ask again before the server has answered.
  void _remember() {
    final v = state.valueOrNull;
    if (_uid != null && v != null) unawaited(SellerMemory.set(_uid, v.contains(Activity.seller)));
  }

  /// The activities once the server has answered (waits up to [timeout]);
  /// null when it could not be read (owner, 30.11.2026: the "Satış" dialog
  /// came on every visit because a quick tap read the still-empty state).
  Future<Set<Activity>?> whenKnown({Duration timeout = const Duration(seconds: 6)}) async {
    if (!state.isLoading) return state.valueOrNull;
    final done = Completer<Set<Activity>?>();
    final remove = addListener((s) {
      if (!s.isLoading && !done.isCompleted) done.complete(s.valueOrNull);
    }, fireImmediately: false);
    try {
      return await done.future.timeout(timeout, onTimeout: () => null);
    } finally {
      remove();
    }
  }

  /// Optimistic: the button changes at once; on a server error the old
  /// set comes back and the error is rethrown for a message.
  Future<void> toggle(Activity a) async {
    final before = state.valueOrNull ?? const <Activity>{};
    final next = toggleActivity(before, a);
    state = AsyncValue.data(next);
    try {
      state = AsyncValue.data(await _repo.save(next));
      _remember();
    } catch (_) {
      state = AsyncValue.data(before);
      rethrow;
    }
  }

  /// Turns one activity on (no-op when it is already on).
  Future<void> enable(Activity a) async {
    if ((state.valueOrNull ?? const {}).contains(a)) return;
    await toggle(a);
  }
}

/// Device memory of "Satış is on" per account (owner, 30.11.2026: "bir
/// dəfə seçildikdən sonra yaddaşda qalsın"). Only a hint to skip the
/// dialog before the server answers; the server's answer always wins and
/// rewrites it (Satış turned off in Profil = asked again).
class SellerMemory {
  SellerMemory._();
  static String _key(String uid) => 'act_seller_on_$uid';

  static Future<bool> isOn(String uid) async {
    try {
      return (await SharedPreferences.getInstance()).getBool(_key(uid)) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> set(String uid, bool on) async {
    try {
      final p = await SharedPreferences.getInstance();
      on ? await p.setBool(_key(uid), true) : await p.remove(_key(uid));
    } catch (_) {}
  }
}

final myActivitiesProvider = StateNotifierProvider<MyActivitiesController, AsyncValue<Set<Activity>>>((ref) {
  return MyActivitiesController(ref.watch(activitiesRepositoryProvider), ref.watch(currentUserIdProvider));
});

/// Public profile: that user's activities.
final userActivitiesProvider = FutureProvider.autoDispose.family<Set<Activity>, String>((ref, uid) {
  return ref.watch(activitiesRepositoryProvider).ofUser(uid);
});
