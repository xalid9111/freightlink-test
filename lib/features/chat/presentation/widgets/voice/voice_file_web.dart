import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// The site: the browser keeps the recording itself (no file name needed) and
/// gives it back as a blob: address.
Future<String> newVoicePath() async => '';

Future<Uint8List> readVoice(String path) async =>
    (await http.get(Uri.parse(path)).timeout(const Duration(seconds: 15))).bodyBytes;
