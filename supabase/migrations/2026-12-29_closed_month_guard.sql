-- باب ٢ (البند ١١) — حارس الشهر المقفول على السيرفر، مش في التطبيق بس.
--
-- الحالة: **مطبّق على التجريبي `nlqpjugzpwtkxwvsemjj` بس (Supabase «Sufra Staging - Synthetic Only»)،
-- ومش مطبّق على الإنتاج.** التطبيق تم ٢٩ ديسمبر ٢٠٢٦ من SQL editor وردّ `Success. No rows returned`.
-- السيناريوهات: اتشغّلت هناك **مرة واحدة بنسخة معدّلة وقت التشغيل** (شيل سطر `\set` اللي المحرر
-- بيرفضه، وتقديم نسخة سيناريو ١٢) وطلعت `SCENARIOS OK`. **النسخة المدفوعة في الريبو لسه ما
-- اتشغّلتش على التجريبي** — أول تشغيل ليها لسه جاي. الإنتاج مابيتطبّقش عليه غير بكلمة طاهر. أرقام الأداء تحت **مقاسة على PostgreSQL 14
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
--   • الاستثناء الوحيد في الإضافة: سطر تصحيح موسوم `corr = true` — و**عكسي بس** (قرار طاهر في شات
--     التطبيق `ingressevent-01MB1141G5CSB0WB53JKMGF0NE`، ٢٩ ديسمبر ٣:٥١ م): سالب، بيرجّع تصحيح موجب موجود في نفس الشهر على نفس الشخص بنفس المبلغ، و`why`
--     مكتوب. الوسم لوحده كان بيدخل أي صف، فأي عميل يقدر يضيف أي حاجة لشهر مقفول. الرفض هنا بكود
--     `closed_month_correction_refused` والسبب في `detail`، مش تعدية بالسكوت.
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

-- سطر التصحيح في شهر مقفول: **عكسي بس**. بيرجع كود الرفض أو null لو السطر مسوّغ.
-- القواعد (قرار طاهر، ٢٩ ديسمبر ٢٠٢٦): المفتاح `odue`/`offGone` · `why` مكتوب · المبلغ سالب ·
-- السطر مؤرخ في الشهر المقفول · بيرجّع تصحيح موجب موجود في نفس الشهر على نفس الشخص بنفس المبلغ ·
-- والمجموع لسه ما اترجّعش كله. **العكوس اللي في نفس الكتابة بتتحسب**: المقارنة بالمخزّن وحده كانت
-- بتخلّي سطرين عكسيين في دفعة واحدة يعدّوا الاتنين ويسيبوا المجموع سالب على نفس التصحيح.
create or replace function public.closed_month_correction_problem(p_row jsonb, p_key text, p_old jsonb,
        p_new jsonb, p_closed numeric, p_open numeric, p_start text)
returns text
language plpgsql
immutable
as $function$
declare
  amount numeric;
  magnitude numeric;
  person_key text;
  person text;
  matching integer;
  net numeric;
begin
  if p_key not in ('odue', 'offGone') then
    return 'correction_not_allowed_here';
  end if;
  if btrim(coalesce(p_row->>'why', '')) = '' then
    return 'correction_needs_reason';
  end if;
  amount := public.closed_month_number(coalesce(p_row->>'a', ''));
  if amount is null then
    return 'correction_needs_amount';
  end if;
  if amount >= 0 then
    return 'correction_must_be_a_reversal';
  end if;
  if not public.closed_month_row_in_closed(p_row, p_closed, p_open, p_start) then
    return 'correction_outside_closed_month';
  end if;
  magnitude := abs(amount);
  person_key := case when p_key = 'odue' then 'o' else 'who' end;
  person := coalesce(p_row->>person_key, '');
  if person = '' then
    return 'correction_needs_person';
  end if;
  select count(*)
    into matching
    from jsonb_array_elements(coalesce(p_old -> p_key, '[]'::jsonb)) r
   where (r->>'corr') = 'true'
     and coalesce(r->>person_key, '') = person
     and public.closed_month_row_in_closed(r, p_closed, p_open, p_start)
     and abs(public.closed_month_number(coalesce(r->>'a', '')) - magnitude) < 0.005;
  if matching = 0 then
    return 'correction_reverses_nothing';
  end if;
  -- المجموع **بعد** الكتابة كلها، مش المخزّن لوحده: `net` بيشمل السطر اللي بنفحصه وكل عكسي تاني
  -- في نفس الدفعة، فالسطر التاني في دفعة فيها عكسيين بيشوف المجموع ناقص وبيترفض.
  select coalesce(sum(public.closed_month_number(coalesce(r->>'a', ''))), 0)
    into net
    from jsonb_array_elements(coalesce(p_new -> p_key, '[]'::jsonb)) r
   where (r->>'corr') = 'true'
     and coalesce(r->>person_key, '') = person
     and public.closed_month_row_in_closed(r, p_closed, p_open, p_start);
  if net - amount < magnitude - 0.005 then
    return 'correction_already_reversed';
  end if;
  return null;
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
  problem text;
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
      -- تصحيح مسوّغ؟ العكسي بس، وبالشروط كلها — وإلا رفض بالكود مش تعدية
      if (row_j -> 'corr') = 'true'::jsonb then
        problem := public.closed_month_correction_problem(row_j, k, old.data, new.data,
                                                          closed_per, open_per, start_day);
        if problem is not null then
          raise exception 'closed_month_correction_refused' using errcode = 'P0001',
            detail = problem;
        end if;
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
