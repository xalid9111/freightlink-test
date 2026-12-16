// Owner, 16.12.2026 ("1-A, 2-A"): two files every open downloaded —
// the flags font (693 KB) and the Baş admin's phone icon (~240 KB).
// 1-A: the same flags, coarser outlines (scripts/shrink_flag_font.py).
// 2-A: index.html reads the icon from its 512 px light copy, the original
//      file when the light copy is refused.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the flags font is the lighter one and still bundled', () {
    final f = File('assets/fonts/flags/NotoColorEmoji-Flags.woff2');
    expect(f.existsSync(), isTrue);
    expect(f.lengthSync(), lessThan(400 * 1024), reason: 'was 693 KB');
    expect(f.lengthSync(), greaterThan(200 * 1024), reason: 'every flag still inside');
    expect(File('assets/fonts/flags/OFL.txt').existsSync(), isTrue);
    expect(File('scripts/shrink_flag_font.py').readAsStringSync(), contains('all 259 flags kept'));
  });

  test('index.html: the icon from its light copy, the original as a fallback', () {
    final html = File('web/index.html').readAsStringSync();
    expect(html, contains('function lightIconUrl(url)'));
    expect(html, contains("'/storage/v1/render/image/public/' + m[2] + '?width=512&resize=contain&quality=90'"));
    expect(html, contains('return light ? load(light).catch(function () { return load(url); }) : load(url);'));
    expect(html, contains(r'if (!m || /\.gif$/i.test(m[2])) return null;'));
    // The saved address has "supabase.co//storage/…" (two slashes).
    expect(html, contains(r'/^(https:\/\/[^\/]+)\/+storage\/v1\/object\/public\/'));
  });
}
