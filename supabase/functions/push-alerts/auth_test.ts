// اختبار المفتاح والتوكن. بيشتغل في Deno (`deno test`) وفي Node (`node supabase/functions/push-alerts/auth_test.ts`).
import { keyOk, modeOf, pickByToken, pickByTokenAcross, subToken, safeEq, verdictOf, TEST_PAYLOAD } from './auth.ts';

const cases: [string, () => void | Promise<void>][] = [];
const test = (name: string, fn: () => void | Promise<void>) => cases.push([name, fn]);
const eq = (a: unknown, b: unknown, what: string) => {
  if (a !== b) throw new Error(what + ': ' + String(a) + ' ≠ ' + String(b));
};
const ok = (v: boolean, what: string) => { if (!v) throw new Error(what); };

// ---- المفتاح: المقارنة جوّه القاعدة (RPC `push_key_ok`)، والدالة مابتشوفش المفتاح الصح
const BASE = 'https://proj.supabase.co';
const SRV = 'service-role-key';

/// Stub لـfetch: بيسجّل كل نداء، ويرد باللي التست عايزه. `fetch` الحقيقي بيرجع مكانه في الآخر.
type Call = { url: string; init: any };
const withFetch = async (
  reply: (url: string, init: any) => Response | Promise<Response>,
  fn: (calls: Call[]) => Promise<void>,
) => {
  const saved = (globalThis as any).fetch;
  const calls: Call[] = [];
  (globalThis as any).fetch = async (url: any, init: any) => {
    calls.push({ url: String(url), init });
    return reply(String(url), init);
  };
  try {
    await fn(calls);
  } finally {
    (globalThis as any).fetch = saved;
  }
};

test('المفتاح بيتسأل للقاعدة — النداء والجسم والهيدرز', async () => {
  await withFetch(
    () => new Response('true'),
    async (calls) => {
      const v = await keyOk(BASE, SRV, '  candidate-1  ', 'header');
      ok(v, 'قاعدة قالت true والنتيجة كانت مرفوضة');
      eq(calls.length, 1, 'عدد النداءات');
      eq(calls[0].url, BASE + '/rest/v1/rpc/push_key_ok', 'عنوان الـRPC');
      eq(calls[0].init.method, 'POST', 'الطريقة');
      eq(calls[0].init.headers.apikey, SRV, 'apikey');
      eq(calls[0].init.headers.authorization, 'Bearer ' + SRV, 'authorization');
      const body = JSON.parse(calls[0].init.body);
      eq(body.candidate, 'candidate-1', 'المفتاح اتقطع من الفراغات');
      eq(body.via, 'header', 'المسار');
    },
  );
});

test('المسار `?k=` بيتبعت زي ما هو (`via=query`)', async () => {
  await withFetch(
    () => new Response('true'),
    async (calls) => {
      ok(await keyOk(BASE, SRV, 'old-cron-key', 'query'), 'مسار الاستعلام اترفض');
      eq(JSON.parse(calls[0].init.body).via, 'query', 'المسار');
    },
  );
});

test('قاعدة قالت false = مرفوض', async () => {
  await withFetch(
    () => new Response('false'),
    async () => { ok(!(await keyOk(BASE, SRV, 'wrong', 'header')), 'false اتحسب قبول'); },
  );
});

test('رد مش 2xx = مرفوض حتى لو جسمه true', async () => {
  await withFetch(
    () => new Response('true', { status: 500 }),
    async () => { ok(!(await keyOk(BASE, SRV, 'candidate', 'header')), '500 اتحسب قبول'); },
  );
});

test('جسم مش `true` حرفيًا = مرفوض (نص، رقم، أوبجكت)', async () => {
  for (const body of ['"true"', '1', '{}', 'null']) {
    await withFetch(
      () => new Response(body),
      async () => { ok(!(await keyOk(BASE, SRV, 'candidate', 'header')), 'جسم ' + body + ' اتحسب قبول'); },
    );
  }
});

test('النداء وقع = مرفوض، مش استثناء بيطلع', async () => {
  await withFetch(
    () => { throw new Error('network down'); },
    async () => { ok(!(await keyOk(BASE, SRV, 'candidate', 'header')), 'وقوع النداء اتحسب قبول'); },
  );
});

test('مفتاح فاضي = مرفوض من غير أي نداء', async () => {
  await withFetch(
    () => new Response('true'),
    async (calls) => {
      ok(!(await keyOk(BASE, SRV, '   ', 'header')), 'الفراغ اتحسب قبول');
      eq(calls.length, 0, 'نداء اتعمل على مفتاح فاضي');
    },
  );
});

test('ولا حرف من المفتاح بيتطبع في اللوج', async () => {
  const lines: string[] = [];
  const savedLog = console.log;
  console.log = (...args: any[]) => { lines.push(args.map(String).join(' ')); };
  try {
    await withFetch(
      () => new Response('true'),
      async () => { await keyOk(BASE, SRV, 'secret-candidate-xyz', 'header'); },
    );
  } finally {
    console.log = savedLog;
  }
  const leaked = lines.filter((l) => l.indexOf('secret-candidate-xyz') >= 0);
  eq(leaked.length, 0, 'المفتاح طلع في اللوج');
});

// ---- الأوضاع: force لوحده مابقاش يبعت لكل الأجهزة
test('force=1 من غير توكن = bad (400) — مش skip ومش تنفيذ', () => {
  const m = modeOf(true, '', 10);
  eq(m.mode, 'bad', 'الوضع');
  if (m.mode === 'bad') eq(m.error, 'force requires token', 'رسالة الرفض');
});

test('توكن من غير force=1 = bad (400) — token requires force=1', () => {
  const m = modeOf(false, 'tok', 3);
  eq(m.mode, 'bad', 'الوضع');
  if (m.mode === 'bad') eq(m.error, 'token requires force=1', 'رسالة الرفض');
});

test('force=1 + توكن مع بعض = وضع الاختبار، أي ساعة', () => {
  eq(modeOf(true, 'tok', 3).mode, 'test', 'الوضع');
  eq(modeOf(true, 'tok', 9).mode, 'test', 'الوضع الساعة ٩');
});

test('مفيش force ومفيش توكن وبره ٩ = skip', () => {
  const m = modeOf(false, '', 10);
  eq(m.mode, 'skip', 'الوضع');
  if (m.mode === 'skip') eq(m.hour, 10, 'الساعة');
});

test('مفيش force ومفيش توكن والساعة ٩ = digest', () => {
  eq(modeOf(false, '', 9).mode, 'digest', 'الوضع');
});

// ---- التوكن: مش العنوان نفسه
const SUBS = [
  { endpoint: 'https://push.example/one', keys: { p256dh: 'a', auth: 'b' } },
  { endpoint: 'https://push.example/two', keys: { p256dh: 'a', auth: 'b' } },
  { endpoint: 'https://push.example/three', keys: { p256dh: 'a', auth: 'b' } },
];

test('التوكن مش الـendpoint: ١٢ hex، ومابيحتويش العنوان', async () => {
  const t = await subToken(SUBS[0].endpoint);
  ok(/^[0-9a-f]{12}$/.test(t), 'شكل التوكن: ' + t);
  ok(!t.includes('push.example'), 'التوكن فيه جزء من العنوان');
  ok(!SUBS[0].endpoint.includes(t), 'العنوان فيه التوكن');
});

test('التوكن ثابت لنفس الـendpoint ومختلف بين جهازين', async () => {
  const a1 = await subToken(SUBS[0].endpoint);
  const a2 = await subToken(SUBS[0].endpoint);
  const b = await subToken(SUBS[1].endpoint);
  eq(a1, a2, 'نفس الـendpoint');
  ok(a1 !== b, 'جهازين ليهم نفس التوكن');
});

test('التوكن بيطابق اشتراك واحد بس', async () => {
  const t = await subToken(SUBS[1].endpoint);
  const got = await pickByToken(SUBS, t);
  eq(got.length, 1, 'عدد المطابقات');
  eq(got[0].endpoint, SUBS[1].endpoint, 'الاشتراك المطابق');
});

test('توكن مش مطابق لاشتراك واحد = صفر مطابقات (فالمسار بيرد 400)', async () => {
  eq((await pickByToken(SUBS, 'ffffffffffff')).length, 0, 'عدد المطابقات');
  eq((await pickByToken(SUBS, '')).length, 0, 'توكن فاضي');
});

test('نفس الـendpoint في كتيبتين = مطابقتين (فالمسار بيرد 400)', async () => {
  const t = await subToken(SUBS[0].endpoint);
  const rows = [
    { data: { pushSubs: [SUBS[0], SUBS[1]] } },
    { data: { pushSubs: [SUBS[0], SUBS[2]] } },
  ];
  const got = await pickByTokenAcross(rows, t);
  eq(got.length, 2, 'عدد المطابقات عبر الكتايب');
});

test('صفوف كتائب من غير pushSubs مابتكسرش', async () => {
  const t = await subToken(SUBS[2].endpoint);
  const rows = [{ data: {} }, { data: { pushSubs: [SUBS[2]] } }, {}];
  eq((await pickByTokenAcross(rows, t)).length, 1, 'عدد المطابقات');
});

test('حمولة الاختبار ثابتة بالحرف', () => {
  eq(TEST_PAYLOAD.title, 'سُفرة', 'العنوان');
  eq(TEST_PAYLOAD.body, 'اختبار', 'النص');
  eq(TEST_PAYLOAD.tag, 'sofra-test', 'الوسم');
  eq(TEST_PAYLOAD.badge, 0, 'الشارة');
  eq(TEST_PAYLOAD.urgency, 'high', 'الأهمية');
});

// ---- الحكم: gone مش فشل
test('اشتراك بيرجع gone = نجاح، والتقرير بيقول gone: 1', () => {
  const v = verdictOf(1, 0, 1, 0);
  ok(v.ok, 'gone اتحسب فشل: ' + v.why);
});

test('مختلط: ٢ وصلوا و١ gone من ٣ = نجاح', () => {
  ok(verdictOf(3, 2, 1, 0).ok, 'sent + gone = subs واتحسب فشل');
});

test('أي failed > 0 = فشل', () => {
  const v = verdictOf(3, 2, 0, 1);
  ok(!v.ok, 'failed اتحسب نجاح');
  eq(v.why, 'failed: 1', 'السبب');
});

test('اشتراك ساكت (مفيش endpoint/مفاتيح) = فشل، مش نجاح صامت', () => {
  ok(!verdictOf(3, 2, 0, 0).ok, 'اشتراك ساكت اتحسب نجاح');
});

test('صفر اشتراكات = مفيش حاجة تتبعت، مش فشل', () => {
  const v = verdictOf(0, 0, 0, 0);
  ok(v.ok, 'صفر اشتراكات اتحسب فشل');
  eq(v.why, 'nothing to send', 'السبب');
});

// التشغيل: Deno.test لو إحنا في Deno، وإلا عدّاد بسيط في Node.
const d: any = (globalThis as any).Deno;
if (d && typeof d.test === 'function') {
  for (const [name, fn] of cases) d.test(name, fn);
} else {
  let bad = 0;
  for (const [name, fn] of cases) {
    try { await fn(); console.log('ok   ' + name); }
    catch (e) { bad++; console.log('FAIL ' + name + ' — ' + (e && (e as Error).message)); }
  }
  console.log(bad ? bad + ' فشل من ' + cases.length : 'كل ال' + cases.length + ' نجحوا');
  if (bad) (globalThis as any).process.exit(1);
}
