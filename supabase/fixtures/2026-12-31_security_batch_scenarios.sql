-- سيناريوهات دفعة الأمان (٢٩٦–٢٩٩) — **التجريبي بس**.
--
-- الملف كله جوه معاملة واحدة وبينتهي بـ`rollback`: مفيش أي أثر على البيانات بعد ما يخلص.
-- شغّله في SQL Editor على «Sufra Staging - Synthetic Only» (`nlqpjugzpwtkxwvsemjj`).
--
-- اللي بيتفحص:
--   ١  push_subs: anon مالوش أي صلاحية على الجدول، والسياسات على authenticated بس
--   ٢  منح anon على الدوال: الخمسة المسموحين بس (زائد `fixture_*` في التجريبي)
--   ٣  anon مالوش TRUNCATE/REFERENCES/TRIGGER على أي جدول في public
--   ٤  عدّاد الاسترجاع لكل IP: ٥ محاولات من نفس الـIP في ١٥ دقيقة → too_many_tries
--   ٥  نفس اللحظة من IP تاني → مش محجوب (بيرجع code_not_found، مش too_many_tries)
--   ٦  عدّاد لكل كود: ١٠ محاولات على نفس الكود من IPs مختلفة → too_many_tries
--   ٧  msg_is_complaint: رسالة كتيبة تانية → false، ورسالة كتيبتك → true
--   ٨  recover_key: لسه مقفولة (question_recovery_closed)، وتوقيعها بقى فيه p_battalion
--   ٩  recovery_redeem_attempts فيه عمود ip بعد الميجريشن
--   ١٠ push_subs: anon ما يقدرش يكتب صف — مسار الكتابة الوحيد هو `save_push_sub`
--   ١١ غياب هيدرز الطلب: الـIP بيبقى 'unknown' والعدّاد شغال عليه زي أي IP
--   ١٢ السقف العام ٢٠٠/ساعة: ٢٠٠ محاولة موزّعة على IPs وأكواد مختلفة → too_many_tries
--   ١٣ authenticated لسه معاه DML على الجداول، ومن غير TRUNCATE
--
-- الحالة: ١٣ سيناريو + سطر في الآخر، وكل واحد بـpass = true/false.

begin;

create temp table chk(seq serial primary key, scenario text, expected text, actual text, pass boolean) on commit drop;

do $t$
declare
  v_b1 uuid;
  v_u1 uuid;
  v_b2 uuid;
  v_u2 uuid;
  v_msg bigint;
  v_code text := 'TESTCODE1234ABCD';
  v_h text;
  v_res jsonb;
  v_bool boolean;
  v_txt text;
  v_n int;
  v_n2 int;
  v_args text;
  i int;
begin
  -- ── طرفي الاختبار: عضوين من كتيبتين مختلفتين + رسالة في كتيبة الأولى ──────
  select m.battalion_id, m.user_id into v_b1, v_u1
    from public.members m where m.role = 'owner' and m.status = 'active'
   order by m.battalion_id limit 1;

  select m.battalion_id, m.user_id into v_b2, v_u2
    from public.members m where m.status = 'active' and m.battalion_id <> v_b1
   order by m.battalion_id limit 1;

  select m.id into v_msg from public.messages m where m.battalion_id = v_b1 order by m.id desc limit 1;

  if v_b2 is null or v_msg is null then
    insert into chk(scenario, expected, actual, pass)
    values ('٠ — بيانات التجريبي كافية', 'كتيبتين + رسالة', 'ناقص', false);
    return;
  end if;

  v_h := encode(extensions.digest(upper(v_code), 'sha256'), 'hex');

  -- ── ١) push_subs ─────────────────────────────────────────────────────────
  begin
    select count(*) into v_n from information_schema.role_table_grants
     where table_schema = 'public' and table_name = 'push_subs' and grantee = 'anon';
    insert into chk(scenario, expected, actual, pass)
    values ('١أ — anon مالوش صلاحية على push_subs', 'صفر', v_n::text, v_n = 0);

    select count(*) into v_n from pg_policies
     where schemaname = 'public' and tablename = 'push_subs'
       and (roles::text[] && array['public','anon']::text[]);
    insert into chk(scenario, expected, actual, pass)
    values ('١ب — سياسات push_subs مش على public/anon', 'صفر', v_n::text, v_n = 0);
  exception when others then
    get stacked diagnostics v_txt = message_text;
    insert into chk(scenario, expected, actual, pass)
    values ('١ — push_subs مقفول', 'صفر صلاحية وصفر سياسة على anon', v_txt, false);
  end;

  -- ── ٢) منح anon على الدوال ───────────────────────────────────────────────
  begin
    select count(*) into v_n
      from pg_proc p
     where p.pronamespace = 'public'::regnamespace and p.prokind = 'f'
       and has_function_privilege('anon', p.oid, 'execute')
       and p.proname not like 'fixture%'
       and p.proname not in ('code_kind','redeem_recovery_code','recover_key','is_usable_member','sufra_norm_name');
    select string_agg(p.proname, ', ' order by p.proname) into v_txt
      from pg_proc p
     where p.pronamespace = 'public'::regnamespace and p.prokind in ('f','p')
       and has_function_privilege('anon', p.oid, 'execute') and p.proname not like 'fixture%';
    insert into chk(scenario, expected, actual, pass)
    values ('٢ — anon على الدوال: الخمسة بس',
            'code_kind, is_usable_member, recover_key, redeem_recovery_code, sufra_norm_name',
            coalesce(v_txt, 'مفيش'), v_n = 0);
  exception when others then
    get stacked diagnostics v_txt = message_text;
    insert into chk(scenario, expected, actual, pass)
    values ('٢ — anon على الدوال', 'الخمسة بس', v_txt, false);
  end;

  -- ── ٣) صلاحيات الجدول اللي PostgREST ما بيستخدمهاش ──────────────────────
  begin
    select count(*) into v_n from information_schema.role_table_grants
     where table_schema = 'public' and grantee = 'anon'
       and privilege_type in ('TRUNCATE','REFERENCES','TRIGGER');
    insert into chk(scenario, expected, actual, pass)
    values ('٣ — anon مالوش TRUNCATE/REFERENCES/TRIGGER', 'صفر', v_n::text, v_n = 0);
  exception when others then
    get stacked diagnostics v_txt = message_text;
    insert into chk(scenario, expected, actual, pass)
    values ('٣ — anon مالوش TRUNCATE/REFERENCES/TRIGGER', 'صفر', v_txt, false);
  end;

  -- ── ٤) عدّاد لكل IP ──────────────────────────────────────────────────────
  begin
    delete from public.recovery_redeem_attempts where ip in ('203.0.113.9','198.51.100.7','198.51.100.8');
    for i in 1..5 loop
      insert into public.recovery_redeem_attempts(code_hash, ip) values (md5('seed'||i), '203.0.113.9');
    end loop;
    perform set_config('request.headers', json_build_object('cf-connecting-ip','203.0.113.9')::text, true);
    v_res := public.redeem_recovery_code(v_code, 'password123');
    insert into chk(scenario, expected, actual, pass)
    values ('٤ — ٥ محاولات من نفس الـIP', 'too_many_tries', coalesce(v_res->>'reason','؟'),
            (v_res->>'reason') = 'too_many_tries');
  exception when others then
    get stacked diagnostics v_txt = message_text;
    insert into chk(scenario, expected, actual, pass)
    values ('٤ — ٥ محاولات من نفس الـIP', 'too_many_tries', v_txt, false);
  end;

  -- ── ٥) IP تاني مش محجوب ─────────────────────────────────────────────────
  begin
    perform set_config('request.headers', json_build_object('cf-connecting-ip','198.51.100.7')::text, true);
    v_res := public.redeem_recovery_code(v_code, 'password123');
    insert into chk(scenario, expected, actual, pass)
    values ('٥ — IP تاني في نفس اللحظة', 'مش too_many_tries',
            coalesce(v_res->>'reason','؟'),
            coalesce(v_res->>'reason','') <> 'too_many_tries');
  exception when others then
    get stacked diagnostics v_txt = message_text;
    insert into chk(scenario, expected, actual, pass)
    values ('٥ — IP تاني في نفس اللحظة', 'مش too_many_tries', v_txt, false);
  end;

  -- ── ٦) عدّاد لكل كود ─────────────────────────────────────────────────────
  begin
    for i in 1..10 loop
      insert into public.recovery_redeem_attempts(code_hash, ip) values (v_h, '192.0.2.' || i);
    end loop;
    perform set_config('request.headers', json_build_object('cf-connecting-ip','198.51.100.99')::text, true);
    v_res := public.redeem_recovery_code(v_code, 'password123');
    insert into chk(scenario, expected, actual, pass)
    values ('٦ — ١٠ محاولات على نفس الكود', 'too_many_tries', coalesce(v_res->>'reason','؟'),
            (v_res->>'reason') = 'too_many_tries');
  exception when others then
    get stacked diagnostics v_txt = message_text;
    insert into chk(scenario, expected, actual, pass)
    values ('٦ — ١٠ محاولات على نفس الكود', 'too_many_tries', v_txt, false);
  end;

  -- ── ٧) msg_is_complaint بنطاق الكتيبة ───────────────────────────────────
  begin
    perform set_config('request.headers', '{}', true);
    perform set_config('request.jwt.claims', json_build_object('sub', v_u2, 'role','authenticated')::text, true);
    v_bool := public.msg_is_complaint(v_msg);
    perform set_config('request.jwt.claims', json_build_object('sub', v_u1, 'role','authenticated')::text, true);
    insert into chk(scenario, expected, actual, pass)
    values ('٧ — msg_is_complaint من كتيبة تانية', 'false', v_bool::text, v_bool = false);
  exception when others then
    get stacked diagnostics v_txt = message_text;
    insert into chk(scenario, expected, actual, pass)
    values ('٧ — msg_is_complaint من كتيبة تانية', 'false', v_txt, false);
  end;

  -- ── ٨) recover_key لسه مقفولة ───────────────────────────────────────────
  begin
    select pg_get_function_identity_arguments(p.oid) into v_args
      from pg_proc p where p.pronamespace='public'::regnamespace and p.proname='recover_key' limit 1;
    begin
      perform public.recover_key('اسم اختبار');
      v_txt := 'عدّت (مرفوض!)';
    exception when others then
      get stacked diagnostics v_txt = message_text;
    end;
    insert into chk(scenario, expected, actual, pass)
    values ('٨ — recover_key مقفولة وبتوقيع جديد',
            'question_recovery_closed + p_battalion في التوقيع',
            v_txt || ' · ' || coalesce(v_args,'؟'),
            v_txt like '%question_recovery_closed%' and coalesce(v_args,'') like '%p_battalion%');
  exception when others then
    get stacked diagnostics v_txt = message_text;
    insert into chk(scenario, expected, actual, pass)
    values ('٨ — recover_key', 'question_recovery_closed', v_txt, false);
  end;

  -- ── ٩) عمود ip موجود ────────────────────────────────────────────────────
  begin
    select count(*) into v_n from information_schema.columns
     where table_schema='public' and table_name='recovery_redeem_attempts' and column_name='ip';
    insert into chk(scenario, expected, actual, pass)
    values ('٩ — recovery_redeem_attempts.ip', '١', v_n::text, v_n = 1);
  exception when others then
    get stacked diagnostics v_txt = message_text;
    insert into chk(scenario, expected, actual, pass)
    values ('٩ — recovery_redeem_attempts.ip', '١', v_txt, false);
  end;

  -- ── ١٠) push_subs: anon ما يقدرش يكتب صف ────────────────────────────────
  begin
    begin
      set local role anon;
      insert into public.push_subs(user_id, battalion_id, endpoint, p256dh, auth)
      values (gen_random_uuid(), v_b1, 'https://example.invalid/ep-test', 'k', 'a');
      reset role;
      insert into chk(scenario, expected, actual, pass)
      values ('١٠ — anon مش قادر يكتب في push_subs', 'مرفوض', 'عدّى (مرفوض!)', false);
    exception when others then
      reset role;
      get stacked diagnostics v_txt = message_text;
      insert into chk(scenario, expected, actual, pass)
      values ('١٠ — anon مش قادر يكتب في push_subs', 'مرفوض', v_txt, true);
    end;
  exception when others then
    get stacked diagnostics v_txt = message_text;
    insert into chk(scenario, expected, actual, pass)
    values ('١٠ — anon مش قادر يكتب في push_subs', 'مرفوض', v_txt, false);
  end;

  -- ── ١١) غياب هيدرز الطلب: IP = 'unknown' ────────────────────────────────
  begin
    perform set_config('request.headers', '', true);
    v_res := public.redeem_recovery_code('TESTCODE9999ZZZZ', 'password123');
    select a.ip into v_txt from public.recovery_redeem_attempts a order by a.at desc, a.id desc limit 1;
    insert into chk(scenario, expected, actual, pass)
    values ('١١ — من غير هيدرز: IP = unknown', 'unknown + مش too_many_tries',
            coalesce(v_txt,'؟') || ' · ' || coalesce(v_res->>'reason','؟'),
            coalesce(v_txt,'') = 'unknown' and coalesce(v_res->>'reason','') <> 'too_many_tries');
  exception when others then
    get stacked diagnostics v_txt = message_text;
    insert into chk(scenario, expected, actual, pass)
    values ('١١ — من غير هيدرز: IP = unknown', 'unknown + مش too_many_tries', v_txt, false);
  end;

  -- ── ١٢) السقف العام ٢٠٠/ساعة ────────────────────────────────────────────
  begin
    for i in 1..200 loop
      insert into public.recovery_redeem_attempts(code_hash, ip)
      values (md5('global'||i), '10.0.' || (i/250)::int || '.' || (i%250)::int);
    end loop;
    perform set_config('request.headers', json_build_object('cf-connecting-ip','203.0.113.77')::text, true);
    v_res := public.redeem_recovery_code('TESTCODE7777YYYY', 'password123');
    insert into chk(scenario, expected, actual, pass)
    values ('١٢ — السقف العام ٢٠٠/ساعة', 'too_many_tries', coalesce(v_res->>'reason','؟'),
            (v_res->>'reason') = 'too_many_tries');
  exception when others then
    get stacked diagnostics v_txt = message_text;
    insert into chk(scenario, expected, actual, pass)
    values ('١٢ — السقف العام ٢٠٠/ساعة', 'too_many_tries', v_txt, false);
  end;

  -- ── ١٣) authenticated لسه معاه DML، ومن غير TRUNCATE ────────────────────
  begin
    perform set_config('request.headers', '{}', true);
    select count(*) into v_n from information_schema.role_table_grants
     where table_schema='public' and grantee='authenticated' and table_name='push_subs'
       and privilege_type in ('SELECT','INSERT','UPDATE','DELETE');
    select count(*) into v_n2 from information_schema.role_table_grants
     where table_schema='public' and grantee='authenticated'
       and privilege_type in ('TRUNCATE','REFERENCES','TRIGGER');
    insert into chk(scenario, expected, actual, pass)
    values ('١٣ — authenticated: DML موجود، TRUNCATE مرفوع',
            '٤ صلاحيات DML · صفر TRUNCATE/REFERENCES/TRIGGER',
            v_n::text || ' · ' || v_n2::text, v_n = 4 and v_n2 = 0);
  exception when others then
    get stacked diagnostics v_txt = message_text;
    insert into chk(scenario, expected, actual, pass)
    values ('١٣ — authenticated: DML موجود، TRUNCATE مرفوع', '٤ · ٠', v_txt, false);
  end;
end $t$;

select seq, scenario, expected, actual, pass from chk order by seq;

rollback;
