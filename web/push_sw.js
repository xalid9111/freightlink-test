// TırLink's one service worker: Web Push (SQL 0121, owner 14.11.2026) and,
// since 22.12.2026 (owner: "ikona basıldığında ən sürətli açılış"), the APP
// SHELL: every file the first screen needs — the page, the engine's boot
// file, main.dart.js, its part files, fonts, the first pictures — is kept on
// the device, so an opening asks the network for none of them (before, only
// main.dart.js was kept and even that waited for the version answer).
//
// How a new version arrives: the page asks for a check a few seconds AFTER
// it has opened (pwa_guard.js: 'fl-shell-check'). app_build.txt (the commit,
// deploy.yml) names the published version, app_shell.json its files with
// their SHA-256. A new version is put together in its own cache — unchanged
// files are copied, changed ones downloaded, each one checked — and only a
// complete one becomes current: the NEXT opening shows it. An open page keeps
// the files of the version it was opened with (part files never mix).
// Everything else (texts, the server, other pages) goes to the network as
// before. Any doubt = the network. Kill switch: APP_CACHE_ON = false (the
// browser re-reads this file on every opening).
var APP_CACHE_ON = true;
var SHELL = 'tirlink-shell-';
var META = 'tirlink-meta-v1';
var CURRENT = '/__fl/current';
var CLIENT = '/__fl/client/';
var clientBuild = {}, openedAt = {};

self.addEventListener('install', function () { self.skipWaiting(); });

self.addEventListener('activate', function (event) {
  event.waitUntil((async function () {
    try {
      var keys = await caches.keys();
      await Promise.all(keys.filter(function (k) {
        // 'tirlink-app-…' = the one kept file of 07.12.2026.
        return /^tirlink-app-/.test(k) || (!APP_CACHE_ON && /^tirlink-(shell|meta)-/.test(k));
      }).map(function (k) { return caches.delete(k); }));
    } catch (e) {}
    // A newly published worker looks for the version itself too, so even a
    // kept page that cannot start any more is replaced for the next opening.
    await check();
  })());
});

async function readMeta(key) {
  var r = await (await caches.open(META)).match(key);
  return r ? r.text() : null;
}
async function writeMeta(key, value) {
  await (await caches.open(META)).put(key, new Response(value));
}

// The published version (the commit) or null: from the network, never older
// than this moment; null after 10 s or on any error.
function currentBuild() {
  var ctrl = new AbortController();
  var timer = setTimeout(function () { ctrl.abort(); }, 10000);
  return fetch('/app_build.txt?t=' + Date.now(), { cache: 'no-store', signal: ctrl.signal }).then(function (r) {
    clearTimeout(timer);
    if (!r.ok) return null;
    return r.text().then(function (t) {
      t = (t || '').trim();
      return /^[0-9a-f]{7,40}$/.test(t) ? t : null;
    });
  }).catch(function () { clearTimeout(timer); return null; });
}

async function sha256(buffer) {
  var d = new Uint8Array(await crypto.subtle.digest('SHA-256', buffer));
  return Array.prototype.map.call(d, function (b) { return (b < 16 ? '0' : '') + b.toString(16); }).join('');
}

// One file of the new version: the kept copy when it is the same file,
// otherwise the network's — accepted only when it is exactly the listed one.
async function bring(cache, old, path, sha) {
  var kept = old && await old.match(path);
  if (kept && kept.headers.get('X-FL-Sha') === sha) { await cache.put(path, kept); return; }
  // no-cache: the browser's own copy after asking the server (no second
  // download of what this visit has just fetched).
  var r = await fetch(path === '/index.html' ? '/' : path, { cache: 'no-cache' });
  if (!r.ok) throw new Error(path + ' ' + r.status);
  var type = r.headers.get('Content-Type') || 'application/octet-stream';
  var body = await r.arrayBuffer();
  if (await sha256(body) !== sha) throw new Error(path + ' changed');
  await cache.put(path, new Response(body, { headers: { 'Content-Type': type, 'X-FL-Sha': sha } }));
}

var checking = null;
function check() {
  if (!checking) checking = update().catch(function () {}).then(function () { checking = null; });
  return checking;
}

async function update() {
  if (!APP_CACHE_ON) return;
  var build = await currentBuild();
  if (!build) return;
  var cur = await readMeta(CURRENT);
  if (cur === build && await (await caches.open(SHELL + cur)).match('/index.html')) return;
  var r = await fetch('/app_shell.json?t=' + Date.now(), { cache: 'no-store' });
  if (!r.ok) return;
  var list = await r.json();
  if (!list || list.build !== build || !list.files || !list.files['/index.html'] || !list.files['/main.dart.js']) return;
  var name = SHELL + build;
  await caches.delete(name);
  var cache = await caches.open(name), old = cur ? await caches.open(SHELL + cur) : null;
  try {
    var paths = Object.keys(list.files), next = 0;
    var worker = async function () {
      while (next < paths.length) { var p = paths[next++]; await bring(cache, old, p, list.files[p]); }
    };
    await Promise.all([worker(), worker(), worker()]);
  } catch (e) {
    await caches.delete(name);
    throw e;
  }
  await writeMeta(CURRENT, build);
}

// Versions no open page uses any more leave the device.
async function sweep(cur) {
  try {
    var used = {}, live = {};
    used[cur] = true;
    (await self.clients.matchAll({ type: 'window', includeUncontrolled: true })).forEach(function (c) { live[c.id] = true; });
    var meta = await caches.open(META);
    await Promise.all((await meta.keys()).map(async function (req) {
      var path = new URL(req.url).pathname;
      if (path.indexOf(CLIENT) !== 0) return;
      var id = path.slice(CLIENT.length);
      // A page being opened right now is not in the list yet.
      if (live[id] || Date.now() - (openedAt[id] || 0) < 30000) used[await (await meta.match(req)).text()] = true;
      else { delete clientBuild[id]; delete openedAt[id]; await meta.delete(req); }
    }));
    var checkingNow = checking;
    (await caches.keys()).forEach(function (k) {
      if (k.indexOf(SHELL) === 0 && !used[k.slice(SHELL.length)] && !checkingNow) caches.delete(k);
    });
  } catch (e) {}
}

// The page itself: the kept one at once.
async function page(event) {
  try {
    var cur = await readMeta(CURRENT);
    var hit = cur && await (await caches.open(SHELL + cur)).match('/index.html');
    if (hit) {
      var id = event.resultingClientId;
      if (id) {
        clientBuild[id] = cur;
        openedAt[id] = Date.now();
        event.waitUntil(writeMeta(CLIENT + id, cur).then(function () { return sweep(cur); }));
        return hit;
      }
    }
  } catch (e) {}
  return fetch(event.request);
}

// A file of a page that was opened from the shell: the same version's copy.
async function file(event, path) {
  try {
    var id = event.clientId;
    var build = clientBuild[id] || (id && await readMeta(CLIENT + id));
    if (build) {
      clientBuild[id] = build;
      var hit = await (await caches.open(SHELL + build)).match(path);
      if (hit) return hit;
    }
  } catch (e) {}
  return fetch(event.request);
}

self.addEventListener('fetch', function (event) {
  if (!APP_CACHE_ON) return;
  var req = event.request;
  if (req.method !== 'GET' || req.headers.has('range')) return;
  var url;
  try { url = new URL(req.url); } catch (e) { return; }
  if (url.origin !== self.location.origin) return;
  if (req.mode === 'navigate') {
    // Only the app; /haqqimizda/, privacy.html … are plain pages.
    if (url.pathname === '/' || url.pathname === '/index.html') event.respondWith(page(event));
    return;
  }
  if (url.search || req.cache === 'reload' || req.cache === 'no-store' || !event.clientId) return;
  if (!/\.(js|json|bin|ttf|otf|woff2?|png|webp|jpg)$/.test(url.pathname) || /\/i18n\//.test(url.pathname)) return;
  event.respondWith(file(event, url.pathname));
});

self.addEventListener('message', function (event) {
  if (event.data === 'fl-shell-check') event.waitUntil(check());
});

self.addEventListener('push', function (event) {
  var d = {};
  try { d = event.data ? event.data.json() : {}; } catch (e) { d = { body: event.data ? event.data.text() : '' }; }
  var title = d.title || 'TırLink';
  var tag = d.tag || 'tirlink';
  var url = (typeof d.url === 'string' && d.url.indexOf('/#/') === 0) ? d.url : '/';
  event.waitUntil((async function () {
    // The same chat again: one notification with a count instead of many.
    var count = 1;
    try {
      var old = await self.registration.getNotifications({ tag: tag });
      if (old && old.length && old[0].data && old[0].data.count) count = old[0].data.count + 1;
    } catch (e) {}
    var body = d.body || '';
    if (count > 1) body = body + ' (+' + (count - 1) + ')';
    await self.registration.showNotification(title, {
      body: body,
      tag: tag,
      renotify: true,
      icon: 'icons/Icon-192.png',
      badge: 'icons/Icon-192.png',
      data: { url: url, count: count }
    });
  })());
});

self.addEventListener('notificationclick', function (event) {
  event.notification.close();
  var url = (event.notification.data && event.notification.data.url) || '/';
  event.waitUntil((async function () {
    var list = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
    for (var i = 0; i < list.length; i++) {
      var c = list[i];
      try {
        c.postMessage({ type: 'fl-open', url: url });
        if ('focus' in c) return c.focus();
      } catch (e) {}
    }
    if (self.clients.openWindow) return self.clients.openWindow(url);
  })());
});
