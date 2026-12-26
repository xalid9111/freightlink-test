import 'package:supabase_flutter/supabase_flutter.dart';

/// "Hesabı sil" (0161): the pictures the user uploaded. Supabase does not
/// let SQL delete files, so the app removes them through the Storage API
/// right after the server closed the account, while this session's token
/// still works. The storage rules allow only one's own folders.
///
/// Kept: chat files (the messages stay for the other side), payment
/// receipts, pictures of a TIR park (they belong to the park), and the
/// site's own logos / banners.
bool ownFileErasable(String bucket, String pathInFolder) => switch (bucket) {
      'profile-media' => !pathInFolder.startsWith('tirpark/'),
      'market-photos' => !pathInFolder.startsWith('logo_') && !pathInFolder.startsWith('hero_'),
      _ => true,
    };

/// The services / shops of this account — their pictures lie in a folder
/// named after the service. Asked for before the account is closed.
Future<List<String>> ownServiceIds(SupabaseClient c, String uid) async {
  try {
    final rows = await c.from('service_providers').select('id').eq('owner_id', uid).timeout(const Duration(seconds: 8));
    return [for (final r in rows) '${r['id']}'];
  } catch (_) {
    return const [];
  }
}

/// Best effort: a file that cannot be removed never stops the rest.
Future<void> eraseOwnFiles(SupabaseClient c, String uid, List<String> serviceIds) async {
  await Future.wait([
    for (final b in const ['avatars', 'profile-media', 'cargo-photos', 'market-photos']) _eraseFolder(c, b, uid),
    for (final id in serviceIds) _eraseFolder(c, 'service-photos', id),
  ]);
}

Future<void> _eraseFolder(SupabaseClient c, String bucket, String root) async {
  try {
    final files = <String>[];
    Future<void> walk(String inside, int depth) async {
      final path = inside.isEmpty ? root : '$root/$inside';
      final items = await c.storage.from(bucket).list(path: path, searchOptions: const SearchOptions(limit: 1000));
      for (final f in items) {
        final p = inside.isEmpty ? f.name : '$inside/${f.name}';
        if (f.id == null) {
          if (depth < 3 && ownFileErasable(bucket, '$p/')) await walk(p, depth + 1); // a folder
        } else if (ownFileErasable(bucket, p)) {
          files.add('$root/$p');
        }
      }
    }

    await walk('', 0);
    for (var i = 0; i < files.length; i += 100) {
      await c.storage.from(bucket).remove(files.sublist(i, i + 100 > files.length ? files.length : i + 100));
    }
  } catch (_) {}
}
