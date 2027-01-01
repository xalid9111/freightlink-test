// Web Push (0121): the pure parts of push-send, tested with
// `node --experimental-strip-types --test supabase/functions/_shared/push_test.ts`.

/** Only the real push services (the same list as SQL _push_endpoint_ok). */
const PUSH_ENDPOINT =
  /^https:\/\/(fcm\.googleapis\.com|android\.googleapis\.com|updates\.push\.services\.mozilla\.com|push\.services\.mozilla\.com|web\.push\.apple\.com|[a-z0-9-]+\.push\.apple\.com|[a-z0-9.-]+\.notify\.windows\.com)\//;

export function endpointOk(endpoint: unknown): boolean {
  return typeof endpoint === 'string' && endpoint.length <= 1000 && PUSH_ENDPOINT.test(endpoint);
}

export interface PushDevice {
  endpoint: string;
  p256dh: string;
  auth: string;
}

export interface PushJob {
  id: string;
  kind: string;
  title: string;
  body: string;
  url: string;
  tag: string;
  subscriptions: PushDevice[];
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export function isUuid(x: unknown): x is string {
  return typeof x === 'string' && UUID.test(x);
}

function str(x: unknown, max: number): string {
  return typeof x === 'string' ? x.slice(0, max) : '';
}

/** push_outbox_take's answer → a job (null = nothing to send). */
export function parseJob(x: unknown): PushJob | null {
  if (!x || typeof x !== 'object') return null;
  const o = x as Record<string, unknown>;
  if (!isUuid(o.id)) return null;
  const subs = Array.isArray(o.subscriptions) ? o.subscriptions : [];
  return {
    id: o.id,
    kind: str(o.kind, 40),
    title: str(o.title, 120) || 'TırLink',
    body: str(o.body, 200),
    url: safeUrl(o.url),
    tag: str(o.tag, 80) || 'tirlink',
    subscriptions: subs
      .map((s) => s as Record<string, unknown>)
      .filter((s) => s && typeof s.endpoint === 'string' && typeof s.p256dh === 'string' && typeof s.auth === 'string')
      .map((s) => ({ endpoint: s.endpoint as string, p256dh: s.p256dh as string, auth: s.auth as string })),
  };
}

/** Only the app's own pages ("/#/chat/…"); anything else opens the start page. */
export function safeUrl(x: unknown): string {
  return typeof x === 'string' && /^\/#\/[A-Za-z0-9/_-]{0,180}$/.test(x) ? x : '/';
}

/** What the service worker receives (kept small: the push services allow ~4 KB). */
export function payloadOf(job: PushJob): string {
  return JSON.stringify({ title: job.title, body: job.body, url: job.url, tag: job.tag, kind: job.kind });
}

/**
 * The Topic header (≤ 32 URL-safe characters): an undelivered push with the
 * same topic is replaced, so an offline phone gets one per chat, not many.
 */
export function topicOf(tag: string): string {
  const clean = tag.replace(/[^A-Za-z0-9_-]/g, '');
  return clean.length <= 32 ? clean : clean.slice(clean.length - 32);
}

/** The device unsubscribed / expired: remove it. */
export function isGone(status: unknown): boolean {
  return status === 404 || status === 410;
}

// --- The Android app (owner, 01.01.2027): Firebase Cloud Messaging --------

/** The app's own devices (lib/core/notify/web_push_stub.dart), not a browser's. */
const APP_DEVICE = /^https:\/\/fcm\.googleapis\.com\/app\/([A-Za-z0-9_:-]{20,900})$/;

/** The phone's device code; null = a browser's address. */
export function appToken(endpoint: string): string | null {
  return APP_DEVICE.exec(endpoint)?.[1] ?? null;
}

export interface FcmAccount {
  project_id: string;
  client_email: string;
  private_key: string;
}

/** The service account file kept in the secret FCM_SERVICE_ACCOUNT (null = not set / broken). */
export function parseAccount(raw: string | undefined): FcmAccount | null {
  try {
    const o = JSON.parse(raw ?? '');
    const ok = [o.project_id, o.client_email, o.private_key].every((x) => typeof x === 'string' && x) &&
      /^[a-z0-9-]+$/.test(o.project_id);
    return ok ? { project_id: o.project_id, client_email: o.client_email, private_key: o.private_key } : null;
  } catch {
    return null;
  }
}

function b64url(x: string | ArrayBuffer): string {
  const bytes = typeof x === 'string' ? new TextEncoder().encode(x) : new Uint8Array(x);
  let s = '';
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

/** The signed request for Google's one-hour access key (RS256). */
export async function accountJwt(a: FcmAccount, nowSeconds: number): Promise<string> {
  const head = b64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claims = b64url(JSON.stringify({
    iss: a.client_email,
    scope: 'https://www.googleapis.com/auth/firebase.messaging',
    aud: 'https://oauth2.googleapis.com/token',
    iat: nowSeconds,
    exp: nowSeconds + 3600,
  }));
  const pem = a.private_key.replace(/-----[A-Z ]+-----/g, '').replace(/\s+/g, '');
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey('pkcs8', der, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign']);
  const sig = await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, new TextEncoder().encode(`${head}.${claims}`));
  return `${head}.${claims}.${b64url(sig)}`;
}

/** Data only: the app itself draws it (one per chat, "(+n)"; PushService.kt). */
export function fcmMessage(token: string, job: PushJob): string {
  return JSON.stringify({
    message: {
      token,
      data: { title: job.title, body: job.body, url: job.url, tag: job.tag, kind: job.kind },
      android: { priority: 'HIGH', ttl: '86400s' },
    },
  });
}
