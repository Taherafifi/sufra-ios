// مفتاح الدالة: المقارنة بتحصل **جوّه القاعدة**، مش في الدالة.
//
// البصمتين في الـvault، والمفتاح الخام في أسرار كلاودفلير بس. الدالة بتبعت اللي وصلها
// (`candidate`) والمسار اللي جه منه (`via`) لـRPC اسمه `push_key_ok`، والقاعدة هي اللي
// بتقول أي مفتاح مقبول على أي مسار. يعني الدالة عمرها ما بتشوف المفتاح الصح، ومابتقراهوش من
// أي متغير بيئة: `PUSH_TRIGGER_KEY` و`PUSH_TRIGGER_KEY_OLD` مابقوش مقروءين في أي مكان هنا.
//
// مفيش مفتاح = مفيش قبول، وأي فشل (نداء وقع، رد مش 2xx، رد مش `true`) = مرفوض.

/// مقارنة بطول ثابت: الوقت اللي بتاخده ما بيعتمدش على أول حرف مختلف.
export function safeEq(a: unknown, b: unknown): boolean {
  const x = String(a == null ? '' : a);
  const y = String(b == null ? '' : b);
  if (!x || !y || x.length !== y.length) return false;
  let d = 0;
  for (let i = 0; i < x.length; i++) d |= x.charCodeAt(i) ^ y.charCodeAt(i);
  return d === 0;
}

/// المفتاح مقبول؟ السؤال بيتسأل للقاعدة، والإجابة `true` بس.
///
/// `via` بيحدد المسار: `header` = `x-push-key`، و`query` = `?k=` (الكرون القديم). القاعدة هي
/// اللي بتقرر إذا كان المفتاح ده مسموح على المسار ده، فمفيش «جديد» و«قديم» هنا خلاص.
///
/// **الفشل = مرفوض.** نداء وقع، أو رد مش 2xx، أو جسم مش `true` حرفيًا (نص، رقم، أوبجكت) —
/// كله بيرجع `false`. البوابة اللي بتفتح على أي غلط مش بوابة.
export async function keyOk(
  base: string,
  key: string,
  candidate: string,
  via: 'header' | 'query',
): Promise<boolean> {
  const c = String(candidate || '').trim();
  if (!c) return false;
  try {
    const r = await fetch(base + '/rest/v1/rpc/push_key_ok', {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        'apikey': key,
        'authorization': 'Bearer ' + key,
      },
      body: JSON.stringify({ candidate: c, via }),
    });
    if (!r.ok) return false;
    return (await r.json()) === true;
  } catch {
    return false;
  }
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
