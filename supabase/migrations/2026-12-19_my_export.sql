-- `my_export()` — بيانات العضو المفصول ترجع له هو بس، من غير أي قراءة كتيبة.
--
-- **جديد، مش تعديل على جسم موجود.** فالكود كامل هنا. **ميتنفذش على الإنتاج غير بعد ما يعدّي على
-- حساب تجريبي بدليل** (قرار طاهر).
--
-- ليه محتاجينها: بعد `remove_member` صف `members` بيتشال، و RLS بتمنع المفصول من كل قراءة كتيبة.
-- الحاجة الوحيدة اللي بتفضل فيها صلته هي `member_settlements` (فيها `user_id` و`officer_ref`
-- و`name` و`battalion_id`). فالدالة بتقرا منها، وتوصل للكتيبة، وترجّع سطوره هو.
--
-- اللي بترجّعه: حسابه، وعدد الضباط اللي بالاسم ده (مش أسماؤهم)، وسطور المستند اللي مكتوب عليها
-- اسمه هو، وسطور السجل بتاعته، وطلبات السداد والتسويات (بالهوية)، والوجبات (عدد ونصيب).
--
-- **كتيبة كتيبة:** `my_export_battalions()` بترجّع الكتائب اللي كان فيها (الاسم والمعرّف بس)،
-- و`my_export(p_battalion)` بترجّع بيانات كتيبة واحدة. مفيش ملف بيجمع الكل.
--
-- اللي **مش** بترجّعه: المخزون، المشتريات، الموردين، الخزنة، إجماليات الكتيبة، أسماء باقي الأعضاء،
-- وأي سطر مش مكتوب عليه اسمه.

create or replace function public.my_export(p_battalion uuid)
returns jsonb
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  me uuid := auth.uid();
  st record;
  doc jsonb;
  my_name text;
  matches int;
  lines jsonb;
  logs jsonb;
  pays jsonb;
  settles jsonb;
  meals jsonb;
begin
  if me is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;

  -- تسويته في الكتيبة اللي اختارها: منها الاسم. القرار: كل الكتائب اللي كان فيها، بس التنزيل
  -- كتيبة كتيبة — مفيش ملف بيجمع الكل.
  select * into st
    from public.member_settlements
   where user_id = me
     and battalion_id = p_battalion
   limit 1;

  if st is null then
    raise exception 'no_record' using errcode = '42501';
  end if;

  my_name := coalesce(st.name, '');
  if btrim(my_name) = '' then
    raise exception 'no_name' using errcode = '42501';
  end if;

  select d.data into doc
    from public.battalion_data d
   where d.battalion_id = st.battalion_id
   limit 1;

  if doc is null then
    raise exception 'no_document' using errcode = '42501';
  end if;

  -- عدد الضباط بالاسم ده: اللي على الجدول بالمفتاح، واللي مشيوا بالنص (مفاتيحهم مش متأكدة، فالبحث
  -- في نص الكائن بيفضّل يعدّ زيادة). العدّ الزيادة بيودّي سطور لـ«مش مؤكد»، وده الاتجاه الآمن.
  select
      (select count(*) from jsonb_array_elements(coalesce(doc->'officers', '[]'::jsonb)) o
        where btrim(coalesce(o->>'name', '')) = btrim(my_name))
    + (select count(*) from jsonb_array_elements(coalesce(doc->'offGone', '[]'::jsonb)) g
        where g::text like '%' || btrim(my_name) || '%')
    into matches;

  -- سطور المستند اللي مكتوب عليها اسمه هو. مفاتيح المستند من `Models.swift` بالحرف.
  select coalesce(jsonb_agg(line), '[]'::jsonb) into lines from (
    select jsonb_build_object(
             'date', coalesce(p->>'d', ''),
             'kind', 'دفعة',
             'amount', nullif(p->>'a', '')::numeric,
             'note', coalesce(p->>'why', ''),
             'officer', coalesce(p->>'n', p->>'o', '')) as line
      from jsonb_array_elements(coalesce(doc->'pays', '[]'::jsonb)) p
     where btrim(coalesce(p->>'n', p->>'o', '')) = btrim(my_name)
    union all
    select jsonb_build_object(
             'date', coalesce(c->>'d', ''),
             'kind', 'عهدة',
             'amount', nullif(c->>'a', '')::numeric,
             'note', coalesce(c->>'note', ''),
             'officer', coalesce(c->>'who', ''))
      from jsonb_array_elements(coalesce(doc->'cl', '[]'::jsonb)) c
     where btrim(coalesce(c->>'who', '')) = btrim(my_name)
    union all
    select jsonb_build_object(
             'date', coalesce(d2->>'d', ''),
             'kind', 'إيداع',
             'amount', nullif(d2->>'a', '')::numeric,
             'note', coalesce(d2->>'kind', ''),
             'officer', coalesce(d2->>'o', ''))
      from jsonb_array_elements(coalesce(doc->'deps', '[]'::jsonb)) d2
     where btrim(coalesce(d2->>'o', '')) = btrim(my_name)
    union all
    select jsonb_build_object(
             'date', '',
             'kind', 'مستحق',
             'amount', nullif(u->>'a', '')::numeric,
             'note', '',
             'officer', coalesce(u->>'o', ''))
      from jsonb_array_elements(coalesce(doc->'odue', '[]'::jsonb)) u
     where btrim(coalesce(u->>'o', '')) = btrim(my_name)
    union all
    select jsonb_build_object(
             'date', coalesce(h->>'d', ''),
             'kind', 'تسليم',
             'amount', nullif(h->>'expected', '')::numeric,
             'note', coalesce(h->>'note', ''),
             'officer', coalesce(h->>'from', ''))
      from jsonb_array_elements(coalesce(doc->'hand', '[]'::jsonb)) h
     where btrim(coalesce(h->>'from', '')) = btrim(my_name)
        or btrim(coalesce(h->>'to', '')) = btrim(my_name)
    union all
    select jsonb_build_object(
             'date', coalesce(l->>'from', ''),
             'kind', 'إجازة',
             'amount', null::numeric,
             'note', coalesce(l->>'note', ''),
             'officer', coalesce(l->>'o', ''))
      from jsonb_array_elements(coalesce(doc->'leaves', '[]'::jsonb)) l
     where btrim(coalesce(l->>'o', '')) = btrim(my_name)
  ) s;

  -- سجل العمليات: **النص الخام ما بيسافرش، والسطر اللي مش معروف ما بيتبعتش أصلًا.**
  -- الدالة بتحوّل العملية لوسم من جدول ثابت هنا، واللي مش في الجدول بيتشال من الرد — مش بيوصل
  -- للتطبيق. اللي بيخرج: تاريخ وسطر وصفه من عندنا، ومفيش حاجة من نص السيرفر.
  -- `log[].t` epoch بالميلي ثانية زي `meals[].at`، مش بالثواني — القسمة على ١٠٠٠ قبل `to_timestamp`.
  select coalesce(jsonb_agg(jsonb_build_object('at', l.at, 'label', l.label)), '[]'::jsonb)
    into logs
    from (
      select to_char(to_timestamp(nullif(g->>'t', '')::double precision / 1000), 'YYYY-MM-DD') as at,
             case
               when coalesce(g->>'a', '') like '%وجب%' then 'سجّلت أو عدّلت وجبة'
               when coalesce(g->>'a', '') like '%مشتر%' then 'سجّلت مشترى'
               when coalesce(g->>'a', '') like '%صرف%' then 'سجّلت صرف'
               when coalesce(g->>'a', '') like '%عهد%' then 'حرّكت عهدة'
               when coalesce(g->>'a', '') like '%خزن%' then 'حرّكت الخزنة'
               when coalesce(g->>'a', '') like '%دفع%' then 'سجّلت دفعة'
               when coalesce(g->>'a', '') like '%مسح%' then 'مسحت سطر'
               when coalesce(g->>'a', '') like '%حذف%' then 'مسحت سطر'
               when coalesce(g->>'a', '') like '%تعديل%' then 'عدّلت سطر'
               when coalesce(g->>'a', '') like '%تسليم%' then 'عملت تسليم'
             end as label
        from jsonb_array_elements(coalesce(doc->'log', '[]'::jsonb)) g
       where btrim(coalesce(g->>'u', '')) = btrim(my_name)
    ) l
   where l.label is not null;

  -- بالهوية: طلبات السداد والتسويات. **ومقفولة على الكتيبة كمان**: `user_id` لوحده بيرجّع سطور
  -- من كتيبة تانية لنفس العضو — ده اللي طلع في التجريبي.
  select coalesce(jsonb_agg(jsonb_build_object(
           'date', to_char(r.created_at, 'YYYY-MM-DD'),
           'kind', 'طلب سداد',
           'amount', r.amount,
           'note', coalesce(r.note, ''))), '[]'::jsonb)
    into pays
    from public.payment_requests r
   where r.user_id = me
     and r.battalion_id = st.battalion_id;

  select coalesce(jsonb_agg(jsonb_build_object(
           'date', '',
           'kind', 'تسوية',
           'amount', s2.balance,
           'note', 'الاسم: ' || coalesce(s2.name, ''))), '[]'::jsonb)
    into settles
    from public.member_settlements s2
   where s2.user_id = me
     and s2.battalion_id = st.battalion_id;

  -- الوجبات: هو اسم في `en` (أسماء الضباط)، مش في `eaters` (معرّفات). نصيبه = إجمالي الوجبة على
  -- عدد اللي أكلوا منها. محتوى الوجبة ومكوّناتها ما بيطلعوش.
  select coalesce(jsonb_build_object(
           'count', count(*),
           'share', coalesce(sum(
             coalesce(nullif(m->>'total', '')::numeric, 0)
             / greatest(1, jsonb_array_length(coalesce(m->'en', '[]'::jsonb)))), 0)),
         jsonb_build_object('count', 0, 'share', 0))
    into meals
    from jsonb_array_elements(coalesce(doc->'meals', '[]'::jsonb)) m
   where coalesce(m->'en', '[]'::jsonb) @> to_jsonb(btrim(my_name));

  return jsonb_build_object(
    'account', jsonb_build_object(
      'name', my_name,
      'role', 'officer',
      'battalion', coalesce((select b.name from public.battalions b
                              where b.id = st.battalion_id limit 1), ''),
      'joined_at', null,
      'discharged_at', null),
    'name_match_count', matches,
    'document_lines', lines,
    'log_lines', logs,
    'payments', pays,
    'settlements', settles,
    'meals', meals
  );
end $function$;

comment on function public.my_export(uuid) is
  'بيانات العضو المفصول: هو بس، من غير قراءة كتيبة. المصدر member_settlements + battalion_data.';

-- `anon` بيتشال صريح: `revoke ... from public` مابيشيلش المنح الصريح اللي Supabase بيحطه لأي دالة
-- جديدة، و`my_export` بتفحص `auth.uid()` فبترجع `not_authenticated` — بس التحصين الناقص مش حماية.
-- `authenticated` بيفضل: المفصول بيدخل بحسابه عشان يصدّر.
revoke all on function public.my_export(uuid) from public;
revoke execute on function public.my_export(uuid) from anon;
grant execute on function public.my_export(uuid) to authenticated;

-- ═══ قائمة الكتائب اللي كان فيها ═══
--
-- الاسم والمعرّف بس. مفيش أرقام ولا أعضاء ولا أي حاجة تانية — دي قائمة اختيار، مش بيانات.
create or replace function public.my_export_battalions()
returns jsonb
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  me uuid := auth.uid();
  out_json jsonb;
begin
  if me is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;

  select coalesce(jsonb_agg(jsonb_build_object(
           'battalion_id', s.battalion_id,
           'name', coalesce(b.name, '')) order by coalesce(b.name, '')), '[]'::jsonb)
    into out_json
    from (select distinct battalion_id from public.member_settlements where user_id = me) s
    left join public.battalions b on b.id = s.battalion_id;

  return out_json;
end $function$;

comment on function public.my_export_battalions() is
  'الكتائب اللي العضو كان فيها: الاسم والمعرّف بس، عشان يختار يصدّر أنهي واحدة.';

revoke all on function public.my_export_battalions() from public;
revoke execute on function public.my_export_battalions() from anon;
grant execute on function public.my_export_battalions() to authenticated;

-- ═══ سيناريو قبول على التجريبي: ضابط عنده تسويتين في كتيبتين ═══
--
-- ١) حساب اختبار ضابط، عضو في كتيبة أ، واتفصل، وبعدها انضم لكتيبة ب واتفصل.
-- ٢) `select public.my_export_battalions();` كحساب الاختبار ← **صفين**، الاسم والمعرّف بس.
-- ٣) `select public.my_export('<battalion_a>');` ← بياناته في أ بس. مفيش ولا سطر من ب.
-- ٤) `select public.my_export('<battalion_b>');` ← بياناته في ب بس. مفيش ولا سطر من أ.
-- ٥) في الاتنين: مفيش اسم ضابط تاني، ولا رقم خزنة، ولا مخزون، ولا إجمالي كتيبة.
-- ٦) حساب تاني بيفتح نفس الدالتين ← مفيش أي صف من الاتنين (الحماية بـ`auth.uid()`).
-- ٧) من غير تسجيل دخول (anon) ← `not_authenticated`، ومفيش تنفيذ أصلًا.

-- ═══ إثبات إن النص الخام مش موجود في الرد ═══
--
-- قراءة بس. الاتنين لازم يطلعوا زي المتوقع، وده اللي بيتقال في تقرير القبول بالأرقام.
--
-- ١) كل نص عملية في المستند: هل بيظهر في الرد؟
--
--   with r as (select public.my_export('<BATTALION_ID>') as j),
--        raw as (select g->>'a' as a
--                  from public.battalion_data d,
--                       jsonb_array_elements(coalesce(d.data->'log', '[]'::jsonb)) g
--                 where d.battalion_id = '<BATTALION_ID>')
--   select raw.a as raw_action,
--          (r.j::text like '%' || raw.a || '%') as appears_in_response
--     from r, raw
--    where coalesce(raw.a, '') <> '';
--
--   **المتوقع: `appears_in_response = false` في كل صف.** أي صف بـ`true` معناه النص الخام سافر.
--
-- ٢) مفاتيح `log_lines`:
--
--   select distinct jsonb_object_keys(e)
--     from jsonb_array_elements(public.my_export('<BATTALION_ID>')->'log_lines') e;
--
--   **المتوقع: `at` و`label` بس.** لو ظهر `action` أو `officer` أو أي مفتاح تاني، النقل ما كملش.
--
-- ٣) السطور المجهولة اتشالت من الرد:
--
--   select jsonb_array_length(public.my_export('<BATTALION_ID>')->'log_lines') as n,
--          public.my_export('<BATTALION_ID>')->'log_lines' as rows;
--
--   **المتوقع: `n` = عدد عملياته المعروفة بس.** السطر اللي نصه مش في الجدول مش موجود في `rows`،
--   ومفيش `label` فاضي في أي صف.

-- ═══ التحقق من المنح بعد التنفيذ (قراءة بس) ═══
--
--   select p.proname,
--          has_function_privilege('anon', p.oid, 'execute') as anon_can,
--          has_function_privilege('authenticated', p.oid, 'execute') as auth_can
--     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
--    where n.nspname = 'public' and p.proname in ('my_export', 'my_export_battalions');
--
--   **المتوقع: `anon_can = false` للاتنين، و`auth_can = true` للاتنين.**
