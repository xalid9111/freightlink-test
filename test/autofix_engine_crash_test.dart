// The drawing engine's breakdown (owner's report, 27.12.2026: 28 records of
// one moment; "Beli", 28.12.2026): recognised, one record, one reload.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/autofix/autofix_logic.dart';

void main() {
  test("the browsers' words for an engine breakdown are recognised", () {
    for (final t in [
      "RuntimeError: Out of bounds memory access (evaluating 'e(...C)')", // Safari
      'RuntimeError: memory access out of bounds', // Chrome
      'RuntimeError: index out of bounds', // Firefox
      'RuntimeError: Aborted()',
      'RuntimeError: null function or function signature mismatch',
      'RuntimeError: call_indirect to a null table entry',
    ]) {
      expect(isEngineCrash(t), isTrue, reason: t);
      final i = classifyError('JSObject', t);
      expect(i.code, kEngineCrash);
      expect(i.kind, AutoFixKind.runtime);
      expect(i.transient, isFalse);
    }
  });

  test('ordinary errors never reload the page', () {
    for (final t in [
      'Bad state: RenderBox was not laid out: minified:ans#2c35c',
      'RangeError (index): Index out of range: index should be less than 3: 3',
      'RangeError: Maximum call stack size exceeded',
      'AbortError: Aborted by failure',
      'TypeError: Load failed',
      'Null check operator used on a null value',
    ]) {
      expect(isEngineCrash(t), isFalse, reason: t);
      expect(classifyError('JSObject', t).code, isNot(kEngineCrash), reason: t);
    }
  });

  test('its echoes are not records; the report leaves before the reload', () {
    final src = File('lib/core/autofix/autofix.dart').readAsStringSync();
    expect(src, contains('if (_engineDead && kind == AutoFixKind.runtime) return;'));
    final f = src.substring(src.indexOf('Future<void> _reportThenReload'));
    expect(f.indexOf('await flush()'), lessThan(f.indexOf('platform.reloadPage()')));
    expect(f, contains('if (reload) {'));
    expect(f, contains('Timer(const Duration(seconds: 121)'));
  });

  test('at most one reload in two minutes', () {
    final js = File('web/pwa_guard.js').readAsStringSync();
    expect(js, contains("window.flEngineReloadAllowed = function () { return onceIn('fl_engine_reload', 2 * 60 * 1000); };"));
  });
}
