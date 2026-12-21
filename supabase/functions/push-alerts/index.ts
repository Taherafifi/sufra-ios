// سُفرة push alerts — المصدر المنشور (نسخة ١٣) هو المصدر الوحيد للملف ده.
// sha256 الأصل: dc49277932885ef64f382e22e7777f2a8adf3f0ca5cd7f9225251bd81e909a25
// المولّد sofra-push.mjs **مفقود**: مش في الريبو ولا عند أي حد. السطر اللي كان بيقول
// «generated from sofra-push.mjs, do not edit by hand» اتشال لأنه بيشاور على ملف مش موجود،
// ومكانه السطور دي: التعديل هنا، والملف المنشور على سوبابيز يتطابق مع اللي في الريبو بعد أي تعديل.
// Web Push payload encryption (RFC 8291, aes128gcm) + VAPID (RFC 8292)
// on WebCrypto only, so the same file runs in a Supabase Edge Function (Deno)
// and in Node for tests.
//
// التحصين: المفتاح الجديد من الهيدر `x-push-key`، والقديم من `?k=` (auth.ts)، و`token` بيحصر الإرسال في اشتراك واحد.
import { keyOk, modeOf, pickByTokenAcross, verdictOf, TEST_PAYLOAD } from './auth.ts';

const enc = new TextEncoder();

const b64uToBytes = s =>
  Uint8Array.from(atob(String(s).replace(/-/g, '+').replace(/_/g, '/')), c => c.charCodeAt(0));

const bytesToB64u = b => {
  let s = '';
  for (let i = 0; i < b.length; i++) s += String.fromCharCode(b[i]);
  return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
};

const concat = (...parts) => {
  const n = parts.reduce((a, p) => a + p.length, 0);
  const out = new Uint8Array(n);
  let o = 0;
  for (const p of parts) { out.set(p, o); o += p.length; }
  return out;
};

async function hkdfExtract(salt, ikm) {
  const key = await crypto.subtle.importKey('raw', salt, { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
  return new Uint8Array(await crypto.subtle.sign('HMAC', key, ikm));
}

async function hkdfExpand(prk, info, len) {
  const key = await crypto.subtle.importKey('raw', prk, { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
  const t = new Uint8Array(await crypto.subtle.sign('HMAC', key, concat(info, new Uint8Array([1]))));
  return t.slice(0, len);
}

// Encrypts one push payload. `asPrivate` (base64url d) and `asPublic` (base64url
// uncompressed point) are only supplied by the RFC 8291 test vector; in normal
// use a fresh application-server key pair is generated per message.
async function encryptPayload({ uaPublic, authSecret, payload, salt, asPrivate, asPublic }) {
  const ua = b64uToBytes(uaPublic);
  const auth = b64uToBytes(authSecret);
  const s = salt ? b64uToBytes(salt) : crypto.getRandomValues(new Uint8Array(16));

  let privKey, pubRaw;
  if (asPrivate && asPublic) {
    pubRaw = b64uToBytes(asPublic);
    const jwk = {
      kty: 'EC', crv: 'P-256', d: asPrivate,
      x: bytesToB64u(pubRaw.slice(1, 33)), y: bytesToB64u(pubRaw.slice(33, 65)),
      ext: true,
    };
    privKey = await crypto.subtle.importKey('jwk', jwk, { name: 'ECDH', namedCurve: 'P-256' }, false, ['deriveBits']);
  } else {
    const kp = await crypto.subtle.generateKey({ name: 'ECDH', namedCurve: 'P-256' }, true, ['deriveBits']);
    privKey = kp.privateKey;
    pubRaw = new Uint8Array(await crypto.subtle.exportKey('raw', kp.publicKey));
  }

  const uaKey = await crypto.subtle.importKey('raw', ua, { name: 'ECDH', namedCurve: 'P-256' }, false, []);
  const ecdh = new Uint8Array(await crypto.subtle.deriveBits({ name: 'ECDH', public: uaKey }, privKey, 256));

  const prkKey = await hkdfExtract(auth, ecdh);
  const ikm = await hkdfExpand(prkKey, concat(enc.encode('WebPush: info\u0000'), ua, pubRaw), 32);
  const prk = await hkdfExtract(s, ikm);
  const cek = await hkdfExpand(prk, enc.encode('Content-Encoding: aes128gcm\u0000'), 16);
  const nonce = await hkdfExpand(prk, enc.encode('Content-Encoding: nonce\u0000'), 12);

  const aes = await crypto.subtle.importKey('raw', cek, { name: 'AES-GCM' }, false, ['encrypt']);
  const plain = concat(typeof payload === 'string' ? enc.encode(payload) : payload, new Uint8Array([2]));
  const ct = new Uint8Array(await crypto.subtle.encrypt({ name: 'AES-GCM', iv: nonce }, aes, plain));

  const rs = new Uint8Array(4);
  new DataView(rs.buffer).setUint32(0, 4096);
  return concat(s, rs, new Uint8Array([pubRaw.length]), pubRaw, ct);
}

async function vapidHeader({ endpoint, subject, privateD, publicRaw, expiresIn = 12 * 3600 }) {
  const aud = new URL(endpoint).origin;
  const now = Math.floor(Date.now() / 1000);
  const header = { typ: 'JWT', alg: 'ES256' };
  const claims = { aud, exp: now + expiresIn, sub: subject };
  const signingInput = bytesToB64u(enc.encode(JSON.stringify(header))) + '.' + bytesToB64u(enc.encode(JSON.stringify(claims)));
  const pub = b64uToBytes(publicRaw);
  const jwk = { kty: 'EC', crv: 'P-256', d: privateD, x: bytesToB64u(pub.slice(1, 33)), y: bytesToB64u(pub.slice(33, 65)), ext: true };
  const key = await crypto.subtle.importKey('jwk', jwk, { name: 'ECDSA', namedCurve: 'P-256' }, false, ['sign']);
  const sig = new Uint8Array(await crypto.subtle.sign({ name: 'ECDSA', hash: 'SHA-256' }, key, enc.encode(signingInput)));
  return 'vapid t=' + signingInput + '.' + bytesToB64u(sig) + ', k=' + publicRaw;
}

// Sends one notification to one subscription. Returns {ok, status, gone}.
async function sendPush(sub, payload, vapid) {
  const body = await encryptPayload({
    uaPublic: sub.keys.p256dh,
    authSecret: sub.keys.auth,
    payload: JSON.stringify(payload),
  });
  const auth = await vapidHeader({ endpoint: sub.endpoint, ...vapid });
  const res = await fetch(sub.endpoint, {
    method: 'POST',
    headers: {
      'Content-Encoding': 'aes128gcm',
      'Content-Type': 'application/octet-stream',
      'Content-Length': String(body.length),
      TTL: '86400',
      Urgency: payload.urgency || 'normal',
      Authorization: auth,
    },
    body,
  });
  const gone = res.status === 404 || res.status === 410;
  return { ok: res.ok, status: res.status, gone };
}
// The alerts سُفرة already computes in the app, ported so the same wording and
// the same numbers can be produced on the server from the synced state.
// Mirrors index.html: nz, UF/uInfo/canConv/convQ, stock(), stockI(), consRate(), alerts().

const nz = s => String(s == null ? '' : s)
  .replace(/[\u064B-\u0652\u0640]/g, '')
  .replace(/[أإآ]/g, 'ا').replace(/ة/g, 'ه').replace(/ى/g, 'ي').trim();

const UF = {
  'كيلو': ['w', 1], 'كجم': ['w', 1], 'كيلوجرام': ['w', 1], 'جرام': ['w', .001], 'جم': ['w', .001], 'غرام': ['w', .001], 'طن': ['w', 1000],
  'لتر': ['v', 1], 'مل': ['v', .001], 'مللي': ['v', .001],
  'قطعه': ['c', 1], 'قطع': ['c', 1], 'حبه': ['c', 1], 'دسته': ['c', 12], 'دزينه': ['c', 12],
};
const uInfo = u => UF[nz(u || '')] || null;
const canConv = (a, b) => a === b || (!!uInfo(a) && !!uInfo(b) && uInfo(a)[0] === uInfo(b)[0]);
const convQ = (q, from, to) => {
  const a = uInfo(from), b = uInfo(to);
  return (a && b && a[0] === b[0]) ? q * a[1] / b[1] : q;
};

const num = v => Math.max(0, parseFloat(v) || 0);
const f = n => (Math.round(n * 100) / 100).toLocaleString('en-US');

const cairoToday = () => new Intl.DateTimeFormat('en-CA', { timeZone: 'Africa/Cairo' }).format(new Date());
function addDays(s, n) {
  const d = new Date(s + 'T12:00:00Z');
  d.setUTCDate(d.getUTCDate() + n);
  return d.toISOString().slice(0, 10);
}

function stock(S) {
  const m = {}, bl = {};
  let ix = 0;
  (S.buys || []).forEach(b => {
    if (b.k == 'm' || b.k === 'gas') return;
    const s = m[b.item] = m[b.item] || { item: b.item, unit: b.unit, q: 0, ppu: 0, ratio: 0 };
    const q = convQ(b.qty, b.unit, s.unit);
    s.q += q; s.ppu = b.total / q;
    if (b.cnt) s.ratio = b.cnt / q;
    (bl[b.item] = bl[b.item] || []).push({ d: b.d || '', i: ix++, q, c: b.total / q });
  });
  const u = Object.assign({}, S.used || {});
  (S.meals || []).forEach(mm => (mm.ings || []).forEach(x => { if (x.s != 'i') u[x.n] = (u[x.n] || 0) + (x.use !== undefined ? x.use : x.q); }));
  (S.waste || []).forEach(w => { if (w.src == 'b') u[w.item] = (u[w.item] || 0) + w.qty; });
  Object.keys(m).forEach(k => { m[k].q = m[k].q - (u[k] || 0) + ((S.adj || {})[k] || 0); });
  Object.keys(m).forEach(k => {
    const s = m[k], L = (bl[k] || []).sort((a, b) => a.d < b.d ? -1 : a.d > b.d ? 1 : a.i - b.i);
    const bought = L.reduce((a, x) => a + x.q, 0);
    const last = s.ppu;
    let cons = bought - s.q;
    const R = [];
    for (const x of L) { let q = x.q; if (cons > 0) { const t = Math.min(q, cons); q -= t; cons -= t; } if (q > 1e-9) R.push({ d: x.d, q, c: x.c }); }
    if (cons < -1e-9) R.push({ d: '', q: -cons, c: last });
    s.lots = R;
    s.val = R.reduce((a, x) => a + x.q * x.c, 0);
    if (s.q > 1e-9 && s.val > 0) s.ppu = s.val / s.q;
  });
  return m;
}

function stockI(S) {
  const m = {};
  (S.iss || []).forEach(b => {
    if (b.k == 'm' || b.k === 'gas') return;
    const s = m[b.item] = m[b.item] || { item: b.item, unit: b.unit, q: 0, ratio: 0 };
    const q = convQ(b.qty, b.unit, s.unit);
    s.q += q;
    if (b.cnt) s.ratio = b.cnt / q;
  });
  const u = Object.assign({}, S.usedI || {});
  (S.meals || []).forEach(mm => (mm.ings || []).forEach(x => { if (x.s == 'i') u[x.n] = (u[x.n] || 0) + (x.use !== undefined ? x.use : x.q); }));
  (S.waste || []).forEach(w => { if (w.src == 'i') u[w.item] = (u[w.item] || 0) + w.qty; });
  Object.keys(m).forEach(k => { m[k].q = m[k].q - (u[k] || 0) + ((S.adjI || {})[k] || 0); });
  return m;
}

function consRate(S, today) {
  const from = addDays(today, -14);
  const use = { b: {}, i: {} };
  let first = today;
  (S.arch || []).concat(S.meals || []).forEach(m => {
    if (!m.ings || !m.date || m.date < from) return;
    if (m.date < first) first = m.date;
    m.ings.forEach(x => { const o = use[x.s == 'i' ? 'i' : 'b']; o[x.n] = (o[x.n] || 0) + (x.use !== undefined ? x.use : x.q); });
  });
  const span = Math.max(3, Math.min(14, Math.round((new Date(today) - new Date(first)) / 864e5) + 1));
  return { use, span };
}

// اللي اتصرف في آخر يوم: بيتحسب منه اللي خلص فعلاً في اليوم ده، مش كل صنف واقف على صفر
function recentUse(S, today, days = 1) {
  const since = addDays(today, -days);
  const u = {};
  const add = (s, n, q) => { const k = s + ':' + n; u[k] = (u[k] || 0) + (Number(q) || 0); };
  (S.arch || []).concat(S.meals || []).forEach(m => {
    if (!m || !m.date || String(m.date) < since) return;
    (m.ings || []).forEach(x => { if (x && x.n) add(x.s == 'i' ? 'i' : 'b', x.n, x.use !== undefined ? x.use : x.q); });
  });
  (S.waste || []).forEach(w => { if (w && w.d && String(w.d) >= since && w.item) add(w.src == 'i' ? 'i' : 'b', w.item, w.qty); });
  return u;
}

// Same checks and wording as alerts() in the app, minus the HTML escaping.
function alerts(S, today) {
  const out = [];
  const K = stock(S), KI = stockI(S), { use, span } = consRate(S, today), recent = recentUse(S, today);
  [['b', K], ['i', KI]].forEach(([s, Z]) => Object.keys(Z).forEach(k => {
    const q = Z[k].q, rate = (use[s][k] || 0) / span, tag = k + (s == 'i' ? ' (صرف)' : '');
    if (q <= 1e-6) {
      /* «خلص» بتتقال مرة واحدة: بس لو كان فيه منه حاجة وخلص في آخر يوم.
         الصنف اللي واقف على صفر من أيام مش بيتكرر تاني، ومش بيتحوّل لتحذير «هيخلص بعد يوم». */
      if (q + (recent[s + ':' + k] || 0) > 0.005) out.push({ l: 'bad', t: tag + ' خلص' });
      return;
    }
    if (rate > 0 && q / rate < 3) out.push({ l: 'warn', t: tag + ' هيخلص بعد حوالي ' + Math.max(1, Math.round(q / rate)) + ' يوم (' + f(q) + ' ' + Z[k].unit + ' باقي)' });
  }));
  const by = {};
  (S.buys || []).forEach(b => { (by[b.item] = by[b.item] || []).push(b); });
  Object.keys(by).forEach(k => {
    const base = by[k][0].unit;
    const a = by[k].filter(b => canConv(b.unit, base));
    if (a.length < 2) return;
    const l = a[a.length - 1], q = a[a.length - 2];
    const lu = l.total / convQ(l.qty, l.unit, base), pu = q.total / convQ(q.qty, q.unit, base);
    if (pu > 0 && lu / pu > 1.1) out.push({ l: 'warn', t: 'سعر ' + k + ' زاد من ' + f(pu) + ' إلى ' + f(lu) + ' (+' + Math.round((lu / pu - 1) * 100) + '%)' });
  });
  return out;
}

// الأرقام اليومية: نفس حساب الخزنة اللي في التطبيق، عشان الرقم يطابق اللي هو شايفه
const dnum = v => { const n = Number(v); return Number.isFinite(n) ? n : 0; };
const phOfM = m => (m && m.sub) ? 0 : dnum(m && m.total) / Math.max(1, ((m && m.eaters) || []).length + dnum(m && m.g && m.g.n));
function drawer(S) {
  const per = dnum(S.per), deps = S.deps || [];
  const depRows = id => deps.filter(x => x && x.o === id);
  const reqOf = o => { const r = (o && o.req !== undefined && o.req !== null && o.req !== '') ? dnum(o.req) : dnum(S.fee); return r > 0 ? Math.round(r * 100) / 100 : 0; };
  const depOf = o => (o && o.dep !== undefined) ? dnum(o.dep) : reqOf(o);
  const depSum = (id, cashOnly, unfolded) => Math.round(depRows(id).reduce((a, r) => a + (((!cashOnly || r.cash) && (!unfolded || !r.folded)) ? dnum(r.a) : 0), 0) * 100) / 100;
  const depCashT = (S.officers || []).reduce((a, o) => a + Math.min(depOf(o), depSum(o.id, true, true)), 0) + (S.offGone || []).reduce((a, x) => a + dnum(x.dep), 0);
  const guestCash = (S.meals || []).filter(m => m && m.g && m.g.mode === 'c').reduce((a, m) => a + dnum(m.g.n) * phOfM(m), 0);
  const mvIn = (S.mv || []).filter(x => x.dir === 'in').reduce((a, x) => a + dnum(x.a), 0);
  const mvOut = (S.mv || []).filter(x => x.dir === 'out').reduce((a, x) => a + dnum(x.a), 0);
  const pays = (S.pays || []).reduce((a, p) => a + dnum(p.a), 0);
  const paidBuys = (S.buys || []).filter(b => dnum(b.p) === per && !b.cu).reduce((a, b) => a + dnum(b.paid), 0);
  const adv = (S.cl || []).filter(x => x.k === 'adv' && dnum(x.p) === per).reduce((a, x) => a + dnum(x.a), 0);
  const ret = (S.cl || []).filter(x => x.k === 'ret' && dnum(x.p) === per).reduce((a, x) => a + dnum(x.a), 0);
  const sp = (S.sp || []).filter(x => dnum(x.p) === per).reduce((a, x) => a + dnum(x.a), 0);
  const shIn = (S.short || []).flatMap(x => (x.pays || [])).filter(c => dnum(c.p) === per).reduce((a, c) => a + dnum(c.a), 0);
  return dnum(S.cash0) + guestCash + depCashT + mvIn - mvOut + pays - paidBuys - adv + ret - sp - dnum(S.gas) - dnum(S.misc) + shIn;
}
// نفس دفتر الخزنة اللي شاشة اليومية في التطبيق بتحسب منه (ledgerRows + dayLines)
function dayFlow(S, d) {
  const P = dnum(S.per), perFrom = S.perStart || ((S.meals || []).map(m => m.date).filter(Boolean).sort()[0]) || d;
  const on = x => String(x || '') === d;
  let inn = 0, out = 0;
  (S.pays || []).forEach(p => { if (on(p.d)) inn += dnum(p.a); });
  (S.deps || []).filter(r => r && r.cash && !r.folded && dnum(r.a) > 0).forEach(r => { if (on(r.d || perFrom)) inn += dnum(r.a); });
  (S.meals || []).filter(m => m && m.g && m.g.mode === 'c').forEach(m => { if (on(m.date)) inn += dnum(m.g.n) * phOfM(m); });
  (S.cl || []).filter(x => dnum(x.p) === P && (x.k === 'adv' || x.k === 'ret')).forEach(x => {
    if (!on(x.d)) return;
    if (x.k === 'adv') out += dnum(x.a); else inn += dnum(x.a);
  });
  (S.buys || []).filter(b => dnum(b.p) === P && !b.cu && dnum(b.paid) > 0).forEach(b => { if (on(b.d)) out += dnum(b.paid); });
  (S.sp || []).filter(s2 => dnum(s2.p) === P).forEach(s2 => { if (on(s2.d)) out += dnum(s2.a); });
  (S.short || []).flatMap(x => (x.pays || [])).filter(c => dnum(c.p) === P).forEach(c => { if (on(c.d)) inn += dnum(c.a); });
  (S.mv || []).filter(x => dnum(x.p) === P).forEach(x => { if (!on(x.d)) return; if (x.dir === 'in') inn += dnum(x.a); else out += dnum(x.a); });
  if (dnum(S.gas)) { if (on(S.gasD || perFrom)) out += dnum(S.gas); }
  if (dnum(S.misc)) { if (on(S.miscD || perFrom)) out += dnum(S.misc); }
  const rd = x => Math.round(x * 100) / 100;
  return { inc: rd(inn), out: rd(out), net: rd(inn - out) };
}

// What goes in the notification: the day's numbers, then the alerts if there are any.
// Always returns a message, so the 9am push goes out every day, never silent.
function digest(S, today = cairoToday()) {
  const items = alerts(S || {}, today);
  const rank = { bad: 0, warn: 1 };
  items.sort((a, b) => (rank[a.l] ?? 2) - (rank[b.l] ?? 2));
  const K = stock(S || {});
  const sv = Object.keys(K).reduce((a, k) => a + Math.max(0, K[k].q) * K[k].ppu, 0);
  const y = addDays(today, -1);
  const { inc, out } = dayFlow(S || {}, y);
  const net = inc - out;
  const line1 = 'امبارح: دخل ' + f(inc) + ' · خرج ' + f(out) + ' · الصافي ' + (net < 0 ? '-' : '') + f(Math.abs(net));
  const line2 = 'دلوقتي: الخزنة ' + f(drawer(S || {})) + ' · البضاعة ' + f(sv);
  const shown = items.slice(0, 2).map(x => x.t);
  const more = items.length - shown.length;
  const line3 = items.length ? (shown.join(' · ') + (more > 0 ? ' · و' + more + ' كمان' : '')) : 'مفيش تنبيهات النهاردة';
  return {
    title: 'سُفرة',
    body: line1 + '\n' + line2 + '\n' + line3,
    badge: items.length,
    tag: 'sofra-alerts',
    urgency: (items.length && items[0].l === 'bad') ? 'high' : 'normal',
  };
}

// ===== function (v6: digest + live events + officer push: decision & mention) =====
/* المفاتيح بقت في أسرار الدالة (function secrets)، مش في الكود ولا في الريبو */
const envGet = (k, d = '') => { try { return Deno.env.get(k) || d; } catch (e) { return d; } };
const VAPID = {
  privateD: envGet('VAPID_PRIVATE_D'),
  publicRaw: envGet('VAPID_PUBLIC_RAW'),
  subject: envGet('VAPID_SUBJECT', 'https://sufra-mis.pages.dev/')
};
// المفتاح مابقاش هنا: `keyOk` في auth.ts، والمقارنة نفسها جوّه القاعدة (RPC `push_key_ok`)

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'POST, GET, OPTIONS',
  'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-client-info, x-supabase-api-version, x-push-key, x-push-token',
  'Access-Control-Max-Age': '86400'
};
const reply = (o, s = 200) => new Response(JSON.stringify(o), { status: s, headers: { 'Content-Type': 'application/json; charset=utf-8', ...CORS } });
const cairoHour = () => Number(new Intl.DateTimeFormat('en-GB', { timeZone: 'Africa/Cairo', hour: '2-digit', hour12: false }).format(new Date()));
const isUuid = (s) => typeof s === 'string' && /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(s);
const clip = (s, n) => String(s == null ? '' : s).replace(/\s+/g, ' ').trim().slice(0, n);
const money = (a) => { const n = Number(a); return String(Number.isFinite(n) ? Math.round(n * 100) / 100 : 0); };

function decodeJwt(t) {
  try {
    const p = t.split('.')[1];
    if (!p) return null;
    const b = p.replace(/-/g, '+').replace(/_/g, '/');
    return JSON.parse(atob(b + '='.repeat((4 - (b.length % 4)) % 4)));
  } catch (e) { return null; }
}

async function sendToSubs(subs, payload, self) {
  let sent = 0, gone = 0, failed = 0, last = 0; const goneEndpoints = [];
  for (const sub of subs) {
    if (!sub || !sub.endpoint || !sub.keys || !sub.keys.p256dh || !sub.keys.auth) continue;
    if (self && sub.endpoint === self) continue;
    try {
      const res = await sendPush(sub, payload, VAPID);
      if (res.ok) sent++; else if (res.gone) { gone++; goneEndpoints.push(sub.endpoint); } else { failed++; last = res.status; }
    } catch (e) { failed++; }
  }
  return { sent, gone, failed, lastStatus: last, goneEndpoints };
}

// A live event (a payment request or a chat message) reported by the app.
// Authorised by the caller's own Supabase user token: no secret in the page.
async function eventMode(req, base, key) {
  const auth = req.headers.get('Authorization') || '';
  const claims = decodeJwt(auth.startsWith('Bearer ') ? auth.slice(7) : '');
  if (!claims || claims.role !== 'authenticated' || !isUuid(claims.sub)) return reply({ error: 'unauthorized' }, 401);

  let b;
  try { b = await req.json(); } catch (e) { return reply({ error: 'bad json' }, 400); }
  const type = b && b.type;
  const id = Number(b && b.id);
  const TYPES = ['request', 'chat', 'decision', 'mention'];
  if (TYPES.indexOf(type) < 0 || !Number.isInteger(id) || id <= 0) return reply({ error: 'bad body' }, 400);
  const self = typeof b.selfEndpoint === 'string' ? b.selfEndpoint : '';

  const H = { apikey: key, Authorization: 'Bearer ' + key, 'Content-Type': 'application/json' };
  const rest = async (path, init) => {
    const r = await fetch(base + '/rest/v1/' + path, { ...(init || {}), headers: { ...H, ...((init && init.headers) || {}) } });
    const t = await r.text();
    let j = null; try { j = t ? JSON.parse(t) : null; } catch (e) { j = null; }
    return { ok: r.ok, status: r.status, body: j, text: t };
  };

  // who is calling
  const mem = await rest('members?select=battalion_id,role&user_id=eq.' + claims.sub + '&limit=1');
  if (!mem.ok || !Array.isArray(mem.body) || !mem.body.length) return reply({ error: 'not a member' }, 403);
  const battalion = mem.body[0].battalion_id;
  const role = mem.body[0].role;

  let payload, kind = type;

  if (type === 'chat') {
    const m = await rest('messages?select=id,battalion_id,user_id,sender_name,body,deleted_at&id=eq.' + id + '&limit=1');
    if (!m.ok || !Array.isArray(m.body) || !m.body.length) return reply({ error: 'no such message' }, 404);
    const row = m.body[0];
    if (row.battalion_id !== battalion) return reply({ error: 'wrong battalion' }, 403);
    if (row.user_id !== claims.sub) return reply({ error: 'not your message' }, 403);
    if (row.deleted_at) return reply({ error: 'deleted' }, 409);
    payload = {
      title: clip(row.sender_name, 40) || 'رسالة جديدة',
      body: clip(row.body, 120) || 'رسالة جديدة في الشات',
      badge: 1,
      tag: 'sofra-chat',
      urgency: 'high'
    };
  } else {
    const r = await rest('payment_requests?select=id,battalion_id,officer_ref,user_id,officer_name,amount,note,status&id=eq.' + id + '&limit=1');
    if (!r.ok || !Array.isArray(r.body) || !r.body.length) return reply({ error: 'no such request' }, 404);
    const row = r.body[0];
    if (row.battalion_id !== battalion) return reply({ error: 'wrong battalion' }, 403);
    if (row.status !== 'pending') return reply({ error: 'not pending', status: row.status }, 409);
    if (row.user_id !== claims.sub && role !== 'officer') return reply({ error: 'not your request' }, 403);
    const pend = await rest('payment_requests?select=id&battalion_id=eq.' + battalion + '&status=eq.pending');
    const count = Array.isArray(pend.body) ? pend.body.length : 1;
    const note = clip(row.note, 60);
    payload = {
      title: 'طلب سداد جديد',
      body: clip(row.officer_name, 40) + ' طلب ' + money(row.amount) + ' جنيه' + (note ? ' — ' + note : ''),
      badge: count,
      tag: 'sofra-req-' + id,
      urgency: 'high'
    };
  }

  let targetSubs = null;
  if (type === 'mention') {
    const m = await rest('messages?select=id,battalion_id,user_id,sender_name,body,deleted_at,mentions&id=eq.' + id + '&limit=1');
    if (!m.ok || !Array.isArray(m.body) || !m.body.length) return reply({ error: 'no such message' }, 404);
    const row = m.body[0];
    if (row.battalion_id !== battalion) return reply({ error: 'wrong battalion' }, 403);
    if (row.user_id !== claims.sub) return reply({ error: 'not your message' }, 403);
    if (row.deleted_at) return reply({ error: 'deleted' }, 409);
    const targets = (Array.isArray(row.mentions) ? row.mentions : []).filter(u => isUuid(u) && u !== claims.sub);
    if (!targets.length) return reply({ ok: true, kind, skipped: 'no mentions' });
    payload = {
      title: clip(row.sender_name, 40) + ' ذكرك',
      body: clip(row.body, 140) || 'منشن في الشات',
      tag: 'sofra-men-' + id,
      urgency: 'high',
      url: '/?m=' + id
    };
    const got = await rest('push_subs?select=endpoint,p256dh,auth&user_id=in.(' + targets.join(',') + ')');
    targetSubs = (got.ok && Array.isArray(got.body)) ? got.body.map(x => ({ endpoint: x.endpoint, keys: { p256dh: x.p256dh, auth: x.auth } })) : [];
  } else if (type === 'decision') {
    if (role !== 'owner' && role !== 'deputy') return reply({ error: 'not a manager' }, 403);
    const r = await rest('payment_requests?select=id,battalion_id,user_id,officer_name,amount,confirmed_amount,status&id=eq.' + id + '&limit=1');
    if (!r.ok || !Array.isArray(r.body) || !r.body.length) return reply({ error: 'no such request' }, 404);
    const row = r.body[0];
    if (row.battalion_id !== battalion) return reply({ error: 'wrong battalion' }, 403);
    if (row.status !== 'confirmed' && row.status !== 'rejected') return reply({ error: 'not decided', status: row.status }, 409);
    if (!isUuid(row.user_id)) return reply({ error: 'no target' }, 409);
    const amount = money(row.confirmed_amount != null ? row.confirmed_amount : row.amount);
    payload = {
      title: row.status === 'confirmed' ? 'طلب سدادك اتأكد ✓' : 'طلب سدادك اترفض',
      body: amount + ' جنيه' + (row.status === 'confirmed' ? ' — اتقيدت في حسابك' : ''),
      tag: 'sofra-dec-' + id,
      urgency: 'high',
      url: '/?pr=1'
    };
    const got = await rest('push_subs?select=endpoint,p256dh,auth&user_id=eq.' + row.user_id);
    targetSubs = (got.ok && Array.isArray(got.body)) ? got.body.map(x => ({ endpoint: x.endpoint, keys: { p256dh: x.p256dh, auth: x.auth } })) : [];
  }

  // one notification per real row, forever: a retry or a replay sends nothing
  const log = await rest('push_log?on_conflict=kind,ref_id', {
    method: 'POST',
    headers: { Prefer: 'resolution=ignore-duplicates,return=representation' },
    body: JSON.stringify([{ kind, ref_id: id, battalion_id: battalion }])
  });
  if (!log.ok) return reply({ error: 'log failed', status: log.status, body: log.text.slice(0, 300) }, 500);
  if (!Array.isArray(log.body) || !log.body.length) return reply({ ok: true, kind, skipped: 'duplicate' });

  let subs = targetSubs;
  if (!subs) {
    const bd = await rest('battalion_data?select=data&battalion_id=eq.' + battalion + '&limit=1');
    subs = (bd.ok && Array.isArray(bd.body) && bd.body[0] && bd.body[0].data && Array.isArray(bd.body[0].data.pushSubs)) ? bd.body[0].data.pushSubs : [];
  }
  if (!subs.length) return reply({ ok: true, kind, subs: 0, sent: 0, why: 'no subscriptions' });

  const out = await sendToSubs(subs, payload, self);
  if (out.goneEndpoints && out.goneEndpoints.length) {
    try { await rest('push_subs?endpoint=in.(' + out.goneEndpoints.map(e => '"' + String(e).replace(/"/g, '') + '"').join(',') + ')', { method: 'DELETE' }); } catch (e) {}
  }
  delete out.goneEndpoints;
  return reply({ ok: true, kind, subs: subs.length, ...out, body: payload.body });
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: CORS });
  const u = new URL(req.url);
  const base = Deno.env.get('SUPABASE_URL');
  const key = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!base || !key) return reply({ error: 'missing SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY' }, 500);

  // the cron's path, with the key that never leaves the server
  /* المفتاح: الهيدر `x-push-key` أو `?k=` (الكرون القديم)، والاتنين بيتسألوا للقاعدة عن طريق
     `push_key_ok` — هي اللي بتعرف أي مفتاح مقبول على أي مسار. مفيش مفتاح = مسار الكرون مقفول،
     والطلب بيروح لمسار الأحداث اللي بيتحقق من توكن المستخدم. */
  const hdr = (req.headers.get('x-push-key') || '').trim();
  const q = (u.searchParams.get('k') || '').trim();
  const ok = hdr ? await keyOk(base, key, hdr, 'header')
                 : (q ? await keyOk(base, key, q, 'query') : false);
  // قياس مش استنتاج: بعد النشر بنعدّ ٢٤ ساعة ونشوف `query` بيصفر إمتى، وبعدها `?k=` يتشال.
  // اللي بيتطبع المسار المقبول بس — ولا حرف من المفتاح.
  console.log('auth_path', ok ? (hdr ? 'header' : 'query') : 'none');
  if (!ok) return await eventMode(req, base, key);

  const force = u.searchParams.get('force') === '1';
  // التوكن في الهيدر مش في العنوان: العنوان بيتسجل في اللوجات وفي تاريخ المتصفح، والتوكن
  // بيخص جهاز واحد. والتوكن مش الـendpoint نفسه — أول ١٢ حرف من SHA-256 بتاعه (auth.ts).
  const token = (req.headers.get('x-push-token') || '').trim();
  const hour = cairoHour();
  const mode = modeOf(force, token, hour);
  if (mode.mode === 'bad') return reply({ error: mode.error }, 400);
  if (mode.mode === 'skip') return reply({ ok: true, skipped: 'outside 09:00 Cairo', hour });

  let rows = [];
  try {
    const r = await fetch(base + '/rest/v1/battalion_data?select=*', { headers: { apikey: key, Authorization: 'Bearer ' + key } });
    if (!r.ok) return reply({ error: 'read battalion_data failed', status: r.status, body: (await r.text()).slice(0, 400) }, 500);
    rows = await r.json();
  } catch (e) {
    return reply({ error: 'read failed', message: String(e) }, 500);
  }

  // مسار التوكن: حمولة ثابتة، وهدف واحد بالظبط، ومن غير أي بيانات من المستند.
  if (mode.mode === 'test') {
    // كل المطابقات على كل الكتائب، وبعدها الحكم: واحدة بالظبط = إرسال، غير كده 400.
    const matches = await pickByTokenAcross(rows, token);
    if (!matches.length) return reply({ error: 'token matches no subscription' }, 400);
    if (matches.length > 1) return reply({ error: 'token matches more than one subscription' }, 400);
    const out = await sendToSubs(matches, TEST_PAYLOAD, '');
    // العناوين مش بتطلع في أي رد: `goneEndpoints` بيتشال قبل الرد
    delete out.goneEndpoints;
    // الـgone في الاختبار معناه الجهاز ده مابقاش موجود — الرد بيقوله بدل ما يعديه نجاح صامت
    const v = verdictOf(1, out.sent, out.gone, out.failed);
    return reply({ ok: v.ok, test: true, subs: 1, ...out, verdict: v.ok ? 'ok' : 'failed',
                   why: v.why, body: TEST_PAYLOAD.body }, v.ok ? 200 : 502);
  }

  const today = cairoToday();
  const report = [];
  for (const row of rows) {
    const S = (row && row.data) || {};
    const subs = Array.isArray(S.pushSubs) ? S.pushSubs : [];
    const msg = digest(S, today);
    if (!subs.length) { report.push({ subs: 0, sent: 0, gone: 0, failed: 0, verdict: 'ok', why: 'no subscriptions' }); continue; }
    if (!msg) { report.push({ subs: subs.length, sent: 0, gone: 0, failed: 0, verdict: 'ok', why: 'no alerts' }); continue; }

    const out = await sendToSubs(subs, msg, '');
    // **gone مش فشل**: جهاز شال التطبيق اشتراكه ميت. الحكم: كل اشتراك اترد عليه ومفيش فشل.
    // العناوين مش بتطلع في التقرير — `goneEndpoints` بيتشال قبل الرد.
    delete out.goneEndpoints;
    const v = verdictOf(subs.length, out.sent, out.gone, out.failed);
    report.push({ subs: subs.length, ...out, verdict: v.ok ? 'ok' : 'failed', why: v.why, body: msg.body });
  }
  // حكم الران كله من حكم صفوفه: أي صف فشل = الرد فشل، عشان الكرون ما يسجلش «نجح» وهو مش ناجح
  const allOk = report.every(r => r.verdict === 'ok');
  return reply({ ok: allOk, today, hour, report }, allOk ? 200 : 502);
});
