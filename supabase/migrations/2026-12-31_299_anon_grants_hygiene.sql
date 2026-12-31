-- حصر منح `anon` — على staging والريبو، بنفس الملف (بيتطبّق على الاتنين من غير تفريعات).
--
-- قراءة الإنتاج والتجريبي (٢٠٢٦-١٢-٣١، SELECTs على الكتالوج بس):
--   • الإنتاج: ٨ دوال `anon` معاه EXECUTE عليها — `code_kind` · `redeem_recovery_code` ·
--     `recover_key` · `is_usable_member` · `sufra_norm_name` · وتلات دوال تريجر
--     (`battalion_data_version_guard` · `enforce_battalion_code` · `invites_require_officer_link`).
--   • التجريبي: ٢٠ دالة — نفس التمانية + `fixture_*` (موجودة في التجريبي بس، ومش موجودة في الإنتاج
--     خالص). `fixture_*` بتفضل في التجريبي زي ما هي (أمر الناظر)، ومش بتتنقل للإنتاج.
--   • على الجداول: `anon` معاه كمان TRUNCATE وREFERENCES وTRIGGER على جداول منها `push_subs`
--     و`recovery_redeem_attempts`. التلاتة دول PostgREST ما بيحتاجهمش خالص، و`TRUNCATE` مش بيحترم RLS.
--
-- اللي بيعمله الملف:
--   ١) يشيل TRUNCATE/REFERENCES/TRIGGER من `anon` و`authenticated` على كل جداول `public`.
--   ٢) يشيل EXECUTE من `anon` (ومن PUBLIC، لأن ده اللي بيديه افتراضيًا) على كل دوال **وإجراءات**
--      `public` (`prokind in ('f','p')`، وبـ`ROUTINE` اللي بيغطي الاتنين)
--      **ما عدا** الخمسة اللي ليها مسار من غير تسجيل دخول، وبيرجّع المنح لـ`authenticated`
--      و`service_role` صريح: `code_kind` (تسجيل بمفتاح دعوة) · `redeem_recovery_code` (استرجاع الباسورد) ·
--      `recover_key` (استرجاع ذاتي، ومقفولة حاليًا) · `is_usable_member` (بتتنادى جوه سياسات RLS) ·
--      `sufra_norm_name` (دالة تطبيع بتتنادى من الدوال التانية والعميل).
--   ٣) `fixture_*` ما بتتلمسش: بتفضل في التجريبي بمنحها، ومش بتتنقل للإنتاج.
--
-- ⚠ سحب المنح من `PUBLIC` بيمس **كل دور** على القاعدة، مش `anon` بس: أي دور كان معتمد على منح
--   PUBLIC الافتراضي بيفقد EXECUTE، وبيعتمد على المنح الصريحة اللي الملف بيرجّعها
--   (`authenticated` و`service_role`). ده أوسع تغيير في الدفعة، ومحتاج مراجعة صريحة.
--
-- الملف idempotent: تشغيله مرتين مش بيغيّر حاجة، وبيشتغل على القاعدتين.
--
-- مفيش تنفيذ على أي قاعدة بيانات من هنا.

do $do$
declare
  r record;
  v_kept text[] := array['code_kind','redeem_recovery_code','recover_key',
                         'is_usable_member','sufra_norm_name'];
  v_count int := 0;
  -- الأدوار بتتقرا من الكتالوج: الملف لازم يشتغل على قاعدة فيها anon/authenticated/service_role
  -- (سوبابيز) وعلى قاعدة اختبار فيها بعضهم بس.
  v_anon boolean := exists (select 1 from pg_roles where rolname = 'anon');
  v_clients text[] := coalesce((select array_agg(rolname) from pg_roles
                                 where rolname in ('authenticated','service_role')), '{}'::text[]);
  v_role text;
begin
  -- ١) صلاحيات الجدول اللي PostgREST ما بيستخدمهاش
  for r in
    select c.oid::regclass as rel
      from pg_class c
     where c.relnamespace = 'public'::regnamespace
       and c.relkind in ('r','p','v','m','f')
  loop
    if v_anon then
      execute format('revoke truncate, references, trigger on %s from anon', r.rel);
    end if;
    foreach v_role in array v_clients loop
      execute format('revoke truncate, references, trigger on %s from %I', r.rel, v_role);
    end loop;
  end loop;

  -- ٢) EXECUTE: Postgres بيدي EXECUTE لـPUBLIC افتراضيًا، فسحب المنح من anon لوحده مش كفاية —
  --    لازم يتشال من PUBLIC ويتعاد للدورات اللي محتاجاه صريح.
  for r in
    select p.oid, p.proname
      from pg_proc p
     where p.pronamespace = 'public'::regnamespace
       and p.prokind in ('f','p')
       and p.proname <> all (v_kept)
       and p.proname not like 'fixture%'
     order by p.proname
  loop
    execute format('revoke execute on routine %s from public', r.oid::regprocedure);
    if v_anon then
      execute format('revoke execute on routine %s from anon', r.oid::regprocedure);
    end if;
    foreach v_role in array v_clients loop
      execute format('grant execute on routine %s to %I', r.oid::regprocedure, v_role);
    end loop;
    v_count := v_count + 1;
  end loop;

  -- المسارات الخمسة: anon بيفضل معاه EXECUTE صريح (مش معتمد على منح PUBLIC)
  for r in
    select p.oid, p.proname
      from pg_proc p
     where p.pronamespace = 'public'::regnamespace
       and p.prokind in ('f','p')
       and p.proname = any (v_kept)
     order by p.proname
  loop
    if v_anon then
      execute format('grant execute on routine %s to anon', r.oid::regprocedure);
    end if;
    foreach v_role in array v_clients loop
      execute format('grant execute on routine %s to %I', r.oid::regprocedure, v_role);
    end loop;
    raise notice 'anon: % مسموح', r.oid::regprocedure;
  end loop;

  raise notice 'anon: % دالة اتشال منها EXECUTE', v_count;
end $do$;

-- ملاحظة على `fixture_*`: بتفضل في التجريبي بمنحها (أمر الناظر: سيبها، احصرها بالاسم).
-- لو ظهرت في الإنتاج، ده خبر يتقال فورًا — والملف ده ما بيحذفش أي دالة.

-- الرجوع (لو احتاج): المنح بتترجع بالاسم من نفس الاستعلام:
--   select p.oid::regprocedure from pg_proc p where p.pronamespace='public'::regnamespace
--     and p.proname = '<اسم الدالة>';
--   ثم: grant execute on function <sig> to anon;

-- إثبات بعد التطبيق:
--   • `select p.proname from pg_proc p where p.pronamespace='public'::regnamespace
--        and has_function_privilege('anon', p.oid, 'execute') order by 1;`
--      → على الإنتاج: الخمسة بس. على التجريبي: الخمسة + `fixture_*`.
--   • `select count(*) from information_schema.role_table_grants
--        where table_schema='public' and grantee='anon' and privilege_type in ('TRUNCATE','REFERENCES','TRIGGER');` → صفر
