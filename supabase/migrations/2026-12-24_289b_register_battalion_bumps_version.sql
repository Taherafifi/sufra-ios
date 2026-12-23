-- بند ٢٨٩ب — `register_battalion` لازم تقدّم النسخة.
--
-- الـtrigger بتاع ٢٨٩/٢٩٠ بيرفض أي `update` على `battalion_data` ما بتقدّمش `version`.
-- `register_battalion` بتعمل `insert` للصف وبعدها `update` بتغيّر `data` بس، من غير `version + 1`
-- — فالtrigger بيرفضها، ومعناه: **أي كتيبة جديدة تتسجّل تفشل**. الملف ده بيسدّ الفجوة دي.
--
-- ليه مش نسخة كاملة من الدالة: جسم `register_battalion` مش في الريبو (دالة حيّة على القاعدة).
-- نسخة أكتبها من دماغي كانت هتبقى دالة تانية، مش الدالة اللي شغالة. فالميجريشن هنا **بيقرا
-- التعريف الحقيقي** بـ`pg_get_functiondef`، بيدوّر على جملة الـ`update` بتاعة `battalion_data`،
-- بيزوّد فيها `version = version + 1`، وبينفّذ التعريف المعدّل — ومفيش أي تغيير تاني في الدالة.
--
-- ولو الشكل مش اللي متوقّع (مفيش جملة update، أو فيها `version` أصلًا، أو أكتر من جملة)،
-- الميجريشن **بيفشل بجملة واضحة وبيسيب الدالة زي ما هي** — مش بيخمّن.
--
-- الترتيب: يتطبّق **قبل** `2026-12-24_289_290_version_guard.sql` (الـtrigger).
-- مفيش تنفيذ على أي قاعدة بيانات من هنا.

do $$
declare
  def text;
  patched text;
  head text;
  tail text;
  set_at int;
  semi_at int;
  stmt text;
  lower_def text;
  from_at int;
begin
  select pg_get_functiondef(p.oid)
    into def
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'register_battalion'
   limit 1;

  if def is null then
    raise exception 'register_battalion مش موجودة في public — الميجريشن ده مش للفورم دي';
  end if;

  lower_def := lower(def);

  -- جملة الـupdate على battalion_data: من الكلمة لآخر `;` بعدها
  from_at := position('update public.battalion_data' in lower_def);
  if from_at = 0 then
    from_at := position('update battalion_data' in lower_def);
  end if;
  if from_at = 0 then
    raise exception 'مفيش update على battalion_data جوه register_battalion — مفيش حاجة تتعدّل';
  end if;

  set_at := position(' set ' in substr(lower_def, from_at));
  if set_at = 0 then
    raise exception 'جملة الـupdate مفيهاش set — الشكل مش متوقّع، مفيش تعديل';
  end if;
  set_at := from_at + set_at - 1;             -- مكان « set » نفسه

  semi_at := position(';' in substr(lower_def, set_at));
  if semi_at = 0 then
    raise exception 'جملة الـupdate مالهاش آخر — الشكل مش متوقّع، مفيش تعديل';
  end if;

  stmt := substr(def, from_at, set_at + semi_at - from_at);

  if position('version' in lower(stmt)) > 0 then
    raise exception 'الـupdate بتاعت register_battalion بتلمس version بالفعل — مش محتاجة التعديل ده';
  end if;

  -- «set » → «set version = version + 1, »
  head := substr(def, 1, set_at + 4);          -- لحد آخر «set » شامل المسافة
  tail := substr(def, set_at + 5);
  patched := head || 'version = version + 1, ' || tail;

  if position('version = version + 1' in patched) = 0 then
    raise exception 'التعديل ما اتركّبش — مفيش تنفيذ';
  end if;

  execute patched;
  raise notice 'register_battalion: الـupdate بقت تقدّم النسخة';
end $$;

-- إثبات بعد التطبيق (بند ٢٨٩ب):
--   • تسجيل كتيبة جديدة من التطبيق → عدّى، و`select version from battalion_data where battalion_id = '<b>'`
--     بيطلع النسخة اللي بعد الـinsert + ١.
--   • `select prosrc from pg_proc where proname = 'register_battalion'` → فيه `version = version + 1`.
--
-- الرجوع: إعادة تعريف الدالة من النسخة اللي في الدامب (سطر ١١٢٤) — مفيش rollback تلقائي.
