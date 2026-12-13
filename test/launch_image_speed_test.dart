import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final html = File('web/index.html').readAsStringSync();
  final js = html.split('<script id="site-logos">').last.split('</script>').first;

  test('manifest preloads do not execute or move the startup scripts', () {
    for (final path in ['FontManifest.json', 'AssetManifest.bin.json']) {
      expect(html, contains('<link rel="preload" href="assets/$path" as="fetch" crossorigin>'));
    }
    expect(html.indexOf('window.flLogos ='), lessThan(html.indexOf('<script src="flutter_bootstrap.js"')));
  });

  test('iPhone launch PNG is made once, ignores stale work, retries and preserves the old fallback', () async {
    final source = js.substring(js.indexOf('  var startupImageRevision'), js.indexOf('  var saved = read();'));
    final run = await Process.run('node', [
      '-e',
      '''
      const assert = require('node:assert/strict');
      const navigator = {userAgent:'iPhone'}, screen = {width:390,height:844};
      const window = {devicePixelRatio:3}, builtIn = [];
      const callbacks = [], linksWritten = [];
      let reads=0, day=false, blocking=0;
      const context = new Proxy({}, {get() {return () => {};}});
      const document = {
        documentElement: {classList: {contains: () => day}},
        createElement: name => name === 'link' ? {} : {
          getContext: () => context,
          toBlob: cb => callbacks.push(cb),
          toDataURL() {blocking++; return 'backup';}
        },
        head:{appendChild: el => linksWritten.push(el.href)}
      };
      function links(){return [];}
      function cleanCorners(image){return image;}
      function iconImage(src){reads++;return src==='missing' ? Promise.reject() : Promise.resolve({});}
      class FileReader { readAsDataURL(blob) { this.result = blob; this.onload(); } }
      $source
      const tick = () => new Promise(resolve => setImmediate(resolve));
      (async () => {
        applyStartupImage('a',false);
        applyStartupImage('a',false);
        await tick();
        assert.equal(reads,1);
        applyStartupImage('b',false);
        await tick();
        callbacks[1]('latest');
        callbacks[0]('stale');
        await tick();
        assert.deepEqual(linksWritten,['latest']);
        assert.equal(blocking,0);
        applyStartupImage('b',false);
        assert.equal(reads,2);
        day=true;
        applyStartupImage('b',false);
        await tick();
        callbacks[2](null);
        await tick();
        assert.deepEqual(linksWritten,['latest','backup']);
        applyStartupImage('missing',false);
        await tick();
        applyStartupImage('missing',false);
        await tick();
        assert.equal(reads,5);
        navigator.userAgent='Android';
        applyStartupImage('c',true);
        assert.equal(reads,5);
      })().catch(e => {console.error(e); process.exitCode=1;});
      '''
    ]);
    expect(run.exitCode, 0, reason: run.stderr.toString());
  });

  test('same icon reuses its existing work, reset and failed reads can request it again', () async {
    final source = js.substring(js.indexOf('  function applyIcon(url)'), js.indexOf("  // The app's own start-up screen"));
    final run = await Process.run('node', [
      '-e',
      '''
      const assert = require('node:assert/strict');
      let iconRevision=0, appliedIcon, requests=0, manifestPath='manifest.json';
      const builtIn=[];
      function links(){return [];}
      function releaseManifest(){}
      function iconImage(){requests++;return Promise.resolve({});}
      function fetch(){return Promise.reject();}
      $source
      applyIcon('one');applyIcon('one');
      assert.equal(requests,1);
      applyIcon(null);applyIcon('one');
      assert.equal(requests,2);
      setImmediate(() => {applyIcon('one');assert.equal(requests,3);});
      '''
    ]);
    expect(run.exitCode, 0, reason: run.stderr.toString());
  });

  test('corner fill keeps the original four-neighbour bands and median on varied shapes', () async {
    final source = js.substring(js.indexOf('  function cleanCorners('), js.indexOf('  // The ground of the uploaded icon'));
    final run = await Process.run('node', [
      '-e',
      '''
      const assert = require('node:assert/strict');
      let pixels;
      const document = {createElement:()=>({ getContext:()=>({
        drawImage(){},getImageData(){return {data:pixels};},putImageData(){}
      })})};
      $source
      let seed=25;
      function rand(limit){seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed%limit;}
      for (const [w,h] of [[1,1],[2,18],[15,11],[25,31],[141,50],[512,98]]) {
        for(let trial=0;trial<6;trial++){
          const n=w*h;
          pixels=new Uint8Array(n*4);
          for(let i=0;i<n;i++){
            const edge=i%w<3 || i%w>=w-3 || i<2*w;
            const light=trial===0 || (trial!==1 && (edge || rand(10)<2));
            pixels.set(light ? [240,238,243,255] : [rand(90),rand(96),rand(85),255],i*4);
          }
          const expected=pixels.slice();
          const near=(i,set)=> (i%w>0 && set.has(i-1)) || (i%w+1<w && set.has(i+1)) ||
            set.has(i-w) || set.has(i+w);
          function grow(set,white){
            const out=new Set(set);
            for(let i=0;i<n;i++) if((!white || pixels[i*4]===240) && near(i,set)) out.add(i);
            return out;
          }
          let inside=new Set([0,w-1,n-w,n-1].filter(i=>pixels[i*4]===240));
          let count;
          do { count=inside.size; inside=grow(inside,true); } while (inside.size>count);
          const rim=Math.max(2,Math.round(w/128));
          for(let j=0;j<rim;j++) inside=grow(inside,false);
          let outer=inside;
          for(let j=0;j<rim+2;j++) outer=grow(outer,false);
          const band=[...outer].filter(i=>!inside.has(i));
          if(band.length) for(let ch=0;ch<3;ch++) {
            const values=band.map(i=>pixels[4*i+ch]).sort((a,b)=>a-b);
            for(const i of inside) expected[4*i+ch]=values[values.length>>1];
          }
          cleanCorners({width:w,height:h});
          assert.deepEqual(pixels,expected);
        }
      }
      '''
    ]);
    expect(run.exitCode, 0, reason: run.stderr.toString());
  });
}
