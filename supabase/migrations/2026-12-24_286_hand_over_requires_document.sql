-- بند ٢٨٦ — `hand_over` بيسلّم الدور ويرجّع `null` لما صف `battalion_data` مش موجود.
--
-- اللي بيحصل دلوقتي: حارس النسخة بيقرا `cur_version` من `battalion_data`، ولما مفيش صف بيبقى
-- `cur_version` = null، والفحص (`p_base is not null and cur_version is distinct from p_base`)
-- بيتخطّى. بعدها الدور بيتنقل فعلًا في `members`، والدالة بترجّع `null` — يعني التطبيق يشوف رد
-- غير متوقع ويعتبره فشل، والسيرفر يكون التسليم حصل. المستند ما اتحفظش، فالحساب اتنقل لضابط
-- والتطبيق لسه فاكر إن التسليم ما تمّش.
--
-- الميجريشن ده بيحقن الشرط **جوه الدالة نفسها**، في أول جسمها، قبل أي تحديث دور:
--
--   if auth.uid() is not null and not exists (
--        select 1 from public.battalion_data d
--          join public.members m on m.battalion_id = d.battalion_id
--         where m.user_id = auth.uid())
--   then
--     raise exception 'hand_over_no_document';
--   end if;
--
-- الشرط مستقل بنفسه (بيقرا `auth.uid()` بنفسه) عشان ما يعتمدش على متغيّرات الدالة أو ترتيب
-- جملها. و`auth.uid() is not null` مقصودة: اللي مش مسجّل دخول لازم ياخد `hand_over_not_signed_in`
-- زي ما كان، مش `hand_over_no_document`.
--
-- جسم الدالة مش في الريبو، فالميجريشن بيقرا التعريف الحقيقي بـ`pg_get_functiondef` ويحقن في أول
-- `begin` بتاع الجسم. ولو الشكل مش متوقّع (مفيش `begin`، أو الدالة مش موجودة، أو الشرط موجود
-- بالفعل) بيفشل بجملة واضحة وما بيلمسش الدالة. **مفيش تنفيذ على أي قاعدة بيانات من هنا.**

do $mig$
declare
  def text;
  lower_def text;
  tag_end int;
  body_at int;
  patched text;
  guard text;
begin
  guard := E'\n  -- ٢٨٦: التسليم ما بيمشيش على مستند مش موجود\n'
        || E'  if auth.uid() is not null and not exists (\n'
        || E'       select 1 from public.battalion_data d\n'
        || E'         join public.members m on m.battalion_id = d.battalion_id\n'
        || E'        where m.user_id = auth.uid())\n'
        || E'  then\n'
        || E'    raise exception ''hand_over_no_document'';\n'
        || E'  end if;\n';

  select pg_get_functiondef(p.oid)
    into def
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'hand_over'
   limit 1;

  if def is null then
    raise exception 'مش لاقي public.hand_over — مفيش تعديل';
  end if;

  if position('التسليم ما بيمشيش على مستند مش موجود' in def) > 0 then
    raise notice 'hand_over فيها الشرط بالفعل';
    return;
  end if;

  lower_def := lower(def);

  -- أول «as $» في التعريف هي فاتحة الجسم (`AS $function$` أو `AS $$`)
  tag_end := 0;
  for i in 1..length(lower_def) loop
    if substr(lower_def, i, 4) = 'as $' then
      tag_end := i + 3;                         -- أول حرف بعد «as »
      exit;
    end if;
  end loop;
  if tag_end = 0 then
    raise exception 'مش لاقي بداية الجسم في تعريف hand_over — مفيش تعديل';
  end if;

  -- أول `begin` بعد بداية الجسم = جسم الدالة نفسه
  body_at := position('begin' in substr(lower_def, tag_end));
  if body_at = 0 then
    raise exception 'مش لاقي begin في جسم hand_over — مفيش تعديل';
  end if;
  body_at := tag_end + body_at - 1 + 4;         -- أول حرف بعد كلمة begin

  patched := substr(def, 1, body_at) || guard || substr(def, body_at + 1);

  if position('التسليم ما بيمشيش على مستند مش موجود' in patched) = 0 then
    raise exception 'الحقن ما اتركّبش في hand_over — مفيش تنفيذ';
  end if;

  execute patched;
  raise notice 'hand_over: الشرط اتحقن';
end $mig$;

-- إثبات بعد التطبيق (بند ٢٨٦):
--   • كتيبة من غير صف `battalion_data` + نداء `hand_over` → `hand_over_no_document`،
--     والدور **ما اتنقلش** (`members.role` زي ما هو للاتنين).
--   • نفس الكتيبة وفيها صف → التسليم بيمشي زي الأول.
--   • مش مسجّل دخول → `hand_over_not_signed_in` (الجملة القديمة، مش الجديدة).
--
-- الرجوع: إعادة تعريف الدالة من الدامب — مفيش rollback تلقائي.
