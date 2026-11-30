import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/brand/startup_animations.dart';
import 'package:freightlink/core/brand/startup_video_format.dart';

Uint8List clip([String theme = 'gunduz']) =>
    File('web/startup/tirlink_${theme}_v2.mp4').readAsBytesSync();

int marker(Uint8List bytes, String text) {
  for (var i = 0; i <= bytes.length - text.length; i++) {
    if (String.fromCharCodes(bytes.sublist(i, i + text.length)) == text) {
      return i;
    }
  }
  throw StateError('Missing $text');
}

void main() {
  test('both original H.264 clips are accepted', () {
    validateStartupVideo(clip());
    validateStartupVideo(clip('gece'));
  });

  test('dummy, oversized, truncated and other codecs are rejected', () {
    final passes = clip();
    // Replace every AVC marker, including the sample entry as well as brands.
    for (var i = 0; i <= passes.length - 4; i++) {
      if (String.fromCharCodes(passes.sublist(i, i + 4)) == 'avc1') {
        passes.setAll(i, 'hvc1'.codeUnits);
      }
    }
    for (final bytes in [
      Uint8List(1),
      Uint8List(startupVideoMaxBytes + 1),
      clip().sublist(0, 300),
      passes
    ]) {
      expect(() => validateStartupVideo(bytes), throwsFormatException);
    }
  });

  test('duration boundaries are inclusive and out-of-range MP4 is rejected',
      () {
    for (final milliseconds in [2999, 3000, 4000, 4001]) {
      final bytes = clip();
      final data = ByteData.sublistView(bytes);
      for (final box in ['mvhd', 'mdhd']) {
        final offset = marker(bytes, box) + 4;
        data.setUint32(offset + 12, 1000);
        data.setUint32(offset + 16, milliseconds);
      }
      void check() => validateStartupVideo(bytes);
      if (milliseconds >= 3000 && milliseconds <= 4000) {
        expect(check, returnsNormally);
      } else {
        expect(check, throwsFormatException);
      }
    }
  });

  test('admin sees what the last start did on this device (phone diagnosis)', () {
    expect(describeStartupStatus(null), isNull);
    expect(describeStartupStatus('not json'), isNull);
    final played = describeStartupStatus('{"result":"played","device":"phone","theme":"night","source":"uploaded"}')!;
    expect(played, contains('telefon, gecə, yüklənmiş video'));
    expect(played, contains('oynadı'));
    expect(describeStartupStatus('{"result":"autoplay-refused","device":"phone","theme":"day"}')!,
        contains('Enerji qənaəti'));
    expect(describeStartupStatus('{"result":"timeout","device":"phone","theme":"day","source":"uploaded"}')!,
        contains('növbəti açılışda'));
    expect(describeStartupStatus('{"result":"off","device":"computer","theme":"day","source":"none"}')!,
        contains('kompüter, gündüz)'));
    // The admin page shows it.
    final page = File('lib/features/admin/presentation/admin_startup_animations.dart').readAsStringSync();
    expect(page, contains('describeStartupStatus(lastStartupVideoStatus())'));
  });

  // Owner, 30.11.2026: "telefonda ilk açılış yükləməsində animasiya görünmür"
  // — a device's FIRST start knew no setting (it came only through the app),
  // so a phone stayed on the static logo. index.html now reads the public
  // row itself when nothing is kept, with a short wait, and caches it.
  test('first open reads the setting itself; deploy fills the public address; status says so', () {
    final html = File('web/index.html').readAsStringSync();
    expect(html, contains('<meta name="fl-supabase" data-url="__FL_SUPABASE_URL__" data-key="__FL_SUPABASE_ANON_KEY__">'));
    expect(html, contains("'/rest/v1/startup_animations?select=slot,value'"));
    expect(html, contains('var STARTUP_CONFIG_WAIT_MS = 1500;'));
    expect(html, contains("localStorage.setItem('fl_startup_animations_v1', JSON.stringify(c))"));
    expect(html, contains('startStartupVideo(cached, false)'));
    // The same defaults as the app: computer on unless set, phone only when 'true'.
    expect(html, contains("c[d] = v[d + '_enabled'] === 'true' || (d === 'computer' && v[d + '_enabled'] == null);"));
    // No real key in the repository — only the placeholders.
    expect(RegExp(r'eyJ[A-Za-z0-9_-]{10,}').hasMatch(html), isFalse);
    final deploy = File('.github/workflows/deploy.yml').readAsStringSync();
    expect(deploy, contains("s.replace('__FL_SUPABASE_URL__', url).replace('__FL_SUPABASE_ANON_KEY__', key)"));
    expect(deploy, contains('push:\n    branches: [main]'));
    expect(describeStartupStatus('{"result":"no-setting","device":"phone","theme":"night","source":"none","first":true}')!,
        allOf(contains('ilk açılış'), contains('parametr serverdən vaxtında oxunmadı')));
    expect(describeStartupStatus('{"result":"played","device":"phone","theme":"night","source":"built-in","first":true}')!,
        contains('standart video, ilk açılış'));
  });
}
