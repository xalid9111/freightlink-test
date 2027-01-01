import { test } from 'node:test';
import assert from 'node:assert/strict';
import { generateKeyPairSync, createVerify } from 'node:crypto';
import { accountJwt, appToken, endpointOk, fcmMessage, isGone, parseAccount, parseJob, payloadOf, safeUrl, topicOf } from './push.ts';

test('only the real push services are called', () => {
  assert.equal(endpointOk('https://fcm.googleapis.com/fcm/send/abc'), true);
  assert.equal(endpointOk('https://web.push.apple.com/QabcDEF'), true);
  assert.equal(endpointOk('https://updates.push.services.mozilla.com/wpush/v2/abc'), true);
  assert.equal(endpointOk('https://wns2-db5p.notify.windows.com/w/?token=abc'), true);
  assert.equal(endpointOk('http://fcm.googleapis.com/fcm/send/abc'), false);
  assert.equal(endpointOk('https://evil.example.com/fcm.googleapis.com/'), false);
  assert.equal(endpointOk('https://fcm.googleapis.com.evil.com/x'), false);
  assert.equal(endpointOk(42), false);
});

test('the job from the database', () => {
  const j = parseJob({
    id: '0b0e9d7e-3f2a-4f1b-9a1d-2c3b4a5d6e7f',
    kind: 'message',
    title: 'Əli',
    body: 'Yeni mesajınız var',
    url: '/#/chat/0b0e9d7e-3f2a-4f1b-9a1d-2c3b4a5d6e7f',
    tag: 'chat-0b0e9d7e-3f2a-4f1b-9a1d-2c3b4a5d6e7f',
    subscriptions: [{ endpoint: 'https://fcm.googleapis.com/x', p256dh: 'p', auth: 'a' }, { endpoint: 1 }],
  });
  assert.ok(j);
  assert.equal(j!.subscriptions.length, 1);
  assert.deepEqual(JSON.parse(payloadOf(j!)), {
    title: 'Əli',
    body: 'Yeni mesajınız var',
    url: '/#/chat/0b0e9d7e-3f2a-4f1b-9a1d-2c3b4a5d6e7f',
    tag: 'chat-0b0e9d7e-3f2a-4f1b-9a1d-2c3b4a5d6e7f',
    kind: 'message',
  });
  assert.equal(parseJob(null), null);
  assert.equal(parseJob({ id: 'not-a-uuid' }), null);
});

test('a notification opens only the app\'s own pages', () => {
  assert.equal(safeUrl('/#/admin-reports'), '/#/admin-reports');
  assert.equal(safeUrl('https://evil.example.com'), '/');
  assert.equal(safeUrl('/#/x"><script>'), '/');
  assert.equal(safeUrl(undefined), '/');
});

test('topic: at most 32 URL-safe characters, the same per chat', () => {
  const t = topicOf('chat-0b0e9d7e-3f2a-4f1b-9a1d-2c3b4a5d6e7f');
  assert.ok(t.length <= 32 && /^[A-Za-z0-9_-]+$/.test(t));
  assert.equal(t, topicOf('chat-0b0e9d7e-3f2a-4f1b-9a1d-2c3b4a5d6e7f'));
  assert.equal(topicOf('admin-reports'), 'admin-reports');
});

test('gone devices are 404 / 410 only', () => {
  assert.equal(isGone(410), true);
  assert.equal(isGone(404), true);
  assert.equal(isGone(429), false);
  assert.equal(isGone(undefined), false);
});

// web/push.js: the VAPID key (base64url, 87 characters) must become the
// 65-byte P-256 point — a wrong padding made iPhone's subscribe fail and the
// app said "not supported" (owner, 14.11.2026).
import { readFileSync } from 'node:fs';

test('web/push.js turns the VAPID public key into 65 bytes (padding)', () => {
  const src = readFileSync(new URL('../../../web/push.js', import.meta.url), 'utf8');
  const fn = src.match(/function key\(b64\) \{[\s\S]*?\n  \}/)![0];
  const strictAtob = (s: string) => {
    if (s.length % 4 !== 0 || /[^A-Za-z0-9+/=]/.test(s)) throw new Error('InvalidCharacterError');
    return Buffer.from(s, 'base64').toString('binary');
  };
  const key = new Function('atob', `${fn}; return key;`)(strictAtob) as (s: string) => Uint8Array;
  const real = 'BNh5xPZ_Mh03JcUv0wcGDkXsT6XZgSOeJhsa1Cpbfrfze3SSfHAlDNw6tNNV1wPpXR_wydtrMwQm2PN78ZIchpo';
  const k = key(real);
  assert.equal(k.length, 65);
  assert.equal(k[0], 4);
  for (const n of [86, 87, 88]) assert.doesNotThrow(() => key('A'.repeat(n)), `length ${n}`);
});

test('the Android app: its devices told apart from browsers', () => {
  const code = 'cAbC_12-xyz:APA91b' + 'x'.repeat(120);
  assert.equal(appToken(`https://fcm.googleapis.com/app/${code}`), code);
  assert.equal(endpointOk(`https://fcm.googleapis.com/app/${code}`), true);
  assert.equal(appToken(`https://fcm.googleapis.com/fcm/send/${code}`), null);
  assert.equal(appToken(`https://fcm.googleapis.com/wp/${code}`), null);
  assert.equal(appToken(`https://fcm.googleapis.com/app/${code}/../x`), null);
});

test('the Android app: the Firebase account and the signed request', async () => {
  const { privateKey, publicKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
  const pem = privateKey.export({ type: 'pkcs8', format: 'pem' }) as string;
  const a = parseAccount(JSON.stringify({ project_id: 'tirlink-1', client_email: 'x@y.iam.gserviceaccount.com', private_key: pem }));
  assert.ok(a);
  assert.equal(parseAccount(undefined), null);
  assert.equal(parseAccount('not json'), null);
  assert.equal(parseAccount('{"project_id":"a/b","client_email":"x","private_key":"y"}'), null);
  const [h, c, sig] = (await accountJwt(a!, 1000)).split('.');
  assert.equal(createVerify('RSA-SHA256').update(`${h}.${c}`).verify(publicKey, sig, 'base64url'), true);
  const claims = JSON.parse(Buffer.from(c, 'base64url').toString());
  assert.equal(claims.exp - claims.iat, 3600);
  assert.equal(claims.iss, 'x@y.iam.gserviceaccount.com');
});

test('the Android app: data only, all texts, high priority', () => {
  const j = parseJob({ id: '0b0e9d7e-3f2a-4f1b-9a1d-2c3b4a5d6e7f', kind: 'message', title: 'Əli', body: 'Yeni mesajınız var', url: '/#/messages', tag: 'chat-1' })!;
  const m = JSON.parse(fcmMessage('dev', j)).message;
  assert.equal(m.token, 'dev');
  assert.equal(m.notification, undefined);
  assert.equal(m.android.priority, 'HIGH');
  assert.deepEqual(m.data, { title: 'Əli', body: 'Yeni mesajınız var', url: '/#/messages', tag: 'chat-1', kind: 'message' });
});
