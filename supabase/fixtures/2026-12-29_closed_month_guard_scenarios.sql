-- سيناريوهات حارس الشهر المقفول — محاكية، على قاعدة فاضية.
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

create table if not exists public.battalion_data (
  battalion_id uuid primary key,
  version integer not null,
  data jsonb not null
);

-- مستند مقفول: الفترة المفتوحة 4، والمقفول 3، وفيه صفوف في الاتنين
create or replace function public.fixture_closed(p_id uuid) returns void
language plpgsql as $f$
declare
  doc jsonb := $doc$
  {"schema":1,"bid":"b-1","per":4,"perStart":"2026-12-01","locked":true,
   "closeUndo":{"per":3,"label":"شهر 3","at":1,"st":"{}"},
   "months":[{"per":3,"approved":true}],
   "officers":[{"id":"o1","name":"محمود"}],
   "pays":[{"id":"p1","a":100,"d":"2026-12-05","p":3},
           {"id":"p2","a":50,"d":"2026-12-20","p":4}],
   "meals":[{"id":"m1","p":3,"d":"2026-12-04","total":30}],
   "odue":[{"o":"o1","a":100,"why":"غلطة ترحيل","per":3,"corr":true}],
   "buys":[],"spends":[],"trash":[]}
  $doc$::jsonb;
begin
  -- إعادة التشغيل على نفس المعرّف: الصف موجود من الران اللي قبله، والحارس بيرفض أي تعديل على
  -- مستند مقفول (وده صح). الفتح مسموح، فبنفتح الأول وبعدين بنكتب المستند من الأول — النتيجة نفس
  -- الحالة اللي الفيكستشر بيفترضها، من غير حذف ولا صفوف زيادة.
  insert into public.battalion_data(battalion_id, version, data) values (p_id, 100, doc)
  on conflict (battalion_id) do update
    set version = public.battalion_data.version + 1,
        data = jsonb_set(public.battalion_data.data, '{locked}', 'false'::jsonb);
  update public.battalion_data set version = version + 1, data = doc where battalion_id = p_id;
end
$f$;

-- مستند مقفول فيه صف متكرر حرفيًا مرتين في الشهر المقفول (لاختبار فرق multiset)
create or replace function public.fixture_duplicate(p_id uuid) returns void
language plpgsql as $f$
declare
  doc jsonb := $doc$
  {"schema":1,"bid":"b-1","per":4,"perStart":"2026-12-01","locked":true,
   "closeUndo":{"per":3,"label":"شهر 3","at":1,"st":"{}"},
   "months":[{"per":3,"approved":true}],
   "officers":[{"id":"o1","name":"محمود"}],
   "pays":[{"id":"p1","a":100,"d":"2026-12-05","p":3},
           {"id":"p1","a":100,"d":"2026-12-05","p":3}],
   "meals":[],"odue":[],"buys":[],"spends":[],"trash":[]}
  $doc$::jsonb;
begin
  -- إعادة التشغيل على نفس المعرّف: الصف موجود من الران اللي قبله، والحارس بيرفض أي تعديل على
  -- مستند مقفول (وده صح). الفتح مسموح، فبنفتح الأول وبعدين بنكتب المستند من الأول — النتيجة نفس
  -- الحالة اللي الفيكستشر بيفترضها، من غير حذف ولا صفوف زيادة.
  insert into public.battalion_data(battalion_id, version, data) values (p_id, 100, doc)
  on conflict (battalion_id) do update
    set version = public.battalion_data.version + 1,
        data = jsonb_set(public.battalion_data.data, '{locked}', 'false'::jsonb);
  update public.battalion_data set version = version + 1, data = doc where battalion_id = p_id;
end
$f$;

-- مستند مفتوح (قبل القفل)
create or replace function public.fixture_open(p_id uuid) returns void
language plpgsql as $f$
declare
  doc jsonb := $doc$
  {"schema":1,"bid":"b-1","per":3,"perStart":"2026-11-01","locked":false,
   "officers":[{"id":"o1","name":"محمود"}],
   "pays":[{"id":"p1","a":100,"d":"2026-11-05","p":3}],
   "meals":[],"odue":[],"buys":[],"spends":[],"trash":[]}
  $doc$::jsonb;
begin
  -- إعادة التشغيل على نفس المعرّف: الصف موجود من الران اللي قبله، والحارس بيرفض أي تعديل على
  -- مستند مقفول (وده صح). الفتح مسموح، فبنفتح الأول وبعدين بنكتب المستند من الأول — النتيجة نفس
  -- الحالة اللي الفيكستشر بيفترضها، من غير حذف ولا صفوف زيادة.
  insert into public.battalion_data(battalion_id, version, data) values (p_id, 100, doc)
  on conflict (battalion_id) do update
    set version = public.battalion_data.version + 1,
        data = jsonb_set(public.battalion_data.data, '{locked}', 'false'::jsonb);
  update public.battalion_data set version = version + 1, data = doc where battalion_id = p_id;
end
$f$;

-- ١) إضافة صف مؤرخ في الشهر المقفول
select public.fixture_closed('00000000-0000-0000-0000-000000000001');
do $$
declare refused boolean := false;
begin
  begin
    update public.battalion_data set version = version + 1,
      data = jsonb_set(data, '{pays}', (data->'pays') || '[{"id":"x1","a":5,"d":"2026-12-06","p":3}]'::jsonb)
     where battalion_id = '00000000-0000-0000-0000-000000000001';
  exception when others then refused := (sqlerrm like '%closed_month_readonly%');
  end;
  if not refused then raise exception 'FAIL ١: صف مؤرخ في الشهر المقفول اتضاف وعدّى'; end if;
end $$;

-- ٢) إضافة صف في الفترة المفتوحة — بتعدّي
update public.battalion_data set version = version + 1,
  data = jsonb_set(data, '{pays}', (data->'pays') || '[{"id":"x2","a":5,"d":"2026-12-21","p":4}]'::jsonb)
 where battalion_id = '00000000-0000-0000-0000-000000000001';

-- ٣) إضافة سطر تصحيح موسوم في الشهر المقفول — بيعدّي
update public.battalion_data set version = version + 1,
  data = jsonb_set(data, '{odue}', (data->'odue') || '[{"o":"o1","a":-100,"why":"عكس","per":3,"corr":true}]'::jsonb)
 where battalion_id = '00000000-0000-0000-0000-000000000001';

-- ٤) إضافة سطر في الشهر المقفول بلا وسم تصحيح — مرفوض (حتى لو فيه `why`)
do $$
declare refused boolean := false;
begin
  begin
    update public.battalion_data set version = version + 1,
      data = jsonb_set(data, '{odue}', (data->'odue') || '[{"o":"o1","a":50,"why":"سبب","per":3}]'::jsonb)
     where battalion_id = '00000000-0000-0000-0000-000000000001';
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
     where battalion_id = '00000000-0000-0000-0000-000000000001';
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
     where battalion_id = '00000000-0000-0000-0000-000000000001';
  exception when others then refused := (sqlerrm like '%closed_month_readonly%');
  end;
  if not refused then raise exception 'FAIL ٦: صف من الشهر المقفول اتشال وعدّى'; end if;
end $$;

-- ٧) حذف صف في الفترة المفتوحة — بيعدّي
update public.battalion_data set version = version + 1,
  data = jsonb_set(data, '{pays}', (data->'pays') - 1)
 where battalion_id = '00000000-0000-0000-0000-000000000001';

-- ٨) صف متكرر حرفيًا مرتين، واحد منهم اتشال — مرفوض (فرق multiset مش مجموعات)
select public.fixture_duplicate('00000000-0000-0000-0000-000000000002');
do $$
declare refused boolean := false;
begin
  begin
    update public.battalion_data set version = version + 1,
      data = jsonb_set(data, '{pays}', '[{"id":"p1","a":100,"d":"2026-12-05","p":3}]'::jsonb)
     where battalion_id = '00000000-0000-0000-0000-000000000002';
  exception when others then refused := (sqlerrm like '%closed_month_readonly%');
  end;
  if not refused then raise exception 'FAIL ٨: الصف المتكرر اتشال واحد منه وعدّى (فرق مجموعات)'; end if;
end $$;

-- ٩) الغلق نفسه: مستند مفتوح بقى مقفول — بيعدّي
select public.fixture_open('00000000-0000-0000-0000-000000000003');
update public.battalion_data set version = version + 1,
  data = data || '{"locked":true,"per":4,"perStart":"2026-12-01",
                   "closeUndo":{"per":3,"label":"شهر 3","at":2,"st":"{}"}}'::jsonb
 where battalion_id = '00000000-0000-0000-0000-000000000003';

-- ١٠) الفتح: القفل بيتشال — بيعدّي
update public.battalion_data set version = version + 1,
  data = data - 'locked'
 where battalion_id = '00000000-0000-0000-0000-000000000003';

-- ١١) نفس المستند ونسخة بتقدّم — بيعدّي (مسار تقديم النسخة وحده)
update public.battalion_data set version = version + 1
 where battalion_id = '00000000-0000-0000-0000-000000000001';

-- ١٢) صف مؤرخ بيوم ومالوش فترة، و`perStart` فاضي — مرفوض
select public.fixture_closed('00000000-0000-0000-0000-000000000004');
update public.battalion_data set version = version + 1, data = data - 'perStart'
 where battalion_id = '00000000-0000-0000-0000-000000000004';
do $$
declare refused boolean := false;
begin
  begin
    update public.battalion_data set version = version + 1,
      data = jsonb_set(data, '{pays}', (data->'pays') || '[{"id":"x9","a":5,"d":"2026-12-06"}]'::jsonb)
     where battalion_id = '00000000-0000-0000-0000-000000000004';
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
     where battalion_id = '00000000-0000-0000-0000-000000000001';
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
     where battalion_id = '00000000-0000-0000-0000-000000000001';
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
     where battalion_id = '00000000-0000-0000-0000-000000000001';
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
     where battalion_id = '00000000-0000-0000-0000-000000000001';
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
     where battalion_id = '00000000-0000-0000-0000-000000000001';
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
     where battalion_id = '00000000-0000-0000-0000-000000000001';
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
select public.fixture_closed('00000000-0000-0000-0000-000000000005');
update public.battalion_data set version = version + 1,
  data = jsonb_set(data, '{odue}', (data->'odue') || '[{"o":"o1","a":-100,"why":"عكس","per":3,"corr":true}]'::jsonb)
 where battalion_id = '00000000-0000-0000-0000-000000000005';

-- ٢٠) عكسان على نفس التصحيح في **كتابة واحدة** — مرفوض: المقارنة بالمخزّن وحدها كانت بتعدّي الاتنين
select public.fixture_closed('00000000-0000-0000-0000-000000000006');
do $$
declare refused boolean := false;
        why text := '';
begin
  begin
    update public.battalion_data set version = version + 1,
      data = jsonb_set(data, '{odue}', (data->'odue') || '[{"o":"o1","a":-100,"why":"عكس أول","per":3,"corr":true},{"o":"o1","a":-100,"why":"عكس تاني","per":3,"corr":true}]'::jsonb)
     where battalion_id = '00000000-0000-0000-0000-000000000006';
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
update public.battalion_data set version = version + 1,
  data = jsonb_set(data, '{odue}', (data->'odue') || '[{"o":"o1","a":-100,"why":"عكس","per":3,"corr":true}]'::jsonb)
 where battalion_id = '00000000-0000-0000-0000-000000000006';

select 'SCENARIOS OK' as result;
