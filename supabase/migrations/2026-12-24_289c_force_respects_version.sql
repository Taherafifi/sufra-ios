-- بند ٢٨٩ (تكملة) — `p_force` ما بيتخطّاش حارس النسخة.
--
-- الإثبات على التجريبي: `save_data(p_base => v0-1, p_force => true)` **عدّى وكتب** (version 9→10)،
-- لأن `save_data` نفسها بتزوّد النسخة +1 فالـtrigger بيشوف زيادة نظيفة وما بيفرّقش بين إكراه
-- وsave عادي. (`p_force => false` + base قديم بيرجع `version_conflict` صح.)
--
-- الميجريشن ده بيحقن الشرط **جوه الدالة نفسها**، في أول جسمها، قبل أي قراءة أو كتابة:
--
--   if coalesce(p_force, false) and p_base is not null and exists (
--        select 1 from public.battalion_data d
--          join public.members m on m.battalion_id = d.battalion_id
--         where m.user_id = auth.uid()
--           and d.version is distinct from p_base)
--   then
--     raise exception 'version_conflict';
--   end if;
--
-- يعني: إكراه + نسخة أساس قديمة = رفض. إكراه + `p_base` null (أول حفظ، أو كتابة مش شرطية)
-- بيفضل شغّال زي ما هو — لأن مفيش نسخة بيتخطّاها.
--
-- جسم الدالة مش في الريبو، فالميجريشن بيقرا التعريف الحقيقي بـ`pg_get_functiondef` ويحقن في أول
-- `begin` بتاع الجسم. ولو الشكل مش متوقّع (مفيش `begin`، أو الدالة مش موجودة، أو الشرط موجود
-- بالفعل) بيفشل بجملة واضحة وما بيلمسش الدالة.
--
-- بيغطي `save_data` و`save_data_v2` — أي واحدة منهم بتاخد `p_force`.
-- مفيش تنفيذ على أي قاعدة بيانات من هنا.

do $mig$
declare
  fn text;
  def text;
  args text;
  lower_def text;
  tag_end int;
  body_at int;
  patched text;
  guard text;
begin
  guard := E'\n  -- ٢٨٩: الإكراه ما بيتخطّاش حارس النسخة\n'
        || E'  if coalesce(p_force, false) and p_base is not null and exists (\n'
        || E'       select 1 from public.battalion_data d\n'
        || E'         join public.members m on m.battalion_id = d.battalion_id\n'
        || E'        where m.user_id = auth.uid()\n'
        || E'          and d.version is distinct from p_base)\n'
        || E'  then\n'
        || E'    raise exception ''version_conflict'';\n'
        || E'  end if;\n';

  foreach fn in array array['save_data', 'save_data_v2'] loop
    def := null;
    args := null;

    select pg_get_functiondef(p.oid), pg_get_function_arguments(p.oid)
      into def, args
      from pg_proc p
      join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname = fn
     limit 1;

    if def is null then
      raise notice '% مش موجودة — مش محتاجة الشرط ده', fn;
      continue;
    end if;

    if position('p_force' in args) = 0 then
      raise notice '% مالهاش p_force — مش محتاجة الشرط ده', fn;
      continue;
    end if;
    if position('p_base' in args) = 0 then
      raise notice '% مالهاش p_base — الشرط مش بينطبق، مش هتلمسها', fn;
      continue;
    end if;

    if position('الإكراه ما بيتخطّاش حارس النسخة' in def) > 0 then
      raise notice '% فيها الشرط بالفعل', fn;
      continue;
    end if;

    lower_def := lower(def);

    -- آخر علامة دولار في رأس التعريف هي فاتحة الجسم (`AS $function$` أو `AS $$`)
    tag_end := 0;
    for i in 1..length(lower_def) loop
      if substr(lower_def, i, 4) = 'as $' then
        tag_end := i + 3;                       -- أول حرف بعد «as »
        exit;
      end if;
    end loop;
    if tag_end = 0 then
      raise exception 'مش لاقي بداية الجسم في تعريف % — مفيش تعديل', fn;
    end if;

    -- أول `begin` بعد بداية الجسم = جسم الدالة نفسه
    body_at := position('begin' in substr(lower_def, tag_end));
    if body_at = 0 then
      raise exception 'مش لاقي begin في جسم % — مفيش تعديل', fn;
    end if;
    body_at := tag_end + body_at - 1 + 4;       -- أول حرف بعد كلمة begin

    patched := substr(def, 1, body_at) || guard || substr(def, body_at + 1);

    if position('الإكراه ما بيتخطّاش حارس النسخة' in patched) = 0 then
      raise exception 'الحقن ما اتركّبش في % — مفيش تنفيذ', fn;
    end if;

    execute patched;
    raise notice '%: الشرط اتحقن', fn;
  end loop;
end $mig$;

-- إثبات بعد التطبيق (بند ٢٨٩):
--   • select public.save_data(p_base => <v-1>, p_data => '{}'::jsonb, p_force => true);
--     → `version_conflict`، والنسخة ما بتتغيّرش.
--   • select public.save_data(p_base => <v>, p_data => '{}'::jsonb, p_force => true);
--     → عدّى (النسخة أساس مطابقة، مفيش تخطّي).
--   • الحفظ العادي من التطبيق (p_force غايب/false) → زي ما كان.
--
-- الرجوع: إعادة تعريف الدالة من الدامب — مفيش rollback تلقائي.
