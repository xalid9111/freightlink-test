import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/perf/scroll_perf.dart';
import '../../../auth/presentation/providers/auth_providers.dart';

/// Whether this device shows Yüklər as the page the phone's own browser
/// scrolls (owner, 27.12.2026, stage 1: a trial for the admins only). Only in
/// the web app, only with the admin's switch in Ayarlar → Sürətölçən on this
/// device, only for an admin — everybody else has the page as it was.
final browserLoadsOnProvider = Provider<bool>((ref) {
  void again() => ref.invalidateSelf();
  PerfFlags.browserFeed.addListener(again);
  ref.onDispose(() => PerfFlags.browserFeed.removeListener(again));
  if (!kIsWeb || !PerfFlags.browserFeed.value) return false;
  final me = ref.watch(currentUserProvider);
  // Start-up: the switch was turned on by an admin and his session is being
  // restored — not the old page first and then the new one.
  if (me == null) return ref.watch(currentUserIdProvider) != null;
  return me.role == AppConstants.roleAdmin;
});
