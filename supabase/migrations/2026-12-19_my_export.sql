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
-- اسمه هو، وسطور السجل بتاعته، وطلبات السداد والتسويات (بالهوية)، والوجبات (متوقفة لحد ما مفتاحها
-- يتأكد — تحت).
--
-- اللي **مش** بترجّعه: المخزون، المشتريات، الموردين، الخزنة، إجماليات الكتيبة، أسماء باقي الأعضاء،
-- وأي سطر مش مكتوب عليه اسمه.

create or replace function public.my_export(p_battalion uuid default null)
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
begin
  if me is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;

  -- تسويته: منها الكتيبة والاسم.
  --
  -- قرار طاهر: آخر كتيبة بس. **بس «آخر» محتاج عمود ترتيب، وأنا مش عارفه** — الأعمدة اللي وصلتني
  -- من الـinsert مفيهاش وقت. فالدالة بتاخد صف واحد، والباراميتر `p_battalion` بيسيب الباب مفتوح
  -- لتحديد الكتيبة من غير إعادة كتابة. أول ما اسم العمود يتأكد، سطر واحد بيتغير هنا.
  select * into st
    from public.member_settlements
   where user_id = me
     and (p_battalion is null or battalion_id = p_battalion)
   order by battalion_id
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

  -- سجل العمليات: النص الخام بيتشال في التطبيق، هنا بنبعت السطر بتاعه هو بس.
  select coalesce(jsonb_agg(jsonb_build_object(
             'at', to_char(to_timestamp(nullif(g->>'t', '')::double precision), 'YYYY-MM-DD'),
             'action', coalesce(g->>'a', ''),
             'officer', coalesce(g->>'u', ''))), '[]'::jsonb)
    into logs
    from jsonb_array_elements(coalesce(doc->'log', '[]'::jsonb)) g
   where btrim(coalesce(g->>'u', '')) = btrim(my_name);

  -- بالهوية: طلبات السداد والتسويات.
  select coalesce(jsonb_agg(jsonb_build_object(
           'date', to_char(r.created_at, 'YYYY-MM-DD'),
           'kind', 'طلب سداد',
           'amount', r.amount,
           'note', coalesce(r.note, ''))), '[]'::jsonb)
    into pays
    from public.payment_requests r
   where r.user_id = me;

  select coalesce(jsonb_agg(jsonb_build_object(
           'date', '',
           'kind', 'تسوية',
           'amount', s2.balance,
           'note', 'الاسم: ' || coalesce(s2.name, ''))), '[]'::jsonb)
    into settles
    from public.member_settlements s2
   where s2.user_id = me;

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
    -- الوجبات متوقفة: مفاتيح `meals` في المستند مش متأكدة، ومش هخمّن على حاجة بتخرج في ملف.
    'meals', jsonb_build_object('count', 0, 'share', 0)
  );
end $function$;

comment on function public.my_export(uuid) is
  'بيانات العضو المفصول: هو بس، من غير قراءة كتيبة. المصدر member_settlements + battalion_data.';

revoke all on function public.my_export(uuid) from public;
grant execute on function public.my_export(uuid) to authenticated;
