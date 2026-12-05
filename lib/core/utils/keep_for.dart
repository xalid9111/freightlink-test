import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How long TIR Bazarı's lists stay in memory once no page shows them.
const kKeepListsFor = Duration(minutes: 2);

/// Keeps an autoDispose provider's answer for [d] after the last page stops
/// using it (owner, 05.12.2026: "eyni məlumat iki dəfə yüklənməsin";
/// measured: a visitor who tapped Mesajlar / Profil went to the login page,
/// the tabs left the screen and, back on TIR Bazarı, its 4 lists were asked
/// for again). Used again within [d] = no new request; after it, or after an
/// invalidate / another account, it is read as before.
void keepFor(Ref ref, Duration d) {
  final link = ref.keepAlive();
  Timer? timer;
  ref.onCancel(() {
    timer?.cancel();
    timer = Timer(d, link.close);
  });
  ref.onResume(() => timer?.cancel());
  ref.onDispose(() => timer?.cancel());
}
