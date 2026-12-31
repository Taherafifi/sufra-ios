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
--
-- الحالة: ١٦ سيناريو (٠ · ١ · ٢ · ٢ب · ٣–١٢ · ١٣ · ١٤ · ١٥ · T)، وكل واحد ليه سطر في الجدول اللي في الآخر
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
  v_muid   uuid;
  v_mver   integer;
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

  -- ── ٨–١٢) مسار التصحيح المسجّل، بعضو مسؤول حقيقي ──────────────────────────
  select m.battalion_id, m.user_id into v_mb, v_muid
    from public.members m
   where m.role in ('owner','deputy') and m.status = 'active'
   order by m.battalion_id
   limit 1;

  if v_muid is null then
    insert into chk(scenario, expected, actual, pass) values ('٨–١٢ — مسار التصحيح', 'فيه عضو مسؤول على المشروع', 'مفيش عضو مسؤول', false);
  else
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

  if v_muid is not null then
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

  -- ── الحارس متسجل على الطاولة ──────────────────────────────────────────────
  insert into chk(scenario, expected, actual, pass)
  select 'T — التريجر متسجل على battalion_data', 'موجود',
         count(*)::text, count(*) = 1
    from pg_trigger
   where tgrelid = 'public.battalion_data'::regclass
     and tgname = 'battalion_data_opening_guard'
     and not tgisinternal;
end $t$;

select seq, scenario, expected, actual, pass from chk order by seq;

rollback;
