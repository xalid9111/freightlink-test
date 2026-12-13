import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fresh public startup settings are consumed once, only by their own origin', () async {
    final html = File('web/index.html').readAsStringSync();
    final script = html.split('<script id="public-start-rows">').last.split('</script>').first;
    final result = await Process.run('node', [
      '-e',
      '''
      const assert = require('node:assert/strict');
      const window = {};
      $script
      const keep = window.flKeepPublicStartRows;
      const take = window.flTakePublicStartRows;
      const logos = [{slot:'home_logo',url:null}];
      const video = [{slot:'phone_enabled',value:'true'}];
      assert.equal(take('site_logos', 'one'), null);
      keep('site_logos','one',logos);
      keep('startup_animations','one',video);
      assert.deepEqual(JSON.parse(take('site_logos','one')),logos);
      assert.equal(take('site_logos','one'), null);
      assert.deepEqual(JSON.parse(take('startup_animations','one')),video);
      assert.equal(take('startup_animations','one'), null);
      keep('site_logos','one',logos);
      assert.equal(take('site_logos','two'),null);
      keep('site_logos','one',[{slot:'home_logo', url:42}]);
      assert.equal(take('site_logos','one'),null);
      keep('startup_animations','one',[]);
      assert.equal(take('startup_animations','one'),'[]');
    '''
    ]);
    expect(result.exitCode, 0, reason: result.stderr.toString());
    for (final table in ['site_logos', 'startup_animations']) {
      expect(html, contains("window.flKeepPublicStartRows('$table', base, rows)"));
      expect(File('lib/core/brand/$table.dart').readAsStringSync(), contains("takePublicStartRows('$table')"));
    }
  });
}
