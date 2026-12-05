// AutoFix reports (owner, 05.12.2026: "kod xətalarını birdəfəlik düzəlt"):
// 1) "Could not load Blob from its URL" (Android, a picked load picture):
//    read again before giving up, not counted as a code bug;
// 5) "… is not a subtype of type 'Map'" (Android, signing in on /cargo): the
//    users row is read as a list, never cast from .single().
import 'dart:io';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/autofix/autofix_logic.dart';
import 'package:freightlink/features/cargo/presentation/widgets/cargo_picture_field.dart';

class _Flaky extends XFile {
  int calls = 0;
  final int failures;
  _Flaky(this.failures) : super('blob:x');
  @override
  Future<Uint8List> readAsBytes() async {
    calls++;
    if (calls <= failures) throw Exception('Could not load Blob from its URL. Has it been revoked?');
    return Uint8List.fromList([1, 2, 3]);
  }
}

void main() {
  test('a blob that fails once is read again', () async {
    final f = _Flaky(2);
    expect(await readPickedBytes(f, first: const Duration(milliseconds: 1)), [1, 2, 3]);
    expect(f.calls, 3);
  });

  test('a blob that never comes: the error goes on (the form tells the user)', () async {
    final f = _Flaky(9);
    await expectLater(readPickedBytes(f, first: const Duration(milliseconds: 1)), throwsException);
    expect(f.calls, 3);
  });

  test('"Could not load Blob" is a file read, not a code bug', () {
    final i = classifyError('minified:Cj', 'Exception: Could not load Blob from its URL. Has it been revoked?');
    expect(i.kind, AutoFixKind.network);
    expect(i.code, 'file_read');
  });

  test('the users row is read as a list (no .single() cast)', () {
    final src = File('lib/features/auth/data/auth_repository_impl.dart').readAsStringSync();
    expect(src, contains("await _client.from('users').select().eq('id', authUser.id).limit(1);"));
    expect(src, contains("if (rows.isEmpty) throw const PostgrestException(message: 'users row not found', code: 'PGRST116');"));
  });
}
