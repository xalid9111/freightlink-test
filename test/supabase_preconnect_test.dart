import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Owner, 07.12.2026 ("A təsdiq"): index.html opens the connection to the
/// Supabase project while main.dart.js downloads — from the public
/// fl-supabase address only (never a hard-coded host or key), after that
/// meta tag, and nothing for the repository's placeholders.
void main() {
  final html = File('web/index.html').readAsStringSync();

  test('preconnect script reads the fl-supabase meta and needs a real https host', () {
    final i = html.indexOf('<script id="supabase-preconnect">');
    expect(i, greaterThan(html.indexOf('name="fl-supabase"')));
    final js = html.substring(i, html.indexOf('</script>', i));
    expect(js, contains("meta[name=\"fl-supabase\"]"));
    expect(js, contains("l.rel = 'preconnect'"));
    expect(js, contains("l.crossOrigin = 'anonymous'"));
    expect(js, contains(r'/^https:[/][/][a-z0-9.-]+$/.test(base)'));
    expect(js.contains('supabase.co'), isFalse);
    expect(js.contains('data-key'), isFalse);
  });

  test('the old preconnects and preloads stay', () {
    expect(html, contains('<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>'));
    expect(html, contains('FreightLinkSans-Regular.ttf" as="fetch"'));
  });
}
