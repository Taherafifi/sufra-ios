-- سيناريوهات حارس الحالة وحارس الرصيد الافتتاحي — **التجريبي بس**.
--
-- الملف كله جوه معاملة واحدة وبينتهي بـ`rollback`: مفيش أي أثر على البيانات بعد ما يخلص.
-- شغّله في SQL Editor على مشروع «Sufra Staging - Synthetic Only» (ref `nlqpjugzpwtkxwvsemjj`).
--
-- اللي بيتفحص:
--   ٠   كتيبة اختبار جديدة، مستند فاضي من الحركات
--   ١   تعديل الافتتاحي قبل أول حركة → بيعدي
--   ٢   أول حركة حقيقية (شراء) → بتتسجل، والمستند بقى فيه حركة
--   ٢ب  حفظ عادي بعد الحركة من غير لمس الافتتاحي → بيعدي
--   ٣   تعديل الافتتاحي بعد الحركة من غير مسار التصحيح → opening_balance_locked
--   ٤   نفس الحاجة مع سطر سجل ملفّق وعلم مقفول → مرفوض
--   ٥   علم التصحيح مفتوح وسطر السجل ناقص (سبب قصير) → opening_correction_invalid
--   ٦   battalion_data_version_guard لسه شغال → version_not_advanced
--   ٧   closed_month_guard لسه شغال → closed_month_readonly
--   ٨   correct_opening_balance بسبب قصير → reason_required
--   ٩   correct_opening_balance بمفتاح مش افتتاحي → bad_changes
--   ١٠  correct_opening_balance من غير تأكيد → confirmation_required
--   ١١  correct_opening_balance صح → بيعدي، والنسخة +١، وسطر السجل مكتوب بالقيم قبل/بعد
--   ١٢  بعد التصحيح: تعديل افتتاحي تاني مباشرة → مرفوض تاني (القفل رجع)
--   ١٣  نص `sufra_is_manager` من غير `coalesce` على الحالة
--   ١٤  عضو حالته `discharged` → الدالة false، ولما ترجع `active` → true
--   ١٥  الحالة `null` → 23502 (NOT NULL) · الحالة `''` → 23514 (القيد)
--   ١٦  تصحيح افتتاحي على كتيبة من غير حركة → بيعدي، و`openingLog` مش بيتحسب حركة
--   ١٧  بعد التصحيح وقبل أي حركة: تعديل مباشر للافتتاحي → بيعدي (لسه حر — السجل مش بداية قفل)
--   ١٨  تحديث بيغيّر updated_at/updated_by بس → بيعدي
--   ١٩  أول حركة حقيقية على نفس الكتيبة، وبعدها تعديل مباشر للافتتاحي → opening_balance_locked
--   ٢٠  مستخدم جديد من غير كود دعوة → battalion_code_required (الحارس شغال، مفيش تجاوز)
--
-- الحالة: ٢٤ سطر دايماً — ٢٣ سيناريو (٠ · ١ · ٢ · ٢ب · ٣–٧ · ٨–١٢ · ١٣ · ١٤ · ١٥أ · ١٥ب · ١٦–٢٠) + T.
-- كل سيناريو بيطلع سطر واحد بس: لو الإعداد فشل، سطره بيقول كده بنتيجة false بدل ما يختفي.
-- بـpass = true/false.

begin;

create temp table chk(seq serial primary key, scenario text, expected text, actual text, pass boolean) on commit drop;

do $t$
declare
  v_b      uuid;
  v_doc    jsonb;
  v_ver    integer;
  v_msg    text;
  v_ok     boolean;
  v_ok2    boolean;
  v_json   jsonb;
  v_mb     uuid;
  v_b2     uuid;
  v_muid   uuid;
  v_mver   integer;
  v_code   text;
begin
  -- ── ٠) كتيبة اختبار صناعية (جوه المعاملة، هتترجع مع الـrollback) ────────────
  insert into public.battalions(name) values ('TEST — opening guard (rollback)')
  returning id into v_b;

  insert into public.battalion_data(battalion_id, data, version)
  values (v_b,
    '{"officers":[{"id":"o-test","name":"ضابط اختبار"}],"settings":{"currency":"EGP"},"cash0":1000,"per":1,"perStart":"2026-12-01"}'::jsonb,
    1);

  select data into v_doc from public.battalion_data where battalion_id = v_b;
  insert into chk(scenario, expected, actual, pass)
  values ('٠ — مستند اختبار جديد', 'مفيش حركة',
          case when public.battalion_has_movements(v_doc) then 'فيه حركة' else 'مفيش حركة' end,
          public.battalion_has_movements(v_doc) = false);

  -- ── ١) الافتتاحي مفتوح قبل أول حركة ─────────────────────────────────────────
  begin
    update public.battalion_data set data = data || '{"cash0": 1500}'::jsonb, version = version + 1
     where battalion_id = v_b;
    select data into v_doc from public.battalion_data where battalion_id = v_b;
    insert into chk(scenario, expected, actual, pass)
    values ('١ — تعديل الافتتاحي قبل أي حركة', 'بيعدي و cash0 = 1500',
            'cash0 = ' || coalesce(v_doc->>'cash0','؟'),
            (v_doc->>'cash0')::numeric = 1500);
  exception when others then
    get stacked diagnostics v_msg = message_text;
    insert into chk(scenario, expected, actual, pass) values ('١ — تعديل الافتتاحي قبل أي حركة', 'بيعدي و cash0 = 1500', v_msg, false);
  end;

  -- ── ٢) أول حركة حقيقية ─────────────────────────────────────────────────────
  begin
    update public.battalion_data
       set data = data || '{"buys":[{"id":"b1","item":"رز","unit":"ك","qty":1,"total":100,"d":"2026-11-20"}]}'::jsonb,
           version = version + 1
     where battalion_id = v_b;
    select data into v_doc from public.battalion_data where battalion_id = v_b;
    insert into chk(scenario, expected, actual, pass)
    values ('٢ — تسجيل أول حركة (شراء)', 'المستند بقى فيه حركة',
            case when public.battalion_has_movements(v_doc) then 'فيه حركة' else 'مفيش حركة' end,
            public.battalion_has_movements(v_doc));
  exception when others then
    get stacked diagnostics v_msg = message_text;
    insert into chk(scenario, expected, actual, pass) values ('٢ — تسجيل أول حركة (شراء)', 'المستند بقى فيه حركة', v_msg, false);
  end;

  -- ── ٢ب) حفظ عادي بعد الحركة من غير لمس الافتتاحي ──────────────────────────
  begin
    update public.battalion_data
       set data = jsonb_set(data, '{buys}',
                     coalesce(data->'buys','[]'::jsonb)
                     || jsonb_build_array(jsonb_build_object('id','b2','item','سكر','total',50))),
           version = version + 1
     where battalion_id = v_b;
    select jsonb_array_length(data->'buys') into v_ver from public.battalion_data where battalion_id = v_b;
    insert into chk(scenario, expected, actual, pass)
    values ('٢ب — حفظ عادي بعد الحركة', 'بيعدي وعدد المشتريات ٢', v_ver::text, v_ver = 2);
  exception when others then
    get stacked diagnostics v_msg = message_text;
    insert into chk(scenario, expected, actual, pass) values ('٢ب — حفظ عادي بعد الحركة', 'بيعدي وعدد المشتريات ٢', v_msg, false);
  end;

  -- ── ٣) تعديل الافتتاحي بعد الحركة من غير مسار التصحيح ─────────────────────
  begin
    update public.battalion_data set data = data || '{"cash0": 2000}'::jsonb, version = version + 1
     where battalion_id = v_b;
    insert into chk(scenario, expected, actual, pass) values ('٣ — تعديل الافتتاحي بعد أول حركة', 'opening_balance_locked', 'عدّى (مرفوض!)', false);
  exception when others then
    get stacked diagnostics v_msg = message_text;
    insert into chk(scenario, expected, actual, pass) values ('٣ — تعديل الافتتاحي بعد أول حركة', 'opening_balance_locked', v_msg,
                            v_msg like '%opening_balance_locked%');
  end;

  -- ── ٤) سطر سجل ملفّق من غير علم التصحيح ───────────────────────────────────
  begin
    perform set_config('sufra.opening_correction', 'off', true);
    update public.battalion_data
       set data = (data || '{"cash0": 2500}'::jsonb)
                  || jsonb_build_object('openingLog', coalesce(data->'openingLog','[]'::jsonb)
                       || jsonb_build_object('at', now(), 'by', auth.uid(),
                            'why', 'سطر ملفّق للاختبار', 'before', '{}'::jsonb, 'after', '{}'::jsonb)),
           version = version + 1
     where battalion_id = v_b;
    insert into chk(scenario, expected, actual, pass) values ('٤ — سطر سجل ملفّق بدون مسار التصحيح', 'opening_balance_locked', 'عدّى (مرفوض!)', false);
  exception when others then
    get stacked diagnostics v_msg = message_text;
    insert into chk(scenario, expected, actual, pass) values ('٤ — سطر سجل ملفّق بدون مسار التصحيح', 'opening_balance_locked', v_msg,
                            v_msg like '%opening_balance_locked%');
  end;

  -- ── ٥) علم التصحيح مفتوح وسطر السجل ناقص ──────────────────────────────────
  begin
    perform set_config('sufra.opening_correction', 'on', true);
    update public.battalion_data
       set data = (data || '{"cash0": 2600}'::jsonb)
                  || jsonb_build_object('openingLog', coalesce(data->'openingLog','[]'::jsonb)
                       || jsonb_build_object('at', now(), 'by', auth.uid(), 'why', 'قصير',
                            'before', public.opening_snapshot(data),
                            'after', public.opening_snapshot(data || '{"cash0": 2600}'::jsonb))),
           version = version + 1
     where battalion_id = v_b;
    insert into chk(scenario, expected, actual, pass) values ('٥ — علم مفتوح وسطر سجل بسبب قصير', 'opening_correction_invalid', 'عدّى (مرفوض!)', false);
  exception when others then
    get stacked diagnostics v_msg = message_text;
    insert into chk(scenario, expected, actual, pass) values ('٥ — علم مفتوح وسطر سجل بسبب قصير', 'opening_correction_invalid', v_msg,
                            v_msg like '%opening_correction_invalid%');
  end;
  perform set_config('sufra.opening_correction', 'off', true);

  -- ── ٦) battalion_data_version_guard لسه شغال ──────────────────────────────
  begin
    update public.battalion_data set version = version where battalion_id = v_b;
    insert into chk(scenario, expected, actual, pass) values ('٦ — حارس النسخة لسه شغال', 'version_not_advanced', 'عدّى (مرفوض!)', false);
  exception when others then
    get stacked diagnostics v_msg = message_text;
    insert into chk(scenario, expected, actual, pass) values ('٦ — حارس النسخة لسه شغال', 'version_not_advanced', v_msg,
                            v_msg like '%version_not_advanced%');
  end;

  -- ── ٧) closed_month_guard لسه شغال ────────────────────────────────────────
  begin
    -- قفل الشهر: أول تحديث (من مفتوح لمقفول) بيعدي بطبيعة الحارس
    update public.battalion_data
       set data = data || '{"locked": true, "per": 2, "closeUndo": {"per": 1}}'::jsonb,
           version = version + 1
     where battalion_id = v_b;
    -- شيل سطر مؤرخ قبل بداية المدة (٢٠٢٦-١١-٢٠ < ٢٠٢٦-١٢-٠١) والشهر مقفول
    update public.battalion_data
       set data = jsonb_set(data, '{buys}', (data->'buys') - 0), version = version + 1
     where battalion_id = v_b;
    insert into chk(scenario, expected, actual, pass) values ('٧ — حارس الشهر المقفول لسه شغال', 'closed_month_readonly', 'عدّى (مرفوض!)', false);
  exception when others then
    get stacked diagnostics v_msg = message_text;
    insert into chk(scenario, expected, actual, pass) values ('٧ — حارس الشهر المقفول لسه شغال', 'closed_month_readonly', v_msg,
                            v_msg like '%closed_month_readonly%');
  end;

  -- ── ٨–١٢) مسار التصحيح المسجّل — على كتيبة وعضو مصطنعين جوّه المعاملة ─────
  -- مش على بيانات حد: النتيجة حتمية، وكلها بترجع مع الـrollback.
  begin
    -- المستخدم المصطنع بيتعمل من مسار التسجيل الحقيقي: دعوة `battalion` سارية جوّه المعاملة،
    -- والمستخدم بيتسجل بالكود. مفيش `batt_bypass`: الحارس `enforce_battalion_code` بيعدّي هنا
    -- لأنه شاف كود ساري فعلًا — نفس اللي بيحصل في التسجيل الحقيقي (وسيناريو ٢٠ بيثبت إن الحارس
    -- لسه بيرفض اللي من غير كود).
    insert into public.invites(kind, display_name, note)
    values ('battalion', 'دعوة اختبار (rollback)', 'fixture — opening guard')
    returning code into v_code;
    insert into auth.users(id, raw_user_meta_data)
    values (gen_random_uuid(), jsonb_build_object('batt_code', v_code)) returning id into v_muid;
    insert into public.battalions(name) values ('TEST — rpc opening (rollback)') returning id into v_mb;
    insert into public.battalion_data(battalion_id, data, version)
    values (v_mb, jsonb_build_object(
             'officers', jsonb_build_array(jsonb_build_object('id','o-rpc','name','مسؤول اختبار')),
             -- حركة حقيقية: كتيبة ٨–١٢ لازم تكون «مفتوحة» عشان مسار التصحيح وقفل ما بعده يبقوا
             -- معنى حقيقي. قبل الحركة الرصيد حر، والتصحيح مش محتاج يتفتح عليه قفل أصلًا.
             'buys', jsonb_build_array(jsonb_build_object('id','b-rpc','item','تحميل اختبار','total',50)),
             'cash0', 1000, 'per', 1, 'perStart', '2026-12-01'), 1);
    insert into public.members(battalion_id, user_id, role, status, display_name)
    values (v_mb, v_muid, 'owner', 'active', 'مسؤول اختبار');
  exception when others then
    get stacked diagnostics v_msg = message_text;
    v_muid := null;
  end;

  if v_muid is null then
    -- الإعداد فشل: كل سيناريو من ٨–١٢ بياخد سطره بنتيجة false والسبب، عشان عدّ الأسطر يفضل ثابت
    insert into chk(scenario, expected, actual, pass) values
      ('٨ — تصحيح بسبب قصير', 'reason_required', 'الإعداد فشل: ' || coalesce(v_msg, ''), false),
      ('٩ — تصحيح بمفتاح مش افتتاحي', 'bad_changes', 'الإعداد فشل: ' || coalesce(v_msg, ''), false),
      ('١٠ — تصحيح من غير تأكيد', 'confirmation_required', 'الإعداد فشل: ' || coalesce(v_msg, ''), false),
      ('١١ — تصحيح سليم بسبب وتأكيد', 'ok، النسخة +١، cash0 = 777', 'الإعداد فشل: ' || coalesce(v_msg, ''), false),
      ('١٢ — القفل رجع بعد التصحيح', 'opening_balance_locked', 'الإعداد فشل: ' || coalesce(v_msg, ''), false);
  else
    -- سياق المستخدم للدوال اللي بتقرا `auth.uid()`: الـGUC القديم والجديد الاتنين، عشان مايفرقش
    -- بين نسختين من `auth.uid()`.
    perform set_config('request.jwt.claim.sub', v_muid::text, true);
    perform set_config('request.jwt.claim.role', 'authenticated', true);
    perform set_config('request.jwt.claims',
                       json_build_object('sub', v_muid, 'role', 'authenticated')::text, true);
    select version into v_mver from public.battalion_data where battalion_id = v_mb;

    -- ٨) سبب قصير
    begin
      v_json := public.correct_opening_balance(v_mver, '{"cash0": 500}'::jsonb, 'قصير', true);
      insert into chk(scenario, expected, actual, pass) values ('٨ — تصحيح بسبب قصير', 'reason_required', 'عدّى (مرفوض!)', false);
    exception when others then
      get stacked diagnostics v_msg = message_text;
      insert into chk(scenario, expected, actual, pass) values ('٨ — تصحيح بسبب قصير', 'reason_required', v_msg, v_msg like '%reason_required%');
    end;

    -- ٩) مفتاح مش افتتاحي
    begin
      v_json := public.correct_opening_balance(v_mver, '{"buys": []}'::jsonb,
                 'محاولة تعديل مفتاح مش افتتاحي', true);
      insert into chk(scenario, expected, actual, pass) values ('٩ — تصحيح بمفتاح مش افتتاحي', 'bad_changes', 'عدّى (مرفوض!)', false);
    exception when others then
      get stacked diagnostics v_msg = message_text;
      insert into chk(scenario, expected, actual, pass) values ('٩ — تصحيح بمفتاح مش افتتاحي', 'bad_changes', v_msg, v_msg like '%bad_changes%');
    end;

    -- ١٠) من غير تأكيد
    begin
      v_json := public.correct_opening_balance(v_mver, '{"cash0": 500}'::jsonb,
                 'تصحيح من غير تأكيد صريح', false);
      insert into chk(scenario, expected, actual, pass) values ('١٠ — تصحيح من غير تأكيد', 'confirmation_required', 'عدّى (مرفوض!)', false);
    exception when others then
      get stacked diagnostics v_msg = message_text;
      insert into chk(scenario, expected, actual, pass) values ('١٠ — تصحيح من غير تأكيد', 'confirmation_required', v_msg,
                              v_msg like '%confirmation_required%');
    end;

    -- ١١) تصحيح سليم
    begin
      v_json := public.correct_opening_balance(v_mver, '{"cash0": 777}'::jsonb,
                 'تصحيح افتتاحي لفحص الحارس على التجريبي', true);
      select data, version into v_doc, v_ver from public.battalion_data where battalion_id = v_mb;
      insert into chk(scenario, expected, actual, pass)
      values ('١١ — تصحيح سليم بسبب وتأكيد',
              'ok، النسخة +١، cash0 = 777، وسطر سجل بسبب',
              coalesce(v_json->>'ok','؟') || ' · نسخة ' || v_ver::text || ' · cash0 ' || coalesce(v_doc->>'cash0','؟')
                || ' · سطر ' || coalesce((v_doc->'openingLog')->(jsonb_array_length(v_doc->'openingLog')-1)->>'why','مفيش'),
              (v_json->>'ok') = 'true'
              and v_ver = v_mver + 1
              and (v_doc->>'cash0')::numeric = 777
              and coalesce((v_doc->'openingLog')->(jsonb_array_length(v_doc->'openingLog')-1)->>'why','') <> '');
    exception when others then
      get stacked diagnostics v_msg = message_text;
      insert into chk(scenario, expected, actual, pass) values ('١١ — تصحيح سليم بسبب وتأكيد', 'ok والنسخة +١', v_msg, false);
    end;

    -- ١٢) القفل رجع بعد التصحيح
    begin
      update public.battalion_data
         set data = data || jsonb_build_object('cash0', 888), version = version + 1
       where battalion_id = v_mb;
      insert into chk(scenario, expected, actual, pass) values ('١٢ — القفل رجع بعد التصحيح', 'opening_balance_locked', 'عدّى (مرفوض!)', false);
    exception when others then
      get stacked diagnostics v_msg = message_text;
      insert into chk(scenario, expected, actual, pass) values ('١٢ — القفل رجع بعد التصحيح', 'opening_balance_locked', v_msg,
                              v_msg like '%opening_balance_locked%');
    end;
  end if;

  -- ── ١٣–١٥) حارس الحالة (ميجريشن ٢٩٤) ───────────────────────────────────────
  insert into chk(scenario, expected, actual, pass)
  select '١٣ — نص sufra_is_manager من غير تسامح',
         'مفيش coalesce على الحالة',
         case when pg_get_functiondef('public.sufra_is_manager(uuid)'::regprocedure) ilike '%coalesce(me.status%'
              then 'فيه coalesce على الحالة' else 'مفيش coalesce على الحالة' end,
         pg_get_functiondef('public.sufra_is_manager(uuid)'::regprocedure) not ilike '%coalesce(me.status%';

  if v_muid is null then
    insert into chk(scenario, expected, actual, pass) values
      ('١٤ — عضو discharged مش مسؤول', 'false وقت الفصل و true بعد الرجوع', 'الإعداد فشل: ' || coalesce(v_msg, ''), false),
      ('١٥أ — الحالة null', '23502', 'الإعداد فشل: ' || coalesce(v_msg, ''), false),
      ('١٥ب — الحالة فاضية', '23514', 'الإعداد فشل: ' || coalesce(v_msg, ''), false);
  else
    begin
      update public.members set status = 'discharged' where user_id = v_muid;
      v_ok  := public.sufra_is_manager(v_mb);
      update public.members set status = 'active' where user_id = v_muid;
      v_ok2 := public.sufra_is_manager(v_mb);
      insert into chk(scenario, expected, actual, pass)
      values ('١٤ — عضو discharged مش مسؤول', 'false وقت الفصل و true بعد الرجوع',
              v_ok::text || ' / ' || v_ok2::text, (v_ok = false) and (v_ok2 = true));
    exception when others then
      get stacked diagnostics v_msg = message_text;
      insert into chk(scenario, expected, actual, pass)
      values ('١٤ — عضو discharged مش مسؤول', 'false وقت الفصل و true بعد الرجوع', v_msg, false);
    end;

    begin
      update public.members set status = null where user_id = v_muid;
      insert into chk(scenario, expected, actual, pass)
      values ('١٥أ — الحالة null', '23502', 'عدّى (مرفوض!)', false);
    exception when others then
      get stacked diagnostics v_msg = message_text;
      insert into chk(scenario, expected, actual, pass)
      values ('١٥أ — الحالة null', '23502', v_msg, v_msg like '%23502%' or v_msg like '%not-null%');
    end;

    begin
      update public.members set status = '' where user_id = v_muid;
      insert into chk(scenario, expected, actual, pass)
      values ('١٥ب — الحالة فاضية', '23514', 'عدّى (مرفوض!)', false);
    exception when others then
      get stacked diagnostics v_msg = message_text;
      insert into chk(scenario, expected, actual, pass)
      values ('١٥ب — الحالة فاضية', '23514', v_msg, v_msg like '%23514%' or v_msg like '%check constraint%');
    end;
  end if;

  -- ── ١٦–١٩) openingLog مش حركة، والقفل بيبدأ بأول حركة بس ────────────────
  begin
    insert into public.battalions(name) values ('TEST — openingLog (rollback)') returning id into v_b2;
    insert into public.battalion_data(battalion_id, data, version)
    values (v_b2, jsonb_build_object('officers','[]'::jsonb, 'cash0', 500, 'per', 1, 'perStart','2026-12-01'), 1);

    -- العضو المصطنع بيتنقل للكتيبة الجديدة: `correct_opening_balance` بيكتب على كتيبة اللي بينادي بس
    update public.members set battalion_id = v_b2 where user_id = v_muid;

    -- تصحيح افتتاحي على كتيبة من غير أي حركة: بيعدي، والـtrigger ما بيعتبرش السجل «حركة»
    perform set_config('request.jwt.claims', json_build_object('sub', v_muid, 'role','authenticated')::text, true);
    perform set_config('sufra.opening_correction', 'off', true);
    v_json := public.correct_opening_balance(1, jsonb_build_object('cash0', 650),
                'تصحيح افتتاحي على كتيبة من غير أي حركة', true);
    select data into v_doc from public.battalion_data where battalion_id = v_b2;
    insert into chk(scenario, expected, actual, pass)
    values ('١٦ — تصحيح على كتيبة من غير حركة', 'ok + سطر في openingLog + cash0 = 650',
            coalesce(v_json->>'ok','؟') || ' · ' || coalesce(v_doc->>'cash0','؟')
              || ' · ' || coalesce(jsonb_array_length(v_doc->'openingLog'),0)::text || ' سطر',
            (v_json->>'ok') = 'true' and (v_doc->>'cash0')::numeric = 650
              and jsonb_array_length(v_doc->'openingLog') = 1
              and public.battalion_has_movements(v_doc) = false);
  exception when others then
    get stacked diagnostics v_msg = message_text;
    insert into chk(scenario, expected, actual, pass)
    values ('١٦ — تصحيح على كتيبة من غير حركة', 'ok', v_msg, false);
  end;

  -- ١٧) بعد التصحيح وقبل أي حركة: الافتتاحي لسه حر، والتعديل المباشر بيعدي.
  -- القرار المسجّل: القفل من أول حركة حقيقية، مش من سطر السجل.
  begin
    update public.battalion_data set data = data || '{"cash0": 900}'::jsonb, version = version + 1
     where battalion_id = v_b2;
    select data into v_doc from public.battalion_data where battalion_id = v_b2;
    insert into chk(scenario, expected, actual, pass)
    values ('١٧ — تعديل مباشر بعد التصحيح وقبل أي حركة', 'بيعدي و cash0 = 900',
            'cash0 ' || coalesce(v_doc->>'cash0','؟'),
            (v_doc->>'cash0')::numeric = 900 and public.battalion_has_movements(v_doc) = false);
  exception when others then
    get stacked diagnostics v_msg = message_text;
    insert into chk(scenario, expected, actual, pass)
    values ('١٧ — تعديل مباشر بعد التصحيح وقبل أي حركة', 'بيعدي', v_msg, false);
  end;

  begin
    -- تحديث بيغيّر updated_at/updated_by بس (data زي ما هو) على الكتيبة اللي فيها حركات
    update public.battalion_data
       set version = version + 1, updated_at = now(), updated_by = v_muid
     where battalion_id = v_b;
    insert into chk(scenario, expected, actual, pass)
    values ('١٨ — تحديث أعمدة إدارية بس', 'بيعدي', 'عدّى', true);
  exception when others then
    get stacked diagnostics v_msg = message_text;
    insert into chk(scenario, expected, actual, pass)
    values ('١٨ — تحديث أعمدة إدارية بس', 'بيعدي', v_msg, false);
  end;

  -- ١٩) أول حركة حقيقية على نفس الكتيبة، وبعدها التعديل المباشر للافتتاحي مرفوض
  begin
    update public.battalion_data
       set data = data || '{"buys": [{"id": "b-1", "item": "تحميل", "total": 25}]}'::jsonb,
           version = version + 1
     where battalion_id = v_b2;
    if public.battalion_has_movements((select data from public.battalion_data where battalion_id = v_b2)) = false then
      raise exception 'الحركة ماتسجلتش';
    end if;
    update public.battalion_data set data = data || '{"cash0": 1111}'::jsonb, version = version + 1
     where battalion_id = v_b2;
    insert into chk(scenario, expected, actual, pass)
    values ('١٩ — تعديل مباشر بعد أول حركة', 'opening_balance_locked', 'عدّى (مرفوض!)', false);
  exception when others then
    get stacked diagnostics v_msg = message_text;
    insert into chk(scenario, expected, actual, pass)
    values ('١٩ — تعديل مباشر بعد أول حركة', 'opening_balance_locked', v_msg,
            v_msg like '%opening_balance_locked%');
  end;

  -- ٢٠) الحارس نفسه لسه شغال: مستخدم جديد من غير كود دعوة → battalion_code_required.
  -- السطر ده هو اللي بيثبت إن إعداد ٨–١٢ مش بتجاوز للحارس.
  begin
    insert into auth.users(id) values (gen_random_uuid());
    insert into chk(scenario, expected, actual, pass)
    values ('٢٠ — مستخدم جديد من غير كود دعوة', 'battalion_code_required', 'عدّى (مرفوض!)', false);
  exception when others then
    get stacked diagnostics v_msg = message_text;
    insert into chk(scenario, expected, actual, pass)
    values ('٢٠ — مستخدم جديد من غير كود دعوة', 'battalion_code_required', v_msg,
            v_msg like '%battalion_code_required%');
  end;

  -- ── الحارس متسجل على الطاولة ──────────────────────────────────────────────
  insert into chk(scenario, expected, actual, pass)
  select 'T — التريجر متسجل على battalion_data', 'موجود',
         count(*)::text, count(*) = 1
    from pg_trigger
   where tgrelid = 'public.battalion_data'::regclass
     and tgname = 'battalion_data_opening_guard'
     and not tgisinternal;
  -- سياق الجلسة يرجع زي ما كان: مفيش مستخدم ولا علم تصحيح بيفضلوا مفتوحين بعد الملف
  perform set_config('request.jwt.claim.sub', '', true);
  perform set_config('request.jwt.claim.role', '', true);
  perform set_config('request.jwt.claims', '', true);
  perform set_config('sufra.opening_correction', '', true);
end $t$;

select seq, scenario, expected, actual, pass from chk order by seq;

rollback;
