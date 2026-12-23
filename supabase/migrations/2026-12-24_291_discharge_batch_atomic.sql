-- بند ٢٩١ — دفعة الخروج مش ذرّية كوحدة.
--
-- العَرَض: فشل في نص الدفعة بيسيب اللي قبله متسجّل، فالحساب بيطلع نصّه.
-- السبب: الدفعة بتتنفّذ كنداءات منفصلة (صف ورا صف)، وكل نداء بيكمّل لوحده.
--
-- الحل هنا: دالة واحدة بتاخد كل الأسماء وتعملهم في **جملة UPDATE واحدة**. في Postgres الجملة
-- الواحدة معاملة واحدة: إما كل الصفوف أو مفيش صف. ولو أي اسم في القائمة مش عضو نشط في نفس
-- الكتيبة، الدالة بترفض الدفعة **قبل** ما تكتب أي حاجة.
--
-- التطبيق: بدل ما ينادي فصل لكل عضو في لوب، بينادي `discharge_members(p_user_ids => [...])` مرة.
-- (لو الشاشة بتفصل واحد واحد بقرار من المستخدم، ده مش دفعة ومالهاش علاقة بالبند.)
--
-- مفيش تنفيذ على أي قاعدة بيانات من هنا.

create or replace function public.discharge_members(p_user_ids uuid[])
returns integer
language plpgsql
security definer
set search_path = public, pg_temp
as $function$
declare
  my_battalion uuid;
  asked int;
  active int;
  done int;
begin
  if auth.uid() is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;

  select m.battalion_id into my_battalion from public.members m where m.user_id = auth.uid();
  if my_battalion is null or not public.sufra_is_manager(my_battalion) then
    raise exception 'not_manager' using errcode = '42501';
  end if;

  if p_user_ids is null or array_length(p_user_ids, 1) is null then
    return 0;
  end if;

  -- كل الأسماء المطلوبة لازم تكون أعضاء نشطين في نفس الكتيبة — وإلا مفيش كتابة خالص
  select count(distinct t.uid) into asked from unnest(p_user_ids) as t(uid);
  select count(*) into active
    from public.members m
   where m.user_id = any(p_user_ids)
     and m.battalion_id = my_battalion
     and m.status = 'active';
  if active <> asked then
    raise exception 'member_not_active' using errcode = 'P0001',
      detail = 'في اسم في الدفعة مش عضو نشط في الكتيبة — الدفعة ما اتكتبتش';
  end if;

  -- جملة واحدة: كلهم أو مفيش حد
  update public.members m
     set status = 'discharged',
         discharged_at = now(),
         discharged_by = auth.uid()
   where m.user_id = any(p_user_ids)
     and m.battalion_id = my_battalion;
  get diagnostics done = row_count;

  return done;
end $function$;

revoke all on function public.discharge_members(uuid[]) from public;
revoke all on function public.discharge_members(uuid[]) from anon;
grant execute on function public.discharge_members(uuid[]) to authenticated;

-- إثبات بعد التطبيق:
--   • قائمة فيها عضو نشط + اسم مش عضو → `member_not_active`، و`select count(*) ... status='discharged'`
--     ما اتغيّرش (ولا صف اتكتب).
--   • قائمة كلها نشطة → العدد اللي رجع = طول القائمة، وكلهم `discharged` في نفس اللحظة.
--
-- الرجوع: `drop function public.discharge_members(uuid[]);`
