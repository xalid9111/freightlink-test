import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// Phone apps: the voice note is written into the app's temporary folder.
Future<String> newVoicePath() async =>
    '${(await getTemporaryDirectory()).path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';

/// Read back once, then the file is gone (the note is on the server).
Future<Uint8List> readVoice(String path) async {
  final f = File(path);
  final bytes = await f.readAsBytes();
  try {
    await f.delete();
  } catch (_) {}
  return bytes;
}
