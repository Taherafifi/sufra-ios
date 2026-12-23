-- hand_over — **النص المطبّق على التجريبي بتاريخ ٢٢ ديسمبر ٢٠٢٦، ١٠:١٥.**
-- **ده المصدر الساري للدالة**: الـRPC بيحرّك الدور بس، والمستند بيتكتب من `push` قبله.
-- مفيش تنفيذ على الإنتاج. الإنتاج بكلمة طاهر بس، ومع النسخة الأخيرة.
--
-- الفرق الوحيد عن النسخة الحالية: اتشال نداء `save_data_v2` خالص. الدالة مابقتش بتقرا
-- `p_data` ولا بتكتب في `battalion_data` بأي شكل. عشان كده «لو الـRPC اترفض مفيش أي تغيير
-- في المستند» بقت صحيحة بالقوة مش بالترتيب: مفيش جملة تكتب المستند أصلًا.
--
-- التوقيع زي ما هو (p_to, p_base, p_data) عشان التطبيق ما يتغيّرش، و`p_data` بقت معامل
-- مهمَل: موجودة في التوقيع ومش بتتقرا ولا بتتكتب.
--
-- `p_base` بقى اختياري وبيفضل حارس: لو التطبيق بعته ولقى النسخة اتغيّرت، الرفض بيحصل
-- **قبل** أي تحديث دور. لو اتبعت null، الفحص بيتخطّى (الحالة: التطبيق بيعمل push الأول
-- وبعدين بينده التسليم بالنسخة الجديدة).

create or replace function public.hand_over(p_to uuid, p_base integer default null, p_data jsonb default null)
returns integer
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  my_battalion  uuid;
  my_role       text;
  my_status     text;
  my_owner_rows integer;
  to_role       text;
  to_status     text;
  to_battalion  uuid;
  cur_version   integer;
begin
  -- ١) مين بينده (نفس فحوص النسخة الحالية بالحرف)
  if auth.uid() is null then
    raise exception 'hand_over_not_signed_in';
  end if;
  if p_to = auth.uid() then
    raise exception 'hand_over_self';
  end if;

  -- `members_user_id_key` قيد unique على `(user_id)`: الحساب مالوش أكتر من صف في الجدول كله،
  -- فمستحيل يكون صاحب كتيبتين. الفرع ده حماية دفاعية للنهار اللي القيد يتشال فيه — مفيش سيناريو
  -- ليه في `supabase/fixtures/2026-12-22_hand_over_scenarios.sql` لأنه مش قابل للحصول تحت القيد،
  -- و`س١١` في نفس الملف بتتأكد إن القيد موجود.
  select count(*) into my_owner_rows
    from public.members m
   where m.user_id = auth.uid() and m.role = 'owner';
  if my_owner_rows > 1 then
    raise exception 'hand_over_caller_ambiguous';
  end if;

  select m.battalion_id, m.role, m.status
    into my_battalion, my_role, my_status
    from public.members m
   where m.user_id = auth.uid() and m.role = 'owner'
   for update;

  if my_battalion is null or my_role is distinct from 'owner' then
    raise exception 'hand_over_caller_not_owner';
  end if;
  if my_status is distinct from 'active' then
    raise exception 'hand_over_caller_inactive';
  end if;

  -- ٢) المستلم (نفس الفحوص)
  select m.role, m.status, m.battalion_id
    into to_role, to_status, to_battalion
    from public.members m
   where m.user_id = p_to
   order by (m.battalion_id = my_battalion) desc, m.battalion_id
   limit 1
   for update;

  if to_battalion is null or to_battalion <> my_battalion then
    raise exception 'hand_over_recipient_missing';
  end if;
  if to_status is distinct from 'active' then
    raise exception 'hand_over_recipient_inactive';
  end if;

  -- ٣) النسخة: حارس اختياري، وبيقع **قبل** أي تحديث دور
  select version into cur_version
    from public.battalion_data where battalion_id = my_battalion;
  if p_base is not null and cur_version is distinct from p_base then
    raise exception 'version_conflict';
  end if;

  -- ٤) الدور بس. مفيش أي كتابة على battalion_data هنا — لا حفظ ولا تحديث نسخة ولا updated_at.
  update public.members set role = 'officer'
   where user_id = auth.uid() and battalion_id = my_battalion;
  if not found then
    raise exception 'hand_over_caller_not_owner';
  end if;

  update public.members set role = 'owner'
   where user_id = p_to and battalion_id = my_battalion;
  if not found then
    raise exception 'hand_over_recipient_missing';
  end if;

  -- بيرجّع النسخة الحالية للمستند (اللي push كتبها)، عشان التطبيق يفضل ماسك رقم صح.
  return cur_version;
end;
$$;

revoke all on function public.hand_over(uuid, integer, jsonb) from public;
revoke all on function public.hand_over(uuid, integer, jsonb) from anon;
grant execute on function public.hand_over(uuid, integer, jsonb) to authenticated;
