-- تنظيف المنح — **جاهز للتنفيذ.** مفيش فيه أي تعديل على جسم دالة.
--
-- السبب: `set_security_key` معاه EXECUTE لـ`anon` على الإنتاج. Supabase بيحط default privileges على أي
-- دالة جديدة في `public`، و`revoke ... from public` لوحدها مش بتشيل المنح الصريح لـ`anon`.
--
-- ⚠ الدالة نفسها بترمي `question_recovery_closed` قبل أي حاجة، فالثغرة مش مفتوحة النهاردة. التنظيف
--   بيمنعها تبقى مفتوحة بكرة لو حد شال الرفض.
--
-- بيعمل إيه: يشيل EXECUTE من `anon` على `set_security_key`، ويسيبه لـ`authenticated` (وسيرفس رول).
-- إزاي ترجع: البلوك التاني تحت.
-- ملاحظة: البلوك بيلف على كل نسخة من الدالة بالاسم، فمش محتاج تعرف أنواع الباراميترز بالظبط.

do $$
declare r record;
begin
  for r in
    select p.oid::regprocedure as sig
      from pg_proc p
      join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public'
       and p.proname = 'set_security_key'
  loop
    execute format('revoke execute on function %s from anon', r.sig);
    execute format('grant execute on function %s to authenticated', r.sig);
    raise notice 'set_security_key: anon اتشال، authenticated فضل (%)', r.sig;
  end loop;
end $$;

-- الرجوع (لو احتاج):
-- do $$
-- declare r record;
-- begin
--   for r in select p.oid::regprocedure as sig from pg_proc p
--              join pg_namespace n on n.oid = p.pronamespace
--             where n.nspname = 'public' and p.proname = 'set_security_key'
--   loop execute format('grant execute on function %s to anon', r.sig); end loop;
-- end $$;

-- ═══ قراءة بس: كل دوال `public` ومين معاه EXECUTE ═══
-- بتعمل إيه: بتطلع الجدول الكامل للمنح، عشان تشوف لو فيه دالة تانية غير `set_security_key` معاها anon
-- ومش المفروض. مفيش تعديل. شغّلها قبل البلوك فوق وبعده.
--
--   select p.proname,
--          pg_get_function_identity_arguments(p.oid) as args,
--          has_function_privilege('anon', p.oid, 'execute') as anon_can,
--          has_function_privilege('authenticated', p.oid, 'execute') as auth_can
--     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
--    where n.nspname = 'public'
--    order by anon_can desc, p.proname;
