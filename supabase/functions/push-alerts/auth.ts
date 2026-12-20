// مفتاح الدالة: الهيدر `x-push-key` بالمفتاح الجديد، والمسار القديم `?k=` بالمفتاح القديم بس.
//
// المفتاح القديم `PUSH_TRIGGER_KEY_OLD` موجود عشان التدوير ما يقطعش الكرون: لحظة النشر الكرون
// لسه بيبعت المفتاح القديم في `?k=`، فالمسار القديم لازم يفضل مقبول لحد ما الكرون يتحول للهيدر.
// مفيش مفتاح = مفيش قبول: مسار الكرون مقفول لو أي مفتاح فاضي.

const env = (k: string): string => {
  try {
    const d = (globalThis as any).Deno;
    if (d && d.env && typeof d.env.get === 'function') return d.env.get(k) || '';
  } catch (e) { /* مش Deno */ }
  try {
    const p = (globalThis as any).process;
    if (p && p.env) return p.env[k] || '';
  } catch (e) { /* مفيش process */ }
  return '';
};

/// مقارنة بطول ثابت: الوقت اللي بتاخده ما بيعتمدش على أول حرف مختلف.
export function safeEq(a: unknown, b: unknown): boolean {
  const x = String(a == null ? '' : a);
  const y = String(b == null ? '' : b);
  if (!x || !y || x.length !== y.length) return false;
  let d = 0;
  for (let i = 0; i < x.length; i++) d |= x.charCodeAt(i) ^ y.charCodeAt(i);
  return d === 0;
}

/// المفتاح مقبول من مكانين، وكل مكان ليه مفتاحه: الهيدر `x-push-key` بالمفتاح **الجديد**،
/// و`?k=` بالمفتاح **القديم** بس. مفيش تبادل: الجديد مايتقبلش في المسار القديم.
///
/// ليه: الترتيب وقت التدوير هو اللي بيحمي الكرون. لحظة النشر الكرون لسه بيبعت المفتاح القديم
/// في `?k=`، فالمسار القديم لازم يفضل على القديم. بعد ما الكرون يتحول للهيدر، `?k=` بيتشال
/// هو و`PUSH_TRIGGER_KEY_OLD` ويتقفل على الهيدر.
/// `keys` بيتحط في التست؛ في الدالة بيتقرا من أسرارها.
export function keyOk(
  req: Request,
  url: URL,
  keys?: { newKey?: string; oldKey?: string },
): boolean {
  const k = keys || { newKey: env('PUSH_TRIGGER_KEY'), oldKey: env('PUSH_TRIGGER_KEY_OLD') };
  const newKey = String(k.newKey || '');
  const oldKey = String(k.oldKey || '');
  const hdr = String(req.headers.get('x-push-key') || '').trim();
  const q = String(url.searchParams.get('k') || '').trim();
  // قياس مش استنتاج: بعد النشر بنعدّ ٢٤ ساعة ونشوف `query` بيصفر إمتى، وبعدها `?k=` يتشال.
  console.log('auth_path', hdr && newKey && safeEq(hdr, newKey) ? 'header' : (q && oldKey && safeEq(q, oldKey) ? 'query' : 'none'));
  if (hdr && newKey && safeEq(hdr, newKey)) return true;
  if (q && oldKey && safeEq(q, oldKey)) return true;
  return false;
}

/// توكن الاشتراك: مش العنوان نفسه. أول ١٢ حرف من SHA-256 بتاع الـendpoint، hex.
/// يعني التوكن بيعرّف الجهاز من غير ما العنوان (URL) يطلع في لوج أو في أي رد.
export async function subToken(endpoint: string): Promise<string> {
  const bytes = new TextEncoder().encode(String(endpoint || ''));
  const digest = await crypto.subtle.digest('SHA-256', bytes);
  const hex = Array.from(new Uint8Array(digest)).map(b => b.toString(16).padStart(2, '0')).join('');
  return hex.slice(0, 12);
}

/// الاشتراكات اللي توكنها يطابق `token` بالظبط. التوكن بييجي من الهيدر `x-push-token`.
export async function pickByToken<T extends { endpoint?: string }>(subs: T[], token?: string): Promise<T[]> {
  const t = String(token || '').trim();
  if (!t) return [];
  const list = Array.isArray(subs) ? subs : [];
  const out: T[] = [];
  for (const s of list) {
    if (!s || !s.endpoint) continue;
    if (await subToken(String(s.endpoint)) === t) out.push(s);
  }
  return out;
}

/// حمولة الاختبار: ثابتة بالحرف، مفيش أي بيانات من المستند.
export const TEST_PAYLOAD = {
  title: 'سُفرة',
  body: 'اختبار',
  tag: 'sofra-test',
  badge: 0,
  urgency: 'high',
};

export type Mode =
  | { mode: 'test' }
  | { mode: 'digest' }
  | { mode: 'skip'; hour: number }
  | { mode: 'bad'; error: string };

/// إيه اللي الطلب بيعمله. الاختبار محتاج **الاتنين مع بعض**: `force=1` و`x-push-token`.
/// كل واحد لوحده = 400: `force` بلا توكن بيبعت لكل الأجهزة، وتوكن بلا `force` بيبعت من غير
/// ما حد يطلب اختبار.
export function modeOf(force: boolean, token: string, hour: number): Mode {
  const t = String(token || '').trim();
  if (force && !t) return { mode: 'bad', error: 'force requires token' };
  if (t && !force) return { mode: 'bad', error: 'token requires force=1' };
  if (force && t) return { mode: 'test' };
  if (hour !== 9) return { mode: 'skip', hour };
  return { mode: 'digest' };
}

/// كل المطابقات على **كل** صفوف الكتائب، مش أول واحدة. التوكن اللي بيطابق أكتر من اشتراك
/// (في نفس الكتيبة أو في كتيبتين) مابيبعتش — التكرار بيتمسك مش بيتعدى.
export async function pickByTokenAcross(rows: any[], token: string): Promise<any[]> {
  const out: any[] = [];
  for (const row of rows || []) {
    const all = (row && row.data && Array.isArray(row.data.pushSubs)) ? row.data.pushSubs : [];
    out.push(...await pickByToken(all, token));
  }
  return out;
}

/// حكم التدوير: **gone مش فشل**. جهاز شال التطبيق = اشتراك ميت المفروض يتنضف، مش خطأ في الإرسال.
/// النجاح: كل اشتراك اترد عليه (sent + gone == subs) ومفيش ولا فشل. أي فشل = فشل، وأي اشتراك
/// ساكت (مفيش endpoint أو مفاتيح) = فشل كمان، لأنه اشتراك بايظ في المستند.
export function verdictOf(subs: number, sent: number, gone: number, failed: number): { ok: boolean; why: string } {
  const n = Number(subs) || 0;
  const s = Number(sent) || 0;
  const g = Number(gone) || 0;
  const f = Number(failed) || 0;
  if (f > 0) return { ok: false, why: 'failed: ' + f };
  if (n === 0) return { ok: true, why: 'nothing to send' };
  if (s + g === n) return { ok: true, why: 'every subscription was answered' };
  return { ok: false, why: 'answered ' + (s + g) + ' of ' + n };
}
