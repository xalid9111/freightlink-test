import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FileOptions;

import '../config/supabase_config.dart';
import '../startup/public_start_rows_stub.dart'
    if (dart.library.js_interop) '../startup/public_start_rows_web.dart';
import 'startup_animations_stub.dart'
    if (dart.library.js_interop) 'startup_animations_web.dart' as platform;
import 'startup_video_format.dart';

/// Admin → Açılış animasiyaları: one line about this device's last start
/// (web/index.html writes `fl_startup_video_status`). Null = nothing known.
String? describeStartupStatus(String? json) {
  if (json == null || json.isEmpty) return null;
  Map<String, dynamic> s;
  try {
    s = (jsonDecode(json) as Map).cast<String, dynamic>();
  } catch (_) {
    return null;
  }
  const results = {
    'played': 'animasiya oynadı ✓',
    'loading': 'animasiya yüklənirdi, səhifə bağlandı',
    'timeout': 'video vaxtında yüklənmədi — statik loqo göstərildi (video arxada keşə yüklənir, növbəti açılışda oynamalıdır)',
    'autoplay-refused': 'cihaz avtomatik oynatmanı bloklayıb (iPhone: Enerji qənaəti rejimi) — statik loqo',
    'error': 'video açıla bilmədi — statik loqo',
    'reduced-motion': 'cihazda “Hərəkəti azalt” aktivdir — animasiya göstərilmir',
    'off': 'bu cihaz üçün animasiya deaktivdir (və ya parametr hələ bu cihaza çatmayıb)',
    'no-setting': 'ilk açılış: parametr serverdən vaxtında oxunmadı — statik loqo (növbəti açılışda tətbiqin yadda saxladığı parametr işləyir)',
  };
  final result = results[s['result']] ?? '${s['result']}';
  final device = s['device'] == 'phone' ? 'telefon' : 'kompüter';
  final theme = s['theme'] == 'day' ? 'gündüz' : 'gecə';
  final source = s['source'] == 'uploaded'
      ? ', yüklənmiş video'
      : s['source'] == 'built-in'
          ? ', standart video'
          : '';
  final first = s['first'] == true ? ', ilk açılış' : '';
  return 'Bu cihazda son açılış ($device, $theme$source$first): $result';
}

class StartupAnimations {
  static const bucket = 'startup-videos';
  static const devices = ['computer', 'phone'];
  static const themes = ['day', 'night'];
  static final values = ValueNotifier<Map<String, String?>>({});
  static int _revision = 0;

  static bool enabled(String device) =>
      values.value['${device}_enabled'] == 'true' ||
      (device == 'computer' && values.value['${device}_enabled'] == null);

  static String? source(String slot, String? value) {
    if (value == '') return null;
    if (value == null) {
      final theme = slot.endsWith('_day') ? 'gunduz' : 'gece';
      return 'startup/tirlink_${theme}_v2.mp4';
    }
    return SupabaseConfig.client.storage.from(bucket).getPublicUrl(value);
  }

  static void _publish(Map<String, String?> next) {
    values.value = Map.unmodifiable(next);
    platform.cacheStartupAnimations(jsonEncode({
      for (final device in devices) ...{
        device: enabled(device),
        for (final theme in themes)
          '${device}_$theme':
              source('${device}_$theme', next['${device}_$theme']),
      },
    }));
  }

  static Future<void> load() async {
    final revision = ++_revision;
    try {
      final early = revision == 1 ? takePublicStartRows('startup_animations') : null;
      final rows = early ?? await SupabaseConfig.client
          .from('startup_animations')
          .select('slot,value')
          .timeout(const Duration(seconds: 10));
      if (revision != _revision) return;
      _publish({
        for (final row in rows) row['slot'] as String: row['value'] as String?
      });
    } catch (_) {
      // Retain the last successful device cache during an outage.
    }
  }

  static Future<void> save(String slot, String? value) async {
    final previous = values.value[slot];
    await SupabaseConfig.client.rpc('admin_startup_animation_set', params: {
      'p_slot': slot,
      'p_value': value
    }).timeout(const Duration(seconds: 15));
    ++_revision;
    _publish({...values.value, slot: value});
    await load();
    if (previous != null &&
        previous != value &&
        RegExp('^$slot/[0-9a-f]{32}[.]mp4\$').hasMatch(previous)) {
      try {
        await SupabaseConfig.client.storage
            .from(bucket)
            .remove([previous]).timeout(const Duration(seconds: 10));
      } catch (_) {
        // The setting is already saved. Storage RLS protects active clips.
      }
    }
  }

  static Future<void> upload(String slot, Uint8List bytes) async {
    validateStartupVideo(bytes);
    final random = Random.secure();
    final id = List.generate(
            16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'))
        .join();
    final path = '$slot/$id.mp4';
    await SupabaseConfig.client.storage
        .from(bucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(
              contentType: 'video/mp4', cacheControl: '86400'),
        )
        .timeout(const Duration(seconds: 30));
    await save(slot, path);
  }
}
