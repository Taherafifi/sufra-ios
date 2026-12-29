-- باب ٢ (البند ١١) — حارس الشهر المقفول على السيرفر، مش في التطبيق بس.
--
-- الحالة: **مكتوب، ومش مطبّق على أي قاعدة.** مفيش تنفيذ من هنا. أول تطبيق على التجريبي هو اللي
-- يثبته أو ينقضه، وساعتها بس يتحوّل من «مكتوب» لـ«مثبت». أرقام الأداء تحت **مقاسة على PostgreSQL 14
-- محلي ببيانات محاكية**، مش على قاعدة المشروع — الفرق بين الاتنين (حجم المستند الحقيقي) هو اللي
-- لسه محتاج قياس على التجريبي.
--
-- المصدر: «تعديل السيرفر يدخل باب 2، حارس الشهر المقفول على السيرفر كمان» — **قرار، مصدره مش
-- ممسوك**؛ المنفّذ مابيمسكش رسالة بمعرّف ليه. مسجّل في `supabase/notes/2026-12-29_door2-decisions.md`.
--
-- العَرَض: الحارس كله كان في التطبيق (`Sufra/MonthCloseGate.swift` — `closedMonthWriteProblem`)،
-- و`save_data_v2` ما بيعرفش حاجة عن الشهر المقفول. أي كتابة من عميل تاني، أو من مسار على السيرفر،
-- كانت بتعدّل صفوف شهر مقفول بلا ما حد يشوف.
--
-- الحل: trigger على الطاولة، بنفس قاعدة اللي في التطبيق بالحرف:
--   • المستند مقفول قبل وبعد = الشهر المقفول محمي.
--   • أي صف مؤرخ في الشهر المقفول **اتضاف** أو **اتعدّل** أو **اتشال** → رفض قبل الكتابة.
--   • الاستثناء الوحيد في الإضافة: سطر تصحيح موسوم `corr = true`.
--   • الغلق نفسه (locked من false لـtrue) والفتح (locked بيتشال) برّه الحارس.
--   • صف مؤرخ بيوم ومالوش فترة، و`perStart` فاضي: مرفوض.
--   • المقارنة **multiset** مش مجموعات: صف متكرر مرتين واتشال واحد منهم بيتحسب مشال. `EXCEPT` كان
--     بيرجّع فرق مجموعات، فالصف المتكرر كان بيختفي من الحساب والمسح بيعدّي.
--
-- ليه trigger مش تعديل الدالة: جسم `save_data_v2` مش في الريبو (دالة حيّة على القاعدة)، ونفس السبب
-- اللي مكتوب في `2026-12-24_289_290_version_guard.sql`.
--
-- الرفض بيرمي `closed_month_readonly`، والعميل بيقرا الاسم ده ويقول جملته العربية
-- (`Sufra/SaveRefusal.swift` → `MonthCloseGate.readOnlyNote`). مفيش رفض صامت.
--
-- ⚠ الفرض: `public.battalion_data` فيها `data jsonb`. الملف بيتأكد من ده الأول وبيفشل بجملة واضحة
--   لو الطاولة مختلفة — مش بيسكت.

do $$
begin
  if not exists (select 1 from information_schema.columns
                  where table_schema = 'public' and table_name = 'battalion_data'
                    and column_name = 'data') then
    raise exception 'battalion_data.data مش موجود — الميجريشن ده مش للفورم دي من الطاولة';
  end if;
end $$;

-- رقم من نص، أو null. النص اللي مش رقم مش رقم — ما بنخمّنش صفر.
create or replace function public.closed_month_number(p_text text)
returns numeric
language sql
immutable
as $function$
  select case when p_text ~ '^-?[0-9]+(\.[0-9]+)?$' then p_text::numeric else null end
$function$;

-- الصف ده مؤرخ في الشهر المقفول؟ نفس قرار `MonthCloseGate.closedPeriod` في التطبيق.
create or replace function public.closed_month_row_in_closed(p_row jsonb, p_closed numeric,
                                                             p_open numeric, p_start text)
returns boolean
language plpgsql
immutable
as $function$
declare
  per numeric;
  day text;
begin
  per := public.closed_month_number(coalesce(p_row->>'p', p_row->>'per'));
  if per is not null and per > 0 then
    return abs(per - p_closed) < 0.001 and abs(per - p_open) > 0.001;
  end if;
  day := coalesce(p_row->>'d', p_row->>'date', '');
  if day = '' then
    return false;
  end if;
  -- مفيش بداية فترة مسجّلة: اليوم لوحده مايثبتش حاجة، والسطر بيترفض
  if p_start is null or p_start = '' then
    return true;
  end if;
  return day < p_start;
end $function$;

create or replace function public.closed_month_guard()
returns trigger
language plpgsql
as $function$
declare
  old_locked boolean := coalesce((old.data->>'locked')::boolean, false);
  new_locked boolean := coalesce((new.data->>'locked')::boolean, false);
  closed_per numeric;
  open_per numeric;
  start_day text;
  k text;
  row_j jsonb;
begin
  if tg_op <> 'UPDATE' then
    return new;
  end if;
  -- نفس المستند: مفيش حاجة تتقارن (ده مسار تقديم النسخة وحده)
  if new.data is null or new.data = old.data then
    return new;
  end if;
  -- الفتح: القفل اتشال — برّه الحارس
  if not new_locked then
    return new;
  end if;
  -- الغلق نفسه: المستند كان مفتوح وبقى مقفول — ده اللي بيرحّل الشهر
  if not old_locked then
    return new;
  end if;
  closed_per := coalesce(public.closed_month_number(new.data->'closeUndo'->>'per'),
                         public.closed_month_number(old.data->'closeUndo'->>'per'));
  if closed_per is null then
    return new;
  end if;
  open_per := coalesce(public.closed_month_number(new.data->>'per'),
                       public.closed_month_number(old.data->>'per'), 0);
  start_day := coalesce(new.data->>'perStart', old.data->>'perStart', '');

  -- كل مصفوفة صفوف في المستند، من غير قايمة أسماء — فما فيش مصفوفة بتفلت
  for k in
    select key from (
      select jsonb_object_keys(old.data) as key
      union
      select jsonb_object_keys(new.data) as key
    ) keys
  loop
    if jsonb_typeof(coalesce(old.data -> k, 'null'::jsonb)) <> 'array'
       and jsonb_typeof(coalesce(new.data -> k, 'null'::jsonb)) <> 'array' then
      continue;
    end if;

    -- المشال أو المعدّل: عدد مرات الصف في القديم أكتر من الجديد. العدّ مش المجموعة، فالصف المتكرر
    -- اللي اتشال واحد منه بيتحسب (و`EXCEPT` كان بيبلعه).
    for row_j in
      select o.r
        from (select value as r, count(*) as n
                from jsonb_array_elements(coalesce(old.data -> k, '[]'::jsonb))
               group by value) o
        left join (select value as r, count(*) as n
                     from jsonb_array_elements(coalesce(new.data -> k, '[]'::jsonb))
                    group by value) nw
          on nw.r = o.r
       where o.n > coalesce(nw.n, 0)
    loop
      if public.closed_month_row_in_closed(row_j, closed_per, open_per, start_day) then
        raise exception 'closed_month_readonly' using errcode = 'P0001',
          detail = 'صف من الشهر المقفول اتشال أو اتعدّل — الشهر المقفول قراءة فقط، والغلط بيترجع بسطر عكسي';
      end if;
    end loop;

    -- المضاف: سطر تصحيح موسوم هو الاستثناء الوحيد
    for row_j in
      select n.r
        from (select value as r, count(*) as n
                from jsonb_array_elements(coalesce(new.data -> k, '[]'::jsonb))
               group by value) n
        left join (select value as r, count(*) as n
                     from jsonb_array_elements(coalesce(old.data -> k, '[]'::jsonb))
                    group by value) o
          on o.r = n.r
       where n.n > coalesce(o.n, 0)
    loop
      if (row_j -> 'corr') = 'true'::jsonb then
        continue;
      end if;
      if public.closed_month_row_in_closed(row_j, closed_per, open_per, start_day) then
        raise exception 'closed_month_readonly' using errcode = 'P0001',
          detail = 'صف مؤرخ في الشهر المقفول — الشهر المقفول قراءة فقط. افتح الشهر الأول لو لازم يتكتب.';
      end if;
    end loop;
  end loop;

  return new;
end $function$;

drop trigger if exists closed_month_guard on public.battalion_data;
create trigger closed_month_guard
  before update on public.battalion_data
  for each row execute function public.closed_month_guard();

-- إثبات وتكلفة: `supabase/fixtures/2026-12-29_closed_month_guard_scenarios.sql` — سيناريوهات
-- محاكية بتتأكد من كل فرع، و`supabase/fixtures/2026-12-29_closed_month_guard_cost.sql` بيقيس
-- التكلفة على مستند بحجم واقعي. الأرقام المقاسة (PostgreSQL 14 محلي) في `supabase/notes/`.
