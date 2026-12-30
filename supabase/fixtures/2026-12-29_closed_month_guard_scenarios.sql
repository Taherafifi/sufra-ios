-- سيناريوهات حارس الشهر المقفول — محاكية، وبتتشغّل على قاعدة فيها بيانات كمان: كل ران بيكتب
-- صفوفه هو في نطاق معرّفات `f1f1f1f1-…` (تحت)، فمابيلمسش صفوف ران قديم ولا بيصادمها.
--
-- بتتأكد من كل فرع في `2026-12-29_closed_month_guard.sql`: الإضافة والتعديل والحذف في الشهر
-- المقفول بيترفضوا، سطر التصحيح الموسوم بيعدّي، الغلق والفتح برّه الحارس، والصف المتكرر اللي اتشال
-- واحد منه بيتحسب (فرق multiset مش مجموعات).
--
-- التشغيل (psql): الـ`ON_ERROR_STOP` مسؤولية المتصل، مفيش أوامر psql جوه الملف:
--   psql -v ON_ERROR_STOP=1 -f migrations/2026-12-29_closed_month_guard.sql \
--        -f fixtures/2026-12-29_closed_month_guard_scenarios.sql
-- التشغيل (Supabase SQL editor أو أي عميل SQL): جسم الميجريشن الأول، وبعده الملف ده كامل — الملف
-- SQL خالص، فالمحرر بيقبله زي ما هو. أي فشل بيرمي استثناء (`raise exception 'FAIL …'`) والملف بيقف عنده.
--
-- **النمو:** كل ران بيضيف ٦ صفوف في `public.battalions` + ٦ في `public.battalion_data` = ١٢ صف، ومفيش
-- أي حذف أو تنظيف. **ممنوع** أي سقف بالحذف، وممنوع مسح صف قديم (قرار الناظر في seq300/٤)، والقاعدة
-- بتكبر والأرقام بتتراكم. الملف بيطبع الأعداد قبل وبعد في نفس الران (`select 'before' …` في الأول
-- و`select 'after' …` في الآخر) — والقاعدة كلها في `docs/TEST-COUNTS.md`.

-- ===== حارس المشروع: قبل أي كتابة أو `create or replace` =====
-- الفيكستشر بيكتب صفوف، فممنوع يتشغّل على قاعدة غلط. الحارس بيشترط حاجتين:
--   ١) حارس الشهر المقفول (`closed_month_guard`) موجود على `public.battalion_data` — يعني الميجريشن
--      مطبّق هنا. الإنتاج مش مطبّق عليه، فالتشغيل بيقف هناك.
--   ٢) إذن صريح من اللي بيشغّل، قبل الملف: `select set_config('sufra.fixture_target', 'nlqpjugzpwtkxwvsemjj', false);`
--      (أو `'local'` على PG محلي). الملف **مابيحطّش الإذن ده بنفسه** — لازم يكون فعل مقصود قبله.
-- الحد المعروف: Supabase مابيوفّرش من SQL أي إعداد باسم المشروع (`supabase.project_ref` رجع NULL على
-- التجريبي)، فمفيش طريقة من جوه القاعدة تتأكد من الـref. أقرب حاجة ممكنة: أثر الميجريشن + إذن صريح.
do $guard$
begin
  if coalesce(current_setting('sufra.fixture_target', true), '') not in ('nlqpjugzpwtkxwvsemjj', 'local') then
    raise exception 'fixture_refused_no_target'
      using detail = 'شغّل الأول: select set_config(''sufra.fixture_target'', ''nlqpjugzpwtkxwvsemjj'', false); (أو ''local'')';
  end if;
  if to_regclass('public.battalion_data') is null
     or not exists (select 1 from pg_trigger
                     where tgname = 'closed_month_guard' and not tgisinternal
                       and tgrelid = to_regclass('public.battalion_data')) then
    raise exception 'fixture_refused_no_guard'
      using detail = 'حارس الشهر المقفول مش مطبّق على القاعدة دي — الفيكستشر ما بيشغّلش على قاعدة مفيهاش الحارس';
  end if;
end $guard$;


create table if not exists public.battalion_data (
  battalion_id uuid primary key,
  version integer not null,
  data jsonb not null
);

-- ===== تقرير الأعداد: قبل وبعد =====
-- قرار الناظر في seq300 (٤): مفيش سقف بالحذف، وممنوع مسح صف قديم. كل ران بيطبع أعداد الجدولين
-- قبل أي كتابة وبعد آخر كتابة. الدالة بتقرا `battalions` بس لو موجود (على PG محلي مش موجود).
-- المتوقع بعد الران: +٦/+٦ — أي فرق تاني وقفة.
create or replace function public.fixture_counts(p_phase text)
returns table (phase text, battalions bigint, battalion_data bigint,
               fixture_battalions bigint, fixture_data bigint)
language plpgsql as $fc$
declare b bigint; fb bigint; d bigint; fd bigint;
begin
  if to_regclass('public.battalions') is null then
    b := null; fb := null;
  else
    execute 'select count(*) from public.battalions' into b;
    execute $q$select count(*) from public.battalions where id::text like 'f1f1f1f1-%'$q$ into fb;
  end if;
  execute 'select count(*) from public.battalion_data' into d;
  execute $q$select count(*) from public.battalion_data where battalion_id::text like 'f1f1f1f1-%'$q$ into fd;
  return query select p_phase, b, d, fb, fd;
end $fc$;

select * from public.fixture_counts('before');

-- **معرّفات كل ران جديدة، في نطاق محجوز للفيكستشر.** المستندات بتاخد `f1f1f1f1-…`، والذيل بيتغيّر
-- كل ران (من توكن الران). يعني الران بيكتب صفوف جديدة دايمًا، ومابيلمسش ولا بيصادم صفوف ران قديم —
-- والفيكستشر يتشغّل تاني وتالت على نفس القاعدة من غير حذف ولا truncate.
select set_config('sufra.fixture_run', gen_random_uuid()::text, false);

create or replace function public.fixture_id(p_n int) returns uuid
language sql stable as $fid$
  select ('f1f1f1f1-0000-4000-8000-' || substr(md5(coalesce(current_setting('sufra.fixture_run', true), 'default') || ':' || p_n::text), 1, 12))::uuid
$fid$;

-- الأب في `public.battalions` لو الطاولة موجودة (على قاعدة المشروع المفتاح الأجنبي بيفرضه، وعلى
-- PG محلي الطاولة مش موجودة فالسطر بيتخطى). `do nothing` عشان إعادة التشغيل ماتقعش.
-- العدد **ستة** بالظبط: دول المستندات اللي السيناريوهات بتستخدمها (١ مقفول، ٢ متكرر، ٣ مفتوح،
-- ٤ لسيناريو ١٢، ٥ و٦ لسيناريوهات التصحيح). أي رقم أكبر بيزرع آباء مالهمش مستندات.
do $seed$
begin
  if to_regclass('public.battalions') is not null then
    insert into public.battalions (id, name)
    select public.fixture_id(n), 'اختبار حارس الشهر المقفول ' || n from generate_series(1, 6) n
    on conflict (id) do nothing;
  end if;
end $seed$;

-- مستند مقفول: الفترة المفتوحة 4، والمقفول 3، وفيه صفوف في الاتنين
create or replace function public.fixture_closed(p_id uuid) returns void
language sql as $f$
  insert into public.battalion_data(battalion_id, version, data) values (p_id, 100, $doc$
  {"schema":1,"bid":"b-1","per":4,"perStart":"2026-12-01","locked":true,
   "closeUndo":{"per":3,"label":"شهر 3","at":1,"st":"{}"},
   "months":[{"per":3,"approved":true}],
   "officers":[{"id":"o1","name":"محمود"}],
   "pays":[{"id":"p1","a":100,"d":"2026-12-05","p":3},
           {"id":"p2","a":50,"d":"2026-12-20","p":4}],
   "meals":[{"id":"m1","p":3,"d":"2026-12-04","total":30}],
   "odue":[{"o":"o1","a":100,"why":"غلطة ترحيل","per":3,"corr":true}],
   "buys":[],"spends":[],"trash":[]}
  $doc$::jsonb);
$f$;

-- مستند مقفول فيه صف متكرر حرفيًا مرتين في الشهر المقفول (لاختبار فرق multiset)
create or replace function public.fixture_duplicate(p_id uuid) returns void
language sql as $f$
  insert into public.battalion_data(battalion_id, version, data) values (p_id, 100, $doc$
  {"schema":1,"bid":"b-1","per":4,"perStart":"2026-12-01","locked":true,
   "closeUndo":{"per":3,"label":"شهر 3","at":1,"st":"{}"},
   "months":[{"per":3,"approved":true}],
   "officers":[{"id":"o1","name":"محمود"}],
   "pays":[{"id":"p1","a":100,"d":"2026-12-05","p":3},
           {"id":"p1","a":100,"d":"2026-12-05","p":3}],
   "meals":[],"odue":[],"buys":[],"spends":[],"trash":[]}
  $doc$::jsonb);
$f$;

-- مستند مفتوح (قبل القفل)
create or replace function public.fixture_open(p_id uuid) returns void
language sql as $f$
  insert into public.battalion_data(battalion_id, version, data) values (p_id, 100, $doc$
  {"schema":1,"bid":"b-1","per":3,"perStart":"2026-11-01","locked":false,
   "officers":[{"id":"o1","name":"محمود"}],
   "pays":[{"id":"p1","a":100,"d":"2026-11-05","p":3}],
   "meals":[],"odue":[],"buys":[],"spends":[],"trash":[]}
  $doc$::jsonb);
$f$;

-- ١) إضافة صف مؤرخ في الشهر المقفول
select public.fixture_closed(public.fixture_id(1));

do $$
declare refused boolean := false;
begin
  begin
    update public.battalion_data set version = version + 1,
      data = jsonb_set(data, '{pays}', (data->'pays') || '[{"id":"x1","a":5,"d":"2026-12-06","p":3}]'::jsonb)
     where battalion_id = public.fixture_id(1);
  exception when others then refused := (sqlerrm like '%closed_month_readonly%');
  end;
  if not refused then raise exception 'FAIL ١: صف مؤرخ في الشهر المقفول اتضاف وعدّى'; end if;
end $$;

-- ٢) إضافة صف في الفترة المفتوحة — بتعدّي
do $$
declare v_rows int;
begin
  update public.battalion_data set version = version + 1,
    data = jsonb_set(data, '{pays}', (data->'pays') || '[{"id":"x2","a":5,"d":"2026-12-21","p":4}]'::jsonb)
   where battalion_id = public.fixture_id(1);
  get diagnostics v_rows = row_count;
  if v_rows = 0 then
    raise exception 'FAIL ٢: مفيش صف اتحدّث — المستند اللي السيناريو بيفترضه مش موجود';
  end if;
end $$;

-- ٣) إضافة سطر تصحيح موسوم في الشهر المقفول — بيعدّي
do $$
declare v_rows int;
begin
  update public.battalion_data set version = version + 1,
    data = jsonb_set(data, '{odue}', (data->'odue') || '[{"o":"o1","a":-100,"why":"عكس","per":3,"corr":true}]'::jsonb)
   where battalion_id = public.fixture_id(1);
  get diagnostics v_rows = row_count;
  if v_rows = 0 then
    raise exception 'FAIL ٣: مفيش صف اتحدّث — المستند اللي السيناريو بيفترضه مش موجود';
  end if;
end $$;

-- ٤) إضافة سطر في الشهر المقفول بلا وسم تصحيح — مرفوض (حتى لو فيه `why`)


do $$
declare refused boolean := false;
begin
  begin
    update public.battalion_data set version = version + 1,
      data = jsonb_set(data, '{odue}', (data->'odue') || '[{"o":"o1","a":50,"why":"سبب","per":3}]'::jsonb)
     where battalion_id = public.fixture_id(1);
  exception when others then refused := (sqlerrm like '%closed_month_readonly%');
  end;
  if not refused then raise exception 'FAIL ٤: سطر بلا وسم تصحيح عدّى في شهر مقفول'; end if;
end $$;

-- ٥) تعديل صف قائم في الشهر المقفول (المبلغ) — مرفوض


do $$
declare refused boolean := false;
begin
  begin
    update public.battalion_data set version = version + 1,
      data = jsonb_set(data, '{meals}', '[{"id":"m1","p":3,"d":"2026-12-04","total":999}]'::jsonb)
     where battalion_id = public.fixture_id(1);
  exception when others then refused := (sqlerrm like '%closed_month_readonly%');
  end;
  if not refused then raise exception 'FAIL ٥: صف في الشهر المقفول اتعدّل وعدّى'; end if;
end $$;

-- ٦) حذف صف من الشهر المقفول — مرفوض


do $$
declare refused boolean := false;
begin
  begin
    update public.battalion_data set version = version + 1,
      data = jsonb_set(data, '{meals}', '[]'::jsonb)
     where battalion_id = public.fixture_id(1);
  exception when others then refused := (sqlerrm like '%closed_month_readonly%');
  end;
  if not refused then raise exception 'FAIL ٦: صف من الشهر المقفول اتشال وعدّى'; end if;
end $$;

-- ٧) حذف صف في الفترة المفتوحة — بيعدّي
do $$
declare v_rows int;
begin
  update public.battalion_data set version = version + 1,
    data = jsonb_set(data, '{pays}', (data->'pays') - 1)
   where battalion_id = public.fixture_id(1);
  get diagnostics v_rows = row_count;
  if v_rows = 0 then
    raise exception 'FAIL ٧: مفيش صف اتحدّث — المستند اللي السيناريو بيفترضه مش موجود';
  end if;
end $$;

-- ٨) صف متكرر حرفيًا مرتين، واحد منهم اتشال — مرفوض (فرق multiset مش مجموعات)
select public.fixture_duplicate(public.fixture_id(2));

do $$
declare refused boolean := false;
begin
  begin
    update public.battalion_data set version = version + 1,
      data = jsonb_set(data, '{pays}', '[{"id":"p1","a":100,"d":"2026-12-05","p":3}]'::jsonb)
     where battalion_id = public.fixture_id(2);
  exception when others then refused := (sqlerrm like '%closed_month_readonly%');
  end;
  if not refused then raise exception 'FAIL ٨: الصف المتكرر اتشال واحد منه وعدّى (فرق مجموعات)'; end if;
end $$;

-- ٩) الغلق نفسه: مستند مفتوح بقى مقفول — بيعدّي
select public.fixture_open(public.fixture_id(3));

do $$
declare v_rows int;
begin
  update public.battalion_data set version = version + 1,
    data = data || '{"locked":true,"per":4,"perStart":"2026-12-01",
                     "closeUndo":{"per":3,"label":"شهر 3","at":2,"st":"{}"}}'::jsonb
   where battalion_id = public.fixture_id(3);
  get diagnostics v_rows = row_count;
  if v_rows = 0 then
    raise exception 'FAIL ٩: مفيش صف اتحدّث — المستند اللي السيناريو بيفترضه مش موجود';
  end if;
end $$;

-- ١٠) الفتح: القفل بيتشال — بيعدّي
do $$
declare v_rows int;
begin
  update public.battalion_data set version = version + 1,
    data = data - 'locked'
   where battalion_id = public.fixture_id(3);
  get diagnostics v_rows = row_count;
  if v_rows = 0 then
    raise exception 'FAIL ١٠: مفيش صف اتحدّث — المستند اللي السيناريو بيفترضه مش موجود';
  end if;
end $$;

-- ١١) نفس المستند ونسخة بتقدّم — بيعدّي (مسار تقديم النسخة وحده)
do $$
declare v_rows int;
begin
  update public.battalion_data set version = version + 1
   where battalion_id = public.fixture_id(1);
  get diagnostics v_rows = row_count;
  if v_rows = 0 then
    raise exception 'FAIL ١١: مفيش صف اتحدّث — المستند اللي السيناريو بيفترضه مش موجود';
  end if;
end $$;

-- ١٢) صف مؤرخ بيوم ومالوش فترة، و`perStart` فاضي — مرفوض
select public.fixture_closed(public.fixture_id(4));

do $$
declare v_rows int;
begin
  update public.battalion_data set version = version + 1, data = data - 'perStart'
   where battalion_id = public.fixture_id(4);
  get diagnostics v_rows = row_count;
  if v_rows = 0 then
    raise exception 'FAIL ١٢: مفيش صف اتحدّث — المستند اللي السيناريو بيفترضه مش موجود';
  end if;
end $$;

do $$
declare refused boolean := false;
begin
  begin
    update public.battalion_data set version = version + 1,
      data = jsonb_set(data, '{pays}', (data->'pays') || '[{"id":"x9","a":5,"d":"2026-12-06"}]'::jsonb)
     where battalion_id = public.fixture_id(4);
  exception when others then refused := (sqlerrm like '%closed_month_readonly%');
  end;
  if not refused then raise exception 'FAIL ١٢: صف مؤرخ بلا فترة عدّى مع perStart فاضي'; end if;
end $$;

-- ١٣) تصحيح موجب في الشهر المقفول (التصحيح بقى عكسي بس) — مرفوض بـ`correction_must_be_a_reversal`


do $$
declare refused boolean := false;
        why text := '';
begin
  begin
    update public.battalion_data set version = version + 1,
      data = jsonb_set(data, '{odue}', (data->'odue') || '[{"o":"o1","a":50,"why":"زيادة","per":3,"corr":true}]'::jsonb)
     where battalion_id = public.fixture_id(1);
  exception when others then
    refused := (sqlerrm like '%closed_month_correction_refused%');
    get stacked diagnostics why = pg_exception_detail;
  end;
  if not refused then raise exception 'FAIL ١٣: تصحيح موجب في الشهر المقفول (التصحيح بقى عكسي بس) عدّى'; end if;
  if why <> 'correction_must_be_a_reversal' then
    raise exception 'FAIL ١٣: السبب المتوقع correction_must_be_a_reversal وجاء «%»', why;
  end if;
end $$;

-- ١٤) تصحيح سالب بلا `why` — مرفوض بـ`correction_needs_reason`


do $$
declare refused boolean := false;
        why text := '';
begin
  begin
    update public.battalion_data set version = version + 1,
      data = jsonb_set(data, '{odue}', (data->'odue') || '[{"o":"o1","a":-50,"per":3,"corr":true}]'::jsonb)
     where battalion_id = public.fixture_id(1);
  exception when others then
    refused := (sqlerrm like '%closed_month_correction_refused%');
    get stacked diagnostics why = pg_exception_detail;
  end;
  if not refused then raise exception 'FAIL ١٤: تصحيح سالب بلا `why` عدّى'; end if;
  if why <> 'correction_needs_reason' then
    raise exception 'FAIL ١٤: السبب المتوقع correction_needs_reason وجاء «%»', why;
  end if;
end $$;

-- ١٥) تصحيح موسوم في مصفوفة مش من حق التصحيح (`pays`) — مرفوض بـ`correction_not_allowed_here`


do $$
declare refused boolean := false;
        why text := '';
begin
  begin
    update public.battalion_data set version = version + 1,
      data = jsonb_set(data, '{pays}', (data->'pays') || '[{"id":"x10","a":-5,"d":"2026-12-06","why":"سبب","corr":true}]'::jsonb)
     where battalion_id = public.fixture_id(1);
  exception when others then
    refused := (sqlerrm like '%closed_month_correction_refused%');
    get stacked diagnostics why = pg_exception_detail;
  end;
  if not refused then raise exception 'FAIL ١٥: تصحيح موسوم في مصفوفة مش من حق التصحيح (`pays`) عدّى'; end if;
  if why <> 'correction_not_allowed_here' then
    raise exception 'FAIL ١٥: السبب المتوقع correction_not_allowed_here وجاء «%»', why;
  end if;
end $$;

-- ١٦) عكسي بمبلغ مش موجود في تصحيح قبله — مرفوض بـ`correction_reverses_nothing`


do $$
declare refused boolean := false;
        why text := '';
begin
  begin
    update public.battalion_data set version = version + 1,
      data = jsonb_set(data, '{odue}', (data->'odue') || '[{"o":"o1","a":-70,"why":"عكس","per":3,"corr":true}]'::jsonb)
     where battalion_id = public.fixture_id(1);
  exception when others then
    refused := (sqlerrm like '%closed_month_correction_refused%');
    get stacked diagnostics why = pg_exception_detail;
  end;
  if not refused then raise exception 'FAIL ١٦: عكسي بمبلغ مش موجود في تصحيح قبله عدّى'; end if;
  if why <> 'correction_reverses_nothing' then
    raise exception 'FAIL ١٦: السبب المتوقع correction_reverses_nothing وجاء «%»', why;
  end if;
end $$;

-- ١٧) نفس التصحيح اترجّع مرتين (اترجّع في السيناريو ٣) — مرفوض بـ`correction_already_reversed`


do $$
declare refused boolean := false;
        why text := '';
begin
  begin
    update public.battalion_data set version = version + 1,
      data = jsonb_set(data, '{odue}', (data->'odue') || '[{"o":"o1","a":-100,"why":"عكس تاني","per":3,"corr":true}]'::jsonb)
     where battalion_id = public.fixture_id(1);
  exception when others then
    refused := (sqlerrm like '%closed_month_correction_refused%');
    get stacked diagnostics why = pg_exception_detail;
  end;
  if not refused then raise exception 'FAIL ١٧: نفس التصحيح اترجّع مرتين (اترجّع في السيناريو ٣) عدّى'; end if;
  if why <> 'correction_already_reversed' then
    raise exception 'FAIL ١٧: السبب المتوقع correction_already_reversed وجاء «%»', why;
  end if;
end $$;

-- ١٨) تصحيح موسوم مؤرخ في الشهر المفتوح — مرفوض بـ`correction_outside_closed_month`


do $$
declare refused boolean := false;
        why text := '';
begin
  begin
    update public.battalion_data set version = version + 1,
      data = jsonb_set(data, '{odue}', (data->'odue') || '[{"o":"o1","a":-5,"why":"سبب","per":4,"corr":true}]'::jsonb)
     where battalion_id = public.fixture_id(1);
  exception when others then
    refused := (sqlerrm like '%closed_month_correction_refused%');
    get stacked diagnostics why = pg_exception_detail;
  end;
  if not refused then raise exception 'FAIL ١٨: تصحيح موسوم مؤرخ في الشهر المفتوح عدّى'; end if;
  if why <> 'correction_outside_closed_month' then
    raise exception 'FAIL ١٨: السبب المتوقع correction_outside_closed_month وجاء «%»', why;
  end if;
end $$;

-- ١٩) العكسي المسموح: تصحيح موجب موجود في الشهر المقفول، والعكسي بيمسك فيه — بيعدّي
select public.fixture_closed(public.fixture_id(5));

do $$
declare v_rows int;
begin
  update public.battalion_data set version = version + 1,
    data = jsonb_set(data, '{odue}', (data->'odue') || '[{"o":"o1","a":-100,"why":"عكس","per":3,"corr":true}]'::jsonb)
   where battalion_id = public.fixture_id(5);
  get diagnostics v_rows = row_count;
  if v_rows = 0 then
    raise exception 'FAIL ١٩: مفيش صف اتحدّث — المستند اللي السيناريو بيفترضه مش موجود';
  end if;
end $$;

-- ٢٠) عكسان على نفس التصحيح في **كتابة واحدة** — مرفوض: المقارنة بالمخزّن وحدها كانت بتعدّي الاتنين
select public.fixture_closed(public.fixture_id(6));

do $$
declare refused boolean := false;
        why text := '';
begin
  begin
    update public.battalion_data set version = version + 1,
      data = jsonb_set(data, '{odue}', (data->'odue') || '[{"o":"o1","a":-100,"why":"عكس أول","per":3,"corr":true},{"o":"o1","a":-100,"why":"عكس تاني","per":3,"corr":true}]'::jsonb)
     where battalion_id = public.fixture_id(6);
  exception when others then
    refused := (sqlerrm like '%closed_month_correction_refused%');
    get stacked diagnostics why = pg_exception_detail;
  end;
  if not refused then raise exception 'FAIL ٢٠: عكسان في كتابة واحدة عدّوا'; end if;
  if why <> 'correction_already_reversed' then
    raise exception 'FAIL ٢٠: السبب المتوقع correction_already_reversed وجاء «%»', why;
  end if;
end $$;

-- ٢١) عكسي واحد على نفس التصحيح في كتابة لوحده — بيعدّي (الرفض في ٢٠ عن التكرار مش عن العكسي)
do $$
declare v_rows int;
begin
  update public.battalion_data set version = version + 1,
    data = jsonb_set(data, '{odue}', (data->'odue') || '[{"o":"o1","a":-100,"why":"عكس","per":3,"corr":true}]'::jsonb)
   where battalion_id = public.fixture_id(6);
  get diagnostics v_rows = row_count;
  if v_rows = 0 then
    raise exception 'FAIL ٢١: مفيش صف اتحدّث — المستند اللي السيناريو بيفترضه مش موجود';
  end if;
end $$;

select * from public.fixture_counts('after');

select 'SCENARIOS OK' as result;
