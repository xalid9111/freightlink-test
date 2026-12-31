import 'dart:async';
import 'dart:io' show Platform;

import 'package:audioplayers/audioplayers.dart';

/// Phone apps: the same two short sounds as on the site, from the app itself.
/// They follow the phone's silent switch and never stop the user's music.
AudioPlayer? _player;

void playSound(String kind) {
  if (!(Platform.isAndroid || Platform.isIOS)) return; // tests
  unawaited(_play(kind));
}

Future<void> _play(String kind) async {
  try {
    final p = _player ??= AudioPlayer();
    await p.setAudioContext(AudioContextConfig(
      focus: AudioContextConfigFocus.mixWithOthers,
      respectSilence: true,
    ).build());
    await p.stop();
    await p.play(AssetSource('sounds/$kind.wav'));
  } catch (_) {}
}

/// Notifications of the phone apps come with their own step (Firebase / Apple).
void showNotification(String title, String body, String tag) {}

String testSound() {
  playSound('message');
  return 'unsupported';
}
