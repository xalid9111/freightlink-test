// TırLink Web Push service worker (SQL 0121, owner 14.11.2026).
// It handles push (show the notification) and notificationclick (open the
// right page) — and, since the owner's "A təsdiq" (07.12.2026: the iPhone
// Home Screen app downloaded the 1.9 MB main.dart.js on EVERY open, 1.8–3.4 s
// of the start), it keeps ONE file on the device: main.dart.js of the
// published version. Every other file (index.html, parts, pictures, texts,
// the server) still comes straight from the network.
// The version is read on every open from app_build.txt (the commit, written
// by deploy.yml); the kept copy is used only when it is of that version
// (main.dart.js carries the same commit), otherwise the new file is fetched
// and kept — so a new version reaches the phone at once. No app_build.txt
// (e.g. a local build), no answer within 3 s or a "reload" request = the
// network. Kill switch: APP_CACHE_ON = false removes the copy.
// pwa_guard.js keeps removing every other, old service worker.
var APP_CACHE_ON = true;
var APP_CACHE = 'tirlink-app-v1';
var APP_FILE = '/main.dart.js';

self.addEventListener('install', function () { self.skipWaiting(); });

self.addEventListener('activate', function (event) {
  event.waitUntil((async function () {
    try {
      var keys = await caches.keys();
      await Promise.all(keys.filter(function (k) {
        return /^tirlink-app-/.test(k) && (!APP_CACHE_ON || k !== APP_CACHE);
      }).map(function (k) { return caches.delete(k); }));
    } catch (e) {}
  })());
});

// The published version (the commit) or null: from the network, never older
// than this open; null after 3 s or on any error.
async function currentBuild() {
  var ctrl = typeof AbortController === 'function' ? new AbortController() : null;
  var timer;
  var deadline = new Promise(function (resolve) {
    timer = setTimeout(function () {
      resolve(null);
      if (ctrl) ctrl.abort();
    }, 3000);
  });
  var opts = { cache: 'no-store' };
  if (ctrl) opts.signal = ctrl.signal;
  try {
    var version = fetch('/app_build.txt?t=' + Date.now(), opts).then(function (r) {
      if (!r.ok) return null;
      return r.text().then(function (t) {
        t = (t || '').trim();
        return /^[0-9a-f]{7,40}$/.test(t) ? t : null;
      });
    });
    return await Promise.race([version, deadline]);
  } catch (e) {
    return null;
  } finally {
    clearTimeout(timer);
  }
}
// Keeps [res] (main.dart.js) as the copy of [build] — only when the file
// really is that version (it carries the commit as a string).
async function keep(build, res) {
  try {
    var text = await res.text();
    if (text.indexOf('"' + build + '"') < 0) return;
    var cache = await caches.open(APP_CACHE);
    await cache.put(APP_FILE, new Response(text, {
      headers: { 'Content-Type': 'text/javascript', 'X-TirLink-Build': build }
    }));
  } catch (e) {}
}

// Faster (owner, 07.12.2026: "Versiya nişanını da sürətləndir"): the
// version is asked for already when the page itself is opened (its
// navigation), so its answer is here by the time main.dart.js is asked for
// (~1 s later) instead of costing one more round trip then. The early answer
// is used only for that open (at most 10 s old); otherwise asked again.
var early = null;
function buildFor(now) {
  if (early && now - early.at < 10000) {
    var p = early.promise;
    early = null;
    return p;
  }
  return currentBuild();
}

async function appFile(event) {
  var req = event.request;
  if (req.cache === 'reload' || req.cache === 'no-store') return fetch(req);
  var pendingBuild = buildFor(Date.now());
  var hit;
  try {
    hit = await caches.match(APP_FILE, { cacheName: APP_CACHE });
  } catch (e) {}
  if (hit) {
    var build = await pendingBuild;
    if (build && hit.headers.get('X-TirLink-Build') === build) return hit;
  }
  // A cache miss cannot use the version to answer this request. Start the
  // download now and validate its contents before storing it for next time.
  var res = await fetch(req, { cache: 'no-store' });
  if (res.ok) {
    var copy = res.clone();
    event.waitUntil(pendingBuild.then(function (build) {
      return build ? keep(build, copy) : copy.body && copy.body.cancel();
    }));
  }
  return res;
}

self.addEventListener('fetch', function (event) {
  if (!APP_CACHE_ON) return;
  var req = event.request;
  if (req.method !== 'GET') return;
  if (req.mode === 'navigate') {
    // Only starts the version question; the page itself is not touched.
    early = { at: Date.now(), promise: currentBuild() };
    return;
  }
  var url;
  try { url = new URL(req.url); } catch (e) { return; }
  if (url.origin !== self.location.origin || url.pathname !== APP_FILE || url.search) return;
  event.respondWith(appFile(event).catch(function () { return fetch(req); }));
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
